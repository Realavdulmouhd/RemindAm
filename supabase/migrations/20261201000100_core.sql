-- RemindAm cloud schema, version 1.
--
-- Ownership model: a shop belongs to one owner (auth.users). Customers,
-- entries and statement links carry shop_id. Clients may SELECT their own
-- rows through Row Level Security, but every write goes through the
-- SECURITY DEFINER functions below, which check ownership, keep entries
-- append-only and serialise each shop's writes.
--
-- Money is integer kobo (bigint). Client times are UTC milliseconds.

create extension if not exists pgcrypto with schema extensions;

-- One sequence orders every change the server accepts. Writes for one shop
-- take a per-shop advisory lock, so within a shop the sequence order is the
-- commit order and a pull cursor cannot skip a row.
create sequence public.change_seq;

create table public.shops (
  id uuid primary key,
  owner_id uuid not null references auth.users (id) on delete cascade,
  name text not null check (char_length(name) between 1 and 80),
  phone text check (phone is null or char_length(phone) <= 20),
  created_at bigint not null,
  updated_at bigint not null,
  version integer not null check (version >= 1),
  change_seq bigint not null default nextval('public.change_seq'),
  server_updated_at timestamptz not null default now()
);
create unique index shops_one_per_owner on public.shops (owner_id);

create table public.customers (
  id uuid primary key,
  shop_id uuid not null references public.shops (id) on delete cascade,
  name text not null check (char_length(name) between 1 and 80),
  phone text check (phone is null or char_length(phone) <= 20),
  created_at bigint not null,
  updated_at bigint not null,
  version integer not null check (version >= 1),
  archived_at bigint,
  change_seq bigint not null default nextval('public.change_seq'),
  server_updated_at timestamptz not null default now()
);
create index customers_shop_seq on public.customers (shop_id, change_seq);

create table public.entries (
  id uuid primary key,
  shop_id uuid not null references public.shops (id) on delete cascade,
  customer_id uuid not null references public.customers (id) on delete cascade,
  type text not null check (type in ('credit', 'paid', 'reversal')),
  amount_kobo bigint not null check (amount_kobo between 1 and 10000000000),
  effect_kobo bigint not null,
  note text check (note is null or char_length(note) <= 200),
  recorded_at bigint not null,
  created_at bigint not null,
  reverses_entry_id uuid unique references public.entries (id),
  corrects_entry_id uuid references public.entries (id),
  change_seq bigint not null default nextval('public.change_seq'),
  server_updated_at timestamptz not null default now(),
  check (
    (type = 'credit' and effect_kobo = amount_kobo and reverses_entry_id is null) or
    (type = 'paid' and effect_kobo = -amount_kobo and reverses_entry_id is null) or
    (type = 'reversal' and reverses_entry_id is not null)
  )
);
create index entries_shop_seq on public.entries (shop_id, change_seq);
create index entries_customer on public.entries (customer_id, recorded_at);

-- Statement links: only a SHA-256 hash of the bearer token is stored.
create table public.statement_links (
  id uuid primary key default gen_random_uuid(),
  shop_id uuid not null references public.shops (id) on delete cascade,
  customer_id uuid not null references public.customers (id) on delete cascade,
  token_hash bytea not null unique check (octet_length(token_hash) = 32),
  share_notes boolean not null default false,
  created_at timestamptz not null default now(),
  revoked_at timestamptz
);
create index statement_links_customer on public.statement_links (customer_id) where revoked_at is null;

-- Entries are append-only, as on the phone.
create function public.entries_immutable() returns trigger
language plpgsql set search_path = '' as $$
begin
  raise exception 'ledger entries are immutable' using errcode = 'P0001';
end $$;
create trigger entries_no_update before update on public.entries
  for each row execute function public.entries_immutable();
-- Direct deletes are refused. Deleting an owner's account removes the shop,
-- and that cascade (trigger depth above 0) may remove its entries.
create trigger entries_no_delete before delete on public.entries
  for each row when (pg_trigger_depth() = 0)
  execute function public.entries_immutable();

-- A reversal must mirror its original: same customer, same amount,
-- opposite effect, and the original must not itself be a reversal.
create function public.entries_check_reversal() returns trigger
language plpgsql set search_path = '' as $$
declare o public.entries;
begin
  if new.type <> 'reversal' then return new; end if;
  select * into o from public.entries where id = new.reverses_entry_id;
  if o.id is null or o.type = 'reversal' or o.customer_id <> new.customer_id
     or o.amount_kobo <> new.amount_kobo or o.effect_kobo <> -new.effect_kobo then
    raise exception 'invalid reversal' using errcode = 'P0001';
  end if;
  return new;
end $$;
create trigger entries_check_reversal before insert on public.entries
  for each row execute function public.entries_check_reversal();

-- ------------------------------------------------------------- access

alter table public.shops enable row level security;
alter table public.customers enable row level security;
alter table public.entries enable row level security;
alter table public.statement_links enable row level security;

revoke all on public.shops, public.customers, public.entries, public.statement_links from anon, authenticated;
revoke all on sequence public.change_seq from anon, authenticated;
grant select on public.shops, public.customers, public.entries, public.statement_links to authenticated;

create policy shops_select_own on public.shops for select to authenticated
  using (owner_id = (select auth.uid()));
create policy customers_select_own on public.customers for select to authenticated
  using (shop_id in (select id from public.shops where owner_id = (select auth.uid())));
create policy entries_select_own on public.entries for select to authenticated
  using (shop_id in (select id from public.shops where owner_id = (select auth.uid())));
create policy statement_links_select_own on public.statement_links for select to authenticated
  using (shop_id in (select id from public.shops where owner_id = (select auth.uid())));
-- No insert, update or delete policies: writes only through the functions.

-- ---------------------------------------------------------- functions
-- Postgres lets PUBLIC execute new functions by default. Every function
-- below is revoked from PUBLIC and granted to exactly one role.

create function public.require_own_shop(p_shop uuid) returns void
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then
    raise exception 'not signed in' using errcode = '28000';
  end if;
  if not exists (select 1 from public.shops where id = p_shop and owner_id = auth.uid()) then
    raise exception 'shop not found' using errcode = 'P0002';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(p_shop::text, 0));
end $$;

-- Creates or updates the caller's shop. A shop never changes owner. The
-- newer version wins; an older copy (for example from a restored export)
-- does not overwrite newer details.
create function public.push_shop(p jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  v_id uuid := (p->>'id')::uuid;
  existing public.shops;
begin
  if auth.uid() is null then raise exception 'not signed in' using errcode = '28000'; end if;
  perform pg_advisory_xact_lock(hashtextextended(v_id::text, 0));
  select * into existing from public.shops where id = v_id;
  if existing.id is null then
    if exists (select 1 from public.shops where owner_id = auth.uid()) then
      raise exception 'this account already has a different shop' using errcode = 'P0001';
    end if;
    insert into public.shops (id, owner_id, name, phone, created_at, updated_at, version)
    values (v_id, auth.uid(), p->>'name', p->>'phone', (p->>'createdAt')::bigint,
            (p->>'updatedAt')::bigint, (p->>'version')::int);
    return jsonb_build_object('applied', true);
  end if;
  if existing.owner_id <> auth.uid() then
    raise exception 'shop not found' using errcode = 'P0002';
  end if;
  if (p->>'version')::int > existing.version then
    update public.shops set name = p->>'name', phone = p->>'phone',
      updated_at = (p->>'updatedAt')::bigint, version = (p->>'version')::int,
      change_seq = nextval('public.change_seq'), server_updated_at = now()
    where id = v_id;
    return jsonb_build_object('applied', true);
  end if;
  return jsonb_build_object('applied', false, 'serverVersion', existing.version);
end $$;

-- Same rule for customers: the higher version wins, and a customer can
-- never move to another shop.
create function public.push_customer(p jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  v_id uuid := (p->>'id')::uuid;
  v_shop uuid := (p->>'shopId')::uuid;
  existing public.customers;
begin
  perform public.require_own_shop(v_shop);
  select * into existing from public.customers where id = v_id;
  if existing.id is null then
    insert into public.customers (id, shop_id, name, phone, created_at, updated_at, version, archived_at)
    values (v_id, v_shop, p->>'name', p->>'phone', (p->>'createdAt')::bigint,
            (p->>'updatedAt')::bigint, (p->>'version')::int, (p->>'archivedAt')::bigint);
    return jsonb_build_object('applied', true);
  end if;
  if existing.shop_id <> v_shop then
    raise exception 'customer not found' using errcode = 'P0002';
  end if;
  if (p->>'version')::int > existing.version then
    update public.customers set name = p->>'name', phone = p->>'phone',
      updated_at = (p->>'updatedAt')::bigint, version = (p->>'version')::int,
      archived_at = (p->>'archivedAt')::bigint,
      change_seq = nextval('public.change_seq'), server_updated_at = now()
    where id = v_id;
    return jsonb_build_object('applied', true);
  end if;
  return jsonb_build_object('applied', false, 'serverVersion', existing.version);
end $$;

-- Inserts a batch of entries in one transaction. An entry already on the
-- server is skipped if identical (a retry after a lost response) and
-- refused if the ID was reused for something else. A correction's
-- reversal and replacement are sent in the same batch, so no reader ever
-- sees one without the other.
create function public.push_entries(p_shop uuid, p jsonb) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  e jsonb;
  existing public.entries;
  inserted int := 0;
  skipped int := 0;
begin
  perform public.require_own_shop(p_shop);
  if jsonb_typeof(p) <> 'array' or jsonb_array_length(p) > 500 then
    raise exception 'send between 1 and 500 entries' using errcode = '22023';
  end if;
  for e in select * from jsonb_array_elements(p) loop
    select * into existing from public.entries where id = (e->>'id')::uuid;
    if existing.id is not null then
      if existing.shop_id <> p_shop or existing.customer_id <> (e->>'customerId')::uuid
         or existing.type <> e->>'type' or existing.amount_kobo <> (e->>'amountKobo')::bigint then
        raise exception 'entry id reused for a different entry' using errcode = 'P0001';
      end if;
      skipped := skipped + 1;
      continue;
    end if;
    if not exists (select 1 from public.customers
                   where id = (e->>'customerId')::uuid and shop_id = p_shop) then
      raise exception 'customer not found' using errcode = 'P0002';
    end if;
    insert into public.entries (id, shop_id, customer_id, type, amount_kobo, effect_kobo, note,
                                recorded_at, created_at, reverses_entry_id, corrects_entry_id)
    values ((e->>'id')::uuid, p_shop, (e->>'customerId')::uuid, e->>'type',
            (e->>'amountKobo')::bigint, (e->>'effectKobo')::bigint, e->>'note',
            (e->>'recordedAt')::bigint, (e->>'createdAt')::bigint,
            (e->>'reversesEntryId')::uuid, (e->>'correctsEntryId')::uuid);
    inserted := inserted + 1;
  end loop;
  return jsonb_build_object('inserted', inserted, 'skipped', skipped);
end $$;

-- Changes after a cursor, oldest first, at most p_limit rows per table.
-- The cursor is the server's change sequence, never the phone clock.
create function public.pull_changes(p_shop uuid, p_after bigint, p_limit int default 500)
returns jsonb
language plpgsql security definer stable set search_path = '' as $$
declare
  lim int := least(greatest(p_limit, 1), 1000);
  shop jsonb;
  custs jsonb;
  ents jsonb;
  upto bigint;
begin
  if auth.uid() is null then raise exception 'not signed in' using errcode = '28000'; end if;
  if not exists (select 1 from public.shops where id = p_shop and owner_id = auth.uid()) then
    raise exception 'shop not found' using errcode = 'P0002';
  end if;
  -- Take the smallest batch boundary across tables so no table skips rows.
  select least(
    coalesce((select max(change_seq) from (select change_seq from public.customers
      where shop_id = p_shop and change_seq > p_after order by change_seq limit lim) c), 9223372036854775807),
    coalesce((select max(change_seq) from (select change_seq from public.entries
      where shop_id = p_shop and change_seq > p_after order by change_seq limit lim) x), 9223372036854775807)
  ) into upto;
  select to_jsonb(s) - 'owner_id' into shop from public.shops s where s.id = p_shop and s.change_seq > p_after;
  select coalesce(jsonb_agg(to_jsonb(c) order by c.change_seq), '[]') into custs
    from public.customers c where c.shop_id = p_shop and c.change_seq > p_after and c.change_seq <= upto;
  select coalesce(jsonb_agg(to_jsonb(x) order by x.change_seq), '[]') into ents
    from public.entries x where x.shop_id = p_shop and x.change_seq > p_after and x.change_seq <= upto;
  return jsonb_build_object(
    'shop', shop,
    'customers', custs,
    'entries', ents,
    'cursor', case when upto = 9223372036854775807
                   then greatest(p_after, coalesce((select change_seq from public.shops where id = p_shop), p_after))
                   else upto end,
    -- More pages exist only if some row lies beyond this page's boundary.
    'hasMore', upto <> 9223372036854775807 and (
      exists (select 1 from public.customers where shop_id = p_shop and change_seq > upto) or
      exists (select 1 from public.entries where shop_id = p_shop and change_seq > upto))
  );
end $$;

-- Creates a statement link for a customer and revokes any earlier one
-- (rotation). The phone generates a 32-byte random token and sends only
-- its SHA-256; the server never sees the token.
create function public.create_statement_link(p_customer uuid, p_token_hash bytea, p_share_notes boolean default false)
returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  v_shop uuid;
  v_id uuid;
begin
  select shop_id into v_shop from public.customers where id = p_customer;
  if v_shop is null then raise exception 'customer not found' using errcode = 'P0002'; end if;
  perform public.require_own_shop(v_shop);
  update public.statement_links set revoked_at = now()
    where customer_id = p_customer and revoked_at is null;
  insert into public.statement_links (shop_id, customer_id, token_hash, share_notes)
    values (v_shop, p_customer, p_token_hash, p_share_notes) returning id into v_id;
  return v_id;
end $$;

create function public.revoke_statement_links(p_customer uuid) returns integer
language plpgsql security definer set search_path = '' as $$
declare
  v_shop uuid;
  n int;
begin
  select shop_id into v_shop from public.customers where id = p_customer;
  if v_shop is null then raise exception 'customer not found' using errcode = 'P0002'; end if;
  perform public.require_own_shop(v_shop);
  update public.statement_links set revoked_at = now()
    where customer_id = p_customer and revoked_at is null;
  get diagnostics n = row_count;
  return n;
end $$;

-- The only function anonymous visitors may call. Given a bearer token, it
-- returns one customer's statement: shop name, customer name, balance and
-- the latest entries, with notes only if the owner chose to share them.
-- It never returns phone numbers or internal IDs. Unknown, malformed and
-- revoked tokens all return null, so callers learn nothing from errors.
-- Statement pages run newest first by (recorded_at, created_at, id). The
-- paging cursor holds that whole key for the last entry on a page, so
-- entries that share a timestamp are neither skipped nor repeated.
-- Format: '<recorded_at>:<created_at>:<entry id>'. The client passes back
-- nextCursor unchanged.
create function public.get_statement(p_token text, p_limit int default 50, p_cursor text default null)
returns jsonb
language plpgsql security definer stable set search_path = '' as $$
declare
  link public.statement_links;
  lim int := least(greatest(coalesce(p_limit, 50), 1), 100);
  v_hash bytea;
  parts text[];
  c_recorded bigint;
  c_created bigint;
  c_id uuid;
  page jsonb;
  more boolean;
  last_key text;
begin
  if p_token is null or p_token !~ '^[A-Za-z0-9_-]{43}$' then return null; end if;
  if p_cursor is not null then
    parts := regexp_match(p_cursor,
      '^(-?[0-9]{1,18}):(-?[0-9]{1,18}):([0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})$');
    if parts is null then
      raise exception 'invalid statement cursor' using errcode = '22023';
    end if;
    c_recorded := parts[1]::bigint;
    c_created := parts[2]::bigint;
    c_id := parts[3]::uuid;
  end if;
  v_hash := extensions.digest(p_token, 'sha256');
  select * into link from public.statement_links where token_hash = v_hash and revoked_at is null;
  if link.id is null then return null; end if;

  -- One row more than the page size tells whether another page exists.
  with picked as (
    select e.*, row_number() over (order by e.recorded_at desc, e.created_at desc, e.id desc) as n
    from public.entries e
    where e.customer_id = link.customer_id
      and (p_cursor is null or (e.recorded_at, e.created_at, e.id) < (c_recorded, c_created, c_id))
    order by e.recorded_at desc, e.created_at desc, e.id desc
    limit lim + 1
  )
  select
    coalesce(jsonb_agg(jsonb_build_object(
      'recordedAt', p.recorded_at,
      'type', p.type,
      'amountKobo', p.amount_kobo,
      'effectKobo', p.effect_kobo,
      'cancelled', exists (select 1 from public.entries r where r.reverses_entry_id = p.id),
      'note', case when link.share_notes then p.note end
    ) order by p.n) filter (where p.n <= lim), '[]'),
    count(*) > lim,
    max(case when p.n = lim then p.recorded_at || ':' || p.created_at || ':' || p.id end)
  into page, more, last_key
  from picked p;

  return (
    select jsonb_build_object(
      'shopName', s.name,
      'customerName', c.name,
      'balanceKobo', coalesce((select sum(effect_kobo) from public.entries where customer_id = c.id), 0),
      'lastUpdated', greatest(c.server_updated_at,
        coalesce((select max(server_updated_at) from public.entries where customer_id = c.id), c.server_updated_at)),
      'entries', page,
      'hasMore', more,
      'nextCursor', case when more then last_key end
    )
    from public.customers c join public.shops s on s.id = c.shop_id
    where c.id = link.customer_id
  );
end $$;

revoke execute on all functions in schema public from public, anon, authenticated;
grant execute on function public.push_shop(jsonb) to authenticated;
grant execute on function public.push_customer(jsonb) to authenticated;
grant execute on function public.push_entries(uuid, jsonb) to authenticated;
grant execute on function public.pull_changes(uuid, bigint, int) to authenticated;
grant execute on function public.create_statement_link(uuid, bytea, boolean) to authenticated;
grant execute on function public.revoke_statement_links(uuid) to authenticated;
grant execute on function public.get_statement(text, int, text) to anon, authenticated;
