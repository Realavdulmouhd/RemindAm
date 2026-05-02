-- 1. my_shop: lets a new phone find the signed-in owner's book.
-- 2. pull_changes: every page carries the customers its entries need.
-- 3. Statement paging index.
-- 4. Statement links paused for archived customers
--    (docs/decisions/0008-archived-customer-statements.md).
-- Applied after 20261201000100_core.sql. Released migrations are never
-- edited; changes to their functions come here as create or replace.

-- ------------------------------------------------------------ 1. my_shop
-- The owner's shop without owner_id, or null when the account has no book
-- yet. One shop per owner is enforced by shops_one_per_owner.
create function public.my_shop()
returns jsonb
language plpgsql security definer stable set search_path = '' as $$
declare
  result jsonb;
begin
  if auth.uid() is null then raise exception 'not signed in' using errcode = '28000'; end if;
  select to_jsonb(s) - 'owner_id' into result from public.shops s where s.owner_id = auth.uid();
  return result;
end $$;

revoke execute on function public.my_shop() from public, anon, authenticated;
grant execute on function public.my_shop() to authenticated;

-- ------------------------------------------------------- 2. pull_changes
-- Customers and entries are paged by change_seq. A customer edited after
-- its entries has a higher change_seq than they do, so a page could hold
-- an entry whose customer comes on a later page. A phone that does not
-- have that customer yet (a new phone restoring its book) could not store
-- the entry. Each page now also carries the customers its entries refer
-- to. The phone applies customers by version, so a repeat is harmless.
create or replace function public.pull_changes(p_shop uuid, p_after bigint, p_limit int default 500)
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
    from public.customers c
    where c.shop_id = p_shop
      and ((c.change_seq > p_after and c.change_seq <= upto)
           or c.id in (select x.customer_id from public.entries x
                       where x.shop_id = p_shop and x.change_seq > p_after and x.change_seq <= upto));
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

-- --------------------------------------------- 3 and 4. statement page

-- Matches get_statement's order exactly, so a page is read straight from
-- the index. It also serves the per-customer balance sum, so the older
-- (customer_id, recorded_at) index is no longer needed.
create index entries_customer_statement
  on public.entries (customer_id, recorded_at desc, created_at desc, id desc);
drop index public.entries_customer;

-- Statement pages run newest first by (recorded_at, created_at, id). The
-- paging cursor holds that whole key for the last entry on a page, so
-- entries that share a timestamp are neither skipped nor repeated.
-- Format: '<recorded_at>:<created_at>:<entry id>'. The client passes back
-- nextCursor unchanged.
create or replace function public.get_statement(p_token text, p_limit int default 50, p_cursor text default null)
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
  -- A link for an archived customer answers like a revoked one while the
  -- customer stays archived. Unarchiving brings the same link back.
  if exists (select 1 from public.customers where id = link.customer_id and archived_at is not null) then
    return null;
  end if;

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
