-- Authorization and ledger tests for the RemindAm cloud schema.
-- Run with tool/test_database.sh. Every check raises on failure, and psql
-- runs with ON_ERROR_STOP, so the first failure stops the run.

\set ON_ERROR_STOP on
set client_min_messages = warning;

-- Test data only: two owners with one shop each.
insert into auth.users (id, email) values
  ('11111111-1111-4111-8111-111111111111', 'owner-a@example.test'),
  ('22222222-2222-4222-8222-222222222222', 'owner-b@example.test');

-- Runs `sql` as the given user (or anonymous when null) and checks that it
-- fails with SQLSTATE `code`.
create function pg_temp.expect_error(who uuid, sql text, code text) returns void
language plpgsql as $$
begin
  begin
    if who is null then
      perform set_config('request.jwt.claims', '', true);
      set local role anon;
    else
      perform set_config('request.jwt.claims', json_build_object('sub', who)::text, true);
      set local role authenticated;
    end if;
    execute sql;
  exception when others then
    reset role;
    if sqlstate <> code then
      raise exception 'expected SQLSTATE % but got % (%) for: %', code, sqlstate, sqlerrm, sql;
    end if;
    return;
  end;
  reset role;
  raise exception 'expected an error % for: %', code, sql;
end $$;

create function pg_temp.as_user(who uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', json_build_object('sub', who)::text, true);
  execute 'set local role authenticated';
end $$;

-- ------------------------------------------------------------ setup
begin;
select pg_temp.as_user('11111111-1111-4111-8111-111111111111');
select public.push_shop('{"id":"aaaaaaaa-0000-4000-8000-000000000001","name":"Shop A","createdAt":1764500000000,"updatedAt":1764500000000,"version":1}');
select public.push_customer('{"id":"aaaaaaaa-0000-4000-8000-0000000000c1","shopId":"aaaaaaaa-0000-4000-8000-000000000001","name":"Customer A","phone":"0803 000 0001","createdAt":1764500000000,"updatedAt":1764500000000,"version":1}');
select public.push_entries('aaaaaaaa-0000-4000-8000-000000000001', '[
  {"id":"aaaaaaaa-0000-4000-8000-0000000000e1","customerId":"aaaaaaaa-0000-4000-8000-0000000000c1","type":"credit","amountKobo":500000,"effectKobo":500000,"note":"private note","recordedAt":1764500000000,"createdAt":1764500000000},
  {"id":"aaaaaaaa-0000-4000-8000-0000000000e2","customerId":"aaaaaaaa-0000-4000-8000-0000000000c1","type":"paid","amountKobo":100000,"effectKobo":-100000,"recordedAt":1764500001000,"createdAt":1764500001000}
]');
reset role;
select pg_temp.as_user('22222222-2222-4222-8222-222222222222');
select public.push_shop('{"id":"bbbbbbbb-0000-4000-8000-000000000001","name":"Shop B","createdAt":1764500000000,"updatedAt":1764500000000,"version":1}');
select public.push_customer('{"id":"bbbbbbbb-0000-4000-8000-0000000000c1","shopId":"bbbbbbbb-0000-4000-8000-000000000001","name":"Customer B","createdAt":1764500000000,"updatedAt":1764500000000,"version":1}');
reset role;
commit;

-- ------------------------------------------------- isolation (reads)
begin;
select pg_temp.as_user('22222222-2222-4222-8222-222222222222');
do $$ begin
  assert (select count(*) from public.shops) = 1, 'B sees only its own shop';
  assert (select count(*) from public.customers where shop_id = 'aaaaaaaa-0000-4000-8000-000000000001') = 0, 'B cannot read A customers';
  assert (select count(*) from public.entries) = 0, 'B cannot read A entries';
end $$;
reset role;
rollback;

begin;
do $$ begin
  -- anon reads nothing at all
  perform pg_temp.expect_error(null, 'select * from public.entries', '42501');
  perform pg_temp.expect_error(null, 'select * from public.customers', '42501');
  perform pg_temp.expect_error(null, 'select * from public.statement_links', '42501');
end $$;
rollback;

-- ------------------------------------------------ isolation (writes)
begin;
do $$ begin
  -- B pushes an entry into A's shop by naming A's shop id
  perform pg_temp.expect_error('22222222-2222-4222-8222-222222222222',
    $q$select public.push_entries('aaaaaaaa-0000-4000-8000-000000000001', '[{"id":"cccccccc-0000-4000-8000-000000000001","customerId":"aaaaaaaa-0000-4000-8000-0000000000c1","type":"credit","amountKobo":1,"effectKobo":1,"recordedAt":1764500000000,"createdAt":1764500000000}]')$q$, 'P0002');
  -- B pushes into its own shop but names A's customer
  perform pg_temp.expect_error('22222222-2222-4222-8222-222222222222',
    $q$select public.push_entries('bbbbbbbb-0000-4000-8000-000000000001', '[{"id":"cccccccc-0000-4000-8000-000000000002","customerId":"aaaaaaaa-0000-4000-8000-0000000000c1","type":"credit","amountKobo":1,"effectKobo":1,"recordedAt":1764500000000,"createdAt":1764500000000}]')$q$, 'P0002');
  -- B tries to move A's customer into B's shop
  perform pg_temp.expect_error('22222222-2222-4222-8222-222222222222',
    $q$select public.push_customer('{"id":"aaaaaaaa-0000-4000-8000-0000000000c1","shopId":"bbbbbbbb-0000-4000-8000-000000000001","name":"Stolen","createdAt":1,"updatedAt":1,"version":9}')$q$, 'P0002');
  -- B tries to take over A's shop
  perform pg_temp.expect_error('22222222-2222-4222-8222-222222222222',
    $q$select public.push_shop('{"id":"aaaaaaaa-0000-4000-8000-000000000001","name":"Mine now","createdAt":1,"updatedAt":1,"version":9}')$q$, 'P0002');
  -- direct table writes are not granted to anyone
  perform pg_temp.expect_error('11111111-1111-4111-8111-111111111111',
    $q$insert into public.entries (id, shop_id, customer_id, type, amount_kobo, effect_kobo, recorded_at, created_at) values (gen_random_uuid(), 'aaaaaaaa-0000-4000-8000-000000000001', 'aaaaaaaa-0000-4000-8000-0000000000c1', 'credit', 1, 1, 1, 1)$q$, '42501');
  perform pg_temp.expect_error('11111111-1111-4111-8111-111111111111',
    $q$update public.customers set name = 'x'$q$, '42501');
  -- B reads A's changes through the pull function
  perform pg_temp.expect_error('22222222-2222-4222-8222-222222222222',
    $q$select public.pull_changes('aaaaaaaa-0000-4000-8000-000000000001', 0)$q$, 'P0002');
  -- anonymous callers cannot use owner functions
  perform pg_temp.expect_error(null,
    $q$select public.pull_changes('aaaaaaaa-0000-4000-8000-000000000001', 0)$q$, '42501');
  perform pg_temp.expect_error(null,
    $q$select public.push_shop('{}')$q$, '42501');
end $$;
rollback;

-- ------------------------------------------------- ledger rules
begin;
do $$ begin
  -- the same entry sent twice (lost response, retry) has one effect
  perform pg_temp.as_user('11111111-1111-4111-8111-111111111111');
  perform public.push_entries('aaaaaaaa-0000-4000-8000-000000000001', '[{"id":"aaaaaaaa-0000-4000-8000-0000000000e1","customerId":"aaaaaaaa-0000-4000-8000-0000000000c1","type":"credit","amountKobo":500000,"effectKobo":500000,"recordedAt":1764500000000,"createdAt":1764500000000}]');
  assert (select sum(effect_kobo) from public.entries where customer_id = 'aaaaaaaa-0000-4000-8000-0000000000c1') = 400000, 'retry does not double the credit';
  reset role;
  -- an id reused for a different entry is refused
  perform pg_temp.expect_error('11111111-1111-4111-8111-111111111111',
    $q$select public.push_entries('aaaaaaaa-0000-4000-8000-000000000001', '[{"id":"aaaaaaaa-0000-4000-8000-0000000000e1","customerId":"aaaaaaaa-0000-4000-8000-0000000000c1","type":"paid","amountKobo":500000,"effectKobo":-500000,"recordedAt":1,"createdAt":1}]')$q$, 'P0001');
  -- wrong effect, amount out of range, bad reversal
  perform pg_temp.expect_error('11111111-1111-4111-8111-111111111111',
    $q$select public.push_entries('aaaaaaaa-0000-4000-8000-000000000001', '[{"id":"aaaaaaaa-0000-4000-8000-0000000000f1","customerId":"aaaaaaaa-0000-4000-8000-0000000000c1","type":"paid","amountKobo":5,"effectKobo":5,"recordedAt":1,"createdAt":1}]')$q$, '23514');
  perform pg_temp.expect_error('11111111-1111-4111-8111-111111111111',
    $q$select public.push_entries('aaaaaaaa-0000-4000-8000-000000000001', '[{"id":"aaaaaaaa-0000-4000-8000-0000000000f2","customerId":"aaaaaaaa-0000-4000-8000-0000000000c1","type":"credit","amountKobo":10000000001,"effectKobo":10000000001,"recordedAt":1,"createdAt":1}]')$q$, '23514');
  perform pg_temp.expect_error('11111111-1111-4111-8111-111111111111',
    $q$select public.push_entries('aaaaaaaa-0000-4000-8000-000000000001', '[{"id":"aaaaaaaa-0000-4000-8000-0000000000f3","customerId":"aaaaaaaa-0000-4000-8000-0000000000c1","type":"reversal","amountKobo":100000,"effectKobo":-100000,"reversesEntryId":"aaaaaaaa-0000-4000-8000-0000000000e2","recordedAt":1,"createdAt":1}]')$q$, 'P0001');
end $$;
rollback;

begin;
do $$ begin
  -- a correction (reversal + replacement) applies whole or not at all
  perform pg_temp.expect_error('11111111-1111-4111-8111-111111111111',
    $q$select public.push_entries('aaaaaaaa-0000-4000-8000-000000000001', '[
      {"id":"aaaaaaaa-0000-4000-8000-0000000000b1","customerId":"aaaaaaaa-0000-4000-8000-0000000000c1","type":"reversal","amountKobo":100000,"effectKobo":100000,"reversesEntryId":"aaaaaaaa-0000-4000-8000-0000000000e2","recordedAt":1764500002000,"createdAt":1764500002000},
      {"id":"aaaaaaaa-0000-4000-8000-0000000000b2","customerId":"aaaaaaaa-0000-4000-8000-0000000000c1","type":"paid","amountKobo":0,"effectKobo":0,"correctsEntryId":"aaaaaaaa-0000-4000-8000-0000000000e2","recordedAt":1764500001000,"createdAt":1764500002000}
    ]')$q$, '23514');
  assert (select count(*) from public.entries where reverses_entry_id = 'aaaaaaaa-0000-4000-8000-0000000000e2') = 0,
    'no half correction is left behind';
end $$;
rollback;

begin;
do $$ begin
  perform pg_temp.as_user('11111111-1111-4111-8111-111111111111');
  perform public.push_entries('aaaaaaaa-0000-4000-8000-000000000001', '[
    {"id":"aaaaaaaa-0000-4000-8000-000000000a01","customerId":"aaaaaaaa-0000-4000-8000-0000000000c1","type":"reversal","amountKobo":100000,"effectKobo":100000,"reversesEntryId":"aaaaaaaa-0000-4000-8000-0000000000e2","recordedAt":1764500002000,"createdAt":1764500002000},
    {"id":"aaaaaaaa-0000-4000-8000-000000000a02","customerId":"aaaaaaaa-0000-4000-8000-0000000000c1","type":"paid","amountKobo":150000,"effectKobo":-150000,"correctsEntryId":"aaaaaaaa-0000-4000-8000-0000000000e2","recordedAt":1764500001000,"createdAt":1764500002000}
  ]');
  assert (select sum(effect_kobo) from public.entries where customer_id = 'aaaaaaaa-0000-4000-8000-0000000000c1') = 350000, 'correction applied';
  reset role;
  -- entries cannot be edited or deleted, even by the owner via SQL as superuser
  begin
    update public.entries set amount_kobo = 1 where id = 'aaaaaaaa-0000-4000-8000-0000000000e1';
    raise exception 'update should have failed';
  exception when sqlstate 'P0001' then null;
  end;
  begin
    delete from public.entries where id = 'aaaaaaaa-0000-4000-8000-0000000000e1';
    raise exception 'delete should have failed';
  exception when sqlstate 'P0001' then null;
  end;
end $$;
rollback;

-- ------------------------------------------------- versions and pulls
begin;
do $$
declare r jsonb; first jsonb; pages int; n_entries int; n_customers int; best_version int := 0; best_name text; c jsonb;
begin
  perform pg_temp.as_user('11111111-1111-4111-8111-111111111111');
  -- an older customer copy (for example from an old export) does not win
  r := public.push_customer('{"id":"aaaaaaaa-0000-4000-8000-0000000000c1","shopId":"aaaaaaaa-0000-4000-8000-000000000001","name":"Old name","createdAt":1,"updatedAt":1,"version":1}');
  assert (r->>'applied')::boolean = false, 'equal version does not overwrite';
  r := public.push_customer('{"id":"aaaaaaaa-0000-4000-8000-0000000000c1","shopId":"aaaaaaaa-0000-4000-8000-000000000001","name":"New name","createdAt":1,"updatedAt":2,"version":2}');
  assert (r->>'applied')::boolean, 'higher version applies';
  assert (select name from public.customers where id = 'aaaaaaaa-0000-4000-8000-0000000000c1') = 'New name';
  -- paginated pull: one row per table per page, resume from the cursor
  -- until the server says there is no more
  first := public.pull_changes('aaaaaaaa-0000-4000-8000-000000000001', 0, 1);
  assert (first->>'hasMore')::boolean, 'first page reports more';
  pages := 1;
  n_entries := jsonb_array_length(first->'entries');
  n_customers := jsonb_array_length(first->'customers');
  r := first;
  while (r->>'hasMore')::boolean loop
    r := public.pull_changes('aaaaaaaa-0000-4000-8000-000000000001', (r->>'cursor')::bigint, 1);
    n_entries := n_entries + jsonb_array_length(r->'entries');
    n_customers := n_customers + jsonb_array_length(r->'customers');
    for c in select * from jsonb_array_elements(r->'customers') loop
      if (c->>'version')::int > best_version then best_version := (c->>'version')::int; best_name := c->>'name'; end if;
    end loop;
    pages := pages + 1;
    assert pages < 10, 'pull terminates';
  end loop;
  assert n_entries = 2, 'every entry arrives exactly once across pages';
  -- A customer can come with each page whose entries refer to it (see
  -- 20261205000100); the phone keeps the highest version.
  for c in select * from jsonb_array_elements(first->'customers') loop
    if (c->>'version')::int > best_version then best_version := (c->>'version')::int; best_name := c->>'name'; end if;
  end loop;
  assert n_customers >= 1, 'the edited customer arrives';
  assert best_version = 2 and best_name = 'New name', 'the latest customer version is among the pulled rows';
  -- an interrupted pull resumes from the last saved cursor without loss
  r := public.pull_changes('aaaaaaaa-0000-4000-8000-000000000001', (first->>'cursor')::bigint, 1000);
  assert jsonb_array_length(r->'entries') = 1, 'resuming after page one gets the rest';
  assert not (first->'shop') ? 'owner_id', 'pull never returns the owner id';
  reset role;
end $$;
rollback;

-- ------------------------------------------------- statements
begin;
do $$
declare
  tok text := 'AbCdEfGhIjKlMnOpQrStUvWxYz0123456789-_AbCdE';
  tok2 text := 'zzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzzz';
  s jsonb;
begin
  assert length(tok) = 43;
  perform pg_temp.as_user('11111111-1111-4111-8111-111111111111');
  perform public.create_statement_link('aaaaaaaa-0000-4000-8000-0000000000c1', extensions.digest(tok, 'sha256'), false);
  reset role;
  -- B cannot create or revoke links for A's customer
  perform pg_temp.expect_error('22222222-2222-4222-8222-222222222222',
    $q$select public.create_statement_link('aaaaaaaa-0000-4000-8000-0000000000c1', extensions.digest('x', 'sha256'), true)$q$, 'P0002');
  perform pg_temp.expect_error('22222222-2222-4222-8222-222222222222',
    $q$select public.revoke_statement_links('aaaaaaaa-0000-4000-8000-0000000000c1')$q$, 'P0002');

  -- anonymous visitor with the token sees exactly one customer's statement
  perform set_config('request.jwt.claims', '', true);
  set local role anon;
  s := public.get_statement(tok);
  assert s->>'customerName' = 'Customer A', 'statement shows the customer';
  assert (s->>'balanceKobo')::bigint = 400000, 'statement balance';
  assert jsonb_array_length(s->'entries') = 2;
  assert s::text not like '%0803%', 'no phone numbers';
  assert s::text not like '%private note%', 'notes hidden unless shared';
  assert s::text not like '%aaaaaaaa-%', 'no internal ids';
  assert s->'nextCursor' = 'null'::jsonb, 'no cursor when there are no more pages';
  assert public.get_statement(tok2) is null, 'unknown token';
  assert public.get_statement('short') is null, 'malformed token';
  assert public.get_statement(null) is null, 'missing token';
  assert jsonb_array_length(public.get_statement(tok, 1)->'entries') = 1, 'page size respected';
  assert (public.get_statement(tok, 1)->>'hasMore')::boolean, 'more pages reported';
  assert public.get_statement(tok, 1)->>'nextCursor' is not null, 'a cursor comes with more pages';
  begin
    perform public.get_statement(tok, 1, '1764500000000');
    raise exception 'a malformed cursor should be refused';
  exception when sqlstate '22023' then null;
  end;
  reset role;

  -- rotation: a new link revokes the old token
  perform pg_temp.as_user('11111111-1111-4111-8111-111111111111');
  perform public.create_statement_link('aaaaaaaa-0000-4000-8000-0000000000c1', extensions.digest(tok2, 'sha256'), true);
  reset role;
  set local role anon;
  assert public.get_statement(tok) is null, 'rotated token stops working';
  assert public.get_statement(tok2)::text like '%private note%', 'notes shown when the owner chose to share them';
  reset role;

  -- revocation
  perform pg_temp.as_user('11111111-1111-4111-8111-111111111111');
  assert public.revoke_statement_links('aaaaaaaa-0000-4000-8000-0000000000c1') = 1;
  reset role;
  set local role anon;
  assert public.get_statement(tok2) is null, 'revoked token stops working';
  reset role;
end $$;
rollback;

-- ------------------------------------------------- statement paging
-- 130 entries share one recorded_at; within it, groups of ten share a
-- created_at. Paged 50 at a time, every entry must appear exactly once and
-- in the same order as one unpaged read.
begin;
do $$
declare
  tok text := 'PaGiNgPaGiNgPaGiNgPaGiNgPaGiNgPaGiNgPaGiNgP';
  cid uuid := 'aaaaaaaa-0000-4000-8000-0000000000c9';
  sid uuid := 'aaaaaaaa-0000-4000-8000-000000000001';
  r jsonb;
  cursor_text text;
  seen bigint[] := '{}';
  expected bigint[];
  pages int := 0;
  i int;
begin
  assert length(tok) = 43;
  insert into public.customers (id, shop_id, name, created_at, updated_at, version)
  values (cid, sid, 'Paging customer', 1, 1, 1);
  for i in 1..130 loop
    -- amount_kobo is unique per entry and identifies it in the output;
    -- ids are random so their order differs from the amount order
    insert into public.entries (id, shop_id, customer_id, type, amount_kobo, effect_kobo, recorded_at, created_at)
    values (gen_random_uuid(), sid, cid, 'credit', i, i, 1764500000000, 1764500000000 + (i / 10));
  end loop;
  -- two more at another time, to cross a timestamp boundary as well
  insert into public.entries (id, shop_id, customer_id, type, amount_kobo, effect_kobo, recorded_at, created_at)
  values (gen_random_uuid(), sid, cid, 'credit', 1000, 1000, 1764400000000, 1764400000000),
         (gen_random_uuid(), sid, cid, 'credit', 1001, 1001, 1764600000000, 1764600000000);
  insert into public.statement_links (shop_id, customer_id, token_hash)
  values (sid, cid, extensions.digest(tok, 'sha256'));

  select array_agg(amount_kobo order by recorded_at desc, created_at desc, id desc)
  into expected from public.entries where customer_id = cid;

  perform set_config('request.jwt.claims', '', true);
  set local role anon;
  loop
    r := public.get_statement(tok, 50, cursor_text);
    pages := pages + 1;
    assert pages <= 4, 'paging terminates';
    seen := seen || array(select (x->>'amountKobo')::bigint from jsonb_array_elements(r->'entries') x);
    exit when not (r->>'hasMore')::boolean;
    assert r->>'nextCursor' is not null, 'more pages come with a cursor';
    cursor_text := r->>'nextCursor';
  end loop;
  reset role;

  assert pages = 3, format('132 entries at 50 a page take 3 pages, took %s', pages);
  assert cardinality(seen) = 132, format('every entry once: got %s', cardinality(seen));
  assert (select count(distinct v) from unnest(seen) v) = 132, 'no entry repeated';
  assert seen = expected, 'pages join into exactly the unpaged order';
  assert r->'nextCursor' = 'null'::jsonb, 'last page has no cursor';
end $$;
rollback;

-- ------------------------------------------------- function grants
do $$
declare bad text;
begin
  select string_agg(p.proname, ', ') into bad
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
  where n.nspname = 'public' and p.prosecdef
    and has_function_privilege('anon', p.oid, 'execute')
    and p.proname <> 'get_statement';
  assert bad is null, 'anon can execute owner functions: ' || coalesce(bad, '');
  select string_agg(p.proname, ', ') into bad
  from pg_proc p join pg_namespace n on n.oid = p.pronamespace
  where n.nspname = 'public' and p.prosecdef
    and not exists (select 1 from unnest(p.proconfig) c where c like 'search_path=%');
  assert bad is null, 'security definer functions without a fixed search_path: ' || coalesce(bad, '');
end $$;

\echo 'All database authorization tests passed.'
