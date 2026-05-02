-- Tests for 20261205000100_recovery_and_statements.sql: finding the
-- owner's book from a new phone, restoring it page by page, statement
-- links for archived customers, and the statement index.

\set ON_ERROR_STOP on
set client_min_messages = warning;

-- Test data only: owner C with a book, owner D without one.
insert into auth.users (id, email) values
  ('33333333-3333-4333-8333-333333333333', 'owner-c@example.test'),
  ('44444444-4444-4444-8444-444444444444', 'owner-d@example.test');

create function pg_temp.as_user(who uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims', json_build_object('sub', who)::text, true);
  execute 'set local role authenticated';
end $$;

-- ------------------------------------------------------------ setup
-- Shop C with one customer, three entries, then a later edit of the
-- customer, so the customer's change_seq is above its entries'.
begin;
select pg_temp.as_user('33333333-3333-4333-8333-333333333333');
select public.push_shop('{"id":"cccccccc-0000-4000-8000-000000000001","name":"Shop C","phone":"0803 000 0003","createdAt":1764500000000,"updatedAt":1764500000000,"version":1}');
select public.push_customer('{"id":"cccccccc-0000-4000-8000-0000000000c1","shopId":"cccccccc-0000-4000-8000-000000000001","name":"First name","createdAt":1764500000000,"updatedAt":1764500000000,"version":1}');
select public.push_customer('{"id":"cccccccc-0000-4000-8000-0000000000c2","shopId":"cccccccc-0000-4000-8000-000000000001","name":"Second customer","createdAt":1764500000000,"updatedAt":1764500000000,"version":1}');
select public.push_entries('cccccccc-0000-4000-8000-000000000001', '[
  {"id":"cccccccc-0000-4000-8000-0000000000e1","customerId":"cccccccc-0000-4000-8000-0000000000c1","type":"credit","amountKobo":700000,"effectKobo":700000,"recordedAt":1764500000000,"createdAt":1764500000000},
  {"id":"cccccccc-0000-4000-8000-0000000000e2","customerId":"cccccccc-0000-4000-8000-0000000000c1","type":"paid","amountKobo":200000,"effectKobo":-200000,"recordedAt":1764500001000,"createdAt":1764500001000},
  {"id":"cccccccc-0000-4000-8000-0000000000e3","customerId":"cccccccc-0000-4000-8000-0000000000c2","type":"credit","amountKobo":50000,"effectKobo":50000,"recordedAt":1764500002000,"createdAt":1764500002000}
]');
select public.push_customer('{"id":"cccccccc-0000-4000-8000-0000000000c1","shopId":"cccccccc-0000-4000-8000-000000000001","name":"Edited name","createdAt":1764500000000,"updatedAt":1764500009000,"version":2}');
reset role;
commit;

-- ------------------------------------------------------------ my_shop
begin;
do $$
declare s jsonb;
begin
  perform pg_temp.as_user('33333333-3333-4333-8333-333333333333');
  s := public.my_shop();
  assert s->>'id' = 'cccccccc-0000-4000-8000-000000000001', 'owner finds their shop';
  assert s->>'name' = 'Shop C' and (s->>'version')::int = 1, 'shop fields';
  assert not s ? 'owner_id', 'owner id is never returned';
  reset role;
  perform pg_temp.as_user('44444444-4444-4444-8444-444444444444');
  assert public.my_shop() is null, 'an account without a book gets null, not another shop';
  reset role;
end $$;
rollback;

begin;
do $$
begin
  perform set_config('request.jwt.claims', '', true);
  set local role anon;
  begin
    perform public.my_shop();
    raise exception 'anonymous callers must not reach my_shop';
  exception when insufficient_privilege then null;
  end;
  reset role;
end $$;
rollback;

-- ------------------------------------------------- restore on a new phone
-- A phone that starts empty pulls one row at a time. Every entry's
-- customer must already be known when the entry arrives, and every row
-- must arrive.
begin;
do $$
declare
  r jsonb; cur bigint := 0; pages int := 0;
  known uuid[] := '{}'; entries_seen uuid[] := '{}';
  e jsonb; c jsonb; names jsonb := '{}';
begin
  perform pg_temp.as_user('33333333-3333-4333-8333-333333333333');
  loop
    r := public.pull_changes('cccccccc-0000-4000-8000-000000000001', cur, 1);
    pages := pages + 1;
    assert pages < 20, 'restore terminates';
    for c in select * from jsonb_array_elements(r->'customers') loop
      known := known || (c->>'id')::uuid;
      -- keep the highest version, as the phone does
      if not names ? (c->>'id') or (names->(c->>'id')->>'version')::int < (c->>'version')::int then
        names := names || jsonb_build_object(c->>'id', c);
      end if;
    end loop;
    for e in select * from jsonb_array_elements(r->'entries') loop
      assert (e->>'customer_id')::uuid = any (known),
        format('entry %s arrived before its customer', e->>'id');
      entries_seen := entries_seen || (e->>'id')::uuid;
    end loop;
    cur := (r->>'cursor')::bigint;
    exit when not (r->>'hasMore')::boolean;
  end loop;
  assert cardinality(entries_seen) = 3, 'all three entries arrive';
  assert (select count(distinct v) from unnest(entries_seen) v) = 3, 'no entry twice';
  assert names->'cccccccc-0000-4000-8000-0000000000c1'->>'name' = 'Edited name', 'the latest customer version wins';
  assert (select count(*) from jsonb_object_keys(names)) = 2, 'both customers arrive';
  reset role;
end $$;
rollback;

-- ------------------------------------------- archived customers' links
begin;
do $$
declare tok text := 'ArChIvEdArChIvEdArChIvEdArChIvEdArChIvEdArC';
begin
  assert length(tok) = 43;
  perform pg_temp.as_user('33333333-3333-4333-8333-333333333333');
  perform public.create_statement_link('cccccccc-0000-4000-8000-0000000000c1', extensions.digest(tok, 'sha256'), false);
  reset role;
  set local role anon;
  assert public.get_statement(tok)->>'customerName' = 'Edited name', 'link works before archiving';
  reset role;

  perform pg_temp.as_user('33333333-3333-4333-8333-333333333333');
  perform public.push_customer('{"id":"cccccccc-0000-4000-8000-0000000000c1","shopId":"cccccccc-0000-4000-8000-000000000001","name":"Edited name","createdAt":1764500000000,"updatedAt":1764500010000,"version":3,"archivedAt":1764500010000}');
  reset role;
  set local role anon;
  assert public.get_statement(tok) is null, 'an archived customer''s link answers like a revoked one';
  reset role;

  perform pg_temp.as_user('33333333-3333-4333-8333-333333333333');
  perform public.push_customer('{"id":"cccccccc-0000-4000-8000-0000000000c1","shopId":"cccccccc-0000-4000-8000-000000000001","name":"Edited name","createdAt":1764500000000,"updatedAt":1764500011000,"version":4}');
  reset role;
  set local role anon;
  assert public.get_statement(tok)->>'customerName' = 'Edited name', 'unarchiving brings the same link back';
  reset role;
end $$;
rollback;

-- ------------------------------------------------------ statement index
-- 200 customers with 100 entries each, plus one customer with 5,000. For
-- the long history, the first page and a page after a cursor both read
-- straight from the new index, in order, with no sort.
begin;
do $$
declare plan text; line text; q text;
begin
  insert into public.customers (id, shop_id, name, created_at, updated_at, version)
  select ('cccccccc-1111-4000-8000-' || lpad(g::text, 12, '0'))::uuid,
         'cccccccc-0000-4000-8000-000000000001', 'Bulk ' || g, 1, 1, 1
  from generate_series(1, 201) g;
  insert into public.entries (id, shop_id, customer_id, type, amount_kobo, effect_kobo, recorded_at, created_at)
  select gen_random_uuid(), 'cccccccc-0000-4000-8000-000000000001',
         ('cccccccc-1111-4000-8000-' || lpad(((g % 200) + 1)::text, 12, '0'))::uuid,
         'credit', 100, 100, 1764500000000 + g * 1000, 1764500000000 + g * 1000
  from generate_series(1, 20000) g;
  insert into public.entries (id, shop_id, customer_id, type, amount_kobo, effect_kobo, recorded_at, created_at)
  select gen_random_uuid(), 'cccccccc-0000-4000-8000-000000000001',
         'cccccccc-1111-4000-8000-000000000201', 'credit', 100, 100,
         1764500000000 + (g / 3) * 1000, 1764500000000 + g
  from generate_series(1, 5000) g;
  analyze public.entries;
  foreach q in array array[
    $q$explain (costs off) select * from public.entries e
       where e.customer_id = 'cccccccc-1111-4000-8000-000000000201'
       order by e.recorded_at desc, e.created_at desc, e.id desc limit 51$q$,
    $q$explain (costs off) select * from public.entries e
       where e.customer_id = 'cccccccc-1111-4000-8000-000000000201'
         and (e.recorded_at, e.created_at, e.id) < (1764500800000, 1764500002400, 'ffffffff-ffff-4fff-bfff-ffffffffffff'::uuid)
       order by e.recorded_at desc, e.created_at desc, e.id desc limit 51$q$
  ] loop
    plan := '';
    for line in execute q loop plan := plan || line || E'\n'; end loop;
    assert plan like '%Index Scan using entries_customer_statement%', 'statement page uses the statement index: ' || plan;
    assert plan not like '%Sort%', 'statement page needs no sort: ' || plan;
  end loop;
end $$;
rollback;

\echo 'All recovery and statement tests passed.'
