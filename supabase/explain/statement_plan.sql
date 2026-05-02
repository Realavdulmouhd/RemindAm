-- Prints the plans PostgreSQL uses inside get_statement, for review. Run
-- with: tool/test_database.sh --explain. Test data only.
\set ON_ERROR_STOP on
set client_min_messages = warning;
insert into auth.users (id, email) values ('55555555-5555-4555-8555-555555555555', 'owner-e@example.test');
insert into public.shops (id, owner_id, name, created_at, updated_at, version)
values ('eeeeeeee-0000-4000-8000-000000000001', '55555555-5555-4555-8555-555555555555', 'Shop E', 1, 1, 1);
insert into public.customers (id, shop_id, name, created_at, updated_at, version)
select ('eeeeeeee-1111-4000-8000-' || lpad(g::text, 12, '0'))::uuid, 'eeeeeeee-0000-4000-8000-000000000001', 'Customer ' || g, 1, 1, 1
from generate_series(1, 200) g;
-- 200 customers with 100 entries each; customer 1 has 5,000 more, many
-- sharing a recorded time.
insert into public.entries (id, shop_id, customer_id, type, amount_kobo, effect_kobo, recorded_at, created_at)
select gen_random_uuid(), 'eeeeeeee-0000-4000-8000-000000000001',
       ('eeeeeeee-1111-4000-8000-' || lpad(((g % 200) + 1)::text, 12, '0'))::uuid,
       'credit', 100, 100, 1764500000000 + g * 1000, 1764500000000 + g * 1000
from generate_series(1, 20000) g;
insert into public.entries (id, shop_id, customer_id, type, amount_kobo, effect_kobo, recorded_at, created_at)
select gen_random_uuid(), 'eeeeeeee-0000-4000-8000-000000000001', 'eeeeeeee-1111-4000-8000-000000000001',
       'credit', 100, 100, 1764500000000 + (g / 3) * 1000, 1764500000000 + g
from generate_series(1, 5000) g;
insert into public.statement_links (shop_id, customer_id, token_hash)
values ('eeeeeeee-0000-4000-8000-000000000001', 'eeeeeeee-1111-4000-8000-000000000001',
        extensions.digest('ExPlAiNeXpLaInExPlAiNeXpLaInExPlAiNeXpLaInE', 'sha256'));
analyze;

load 'auto_explain';
set auto_explain.log_min_duration = 0;
set auto_explain.log_nested_statements = on;
set auto_explain.log_analyze = on;
set auto_explain.log_timing = off;
set auto_explain.log_buffers = off;
set client_min_messages = log;
\echo '== first page'
select jsonb_array_length(public.get_statement('ExPlAiNeXpLaInExPlAiNeXpLaInExPlAiNeXpLaInE', 50)->'entries') as entries;
\echo '== second page'
select jsonb_array_length(public.get_statement('ExPlAiNeXpLaInExPlAiNeXpLaInExPlAiNeXpLaInE', 50,
  public.get_statement('ExPlAiNeXpLaInExPlAiNeXpLaInExPlAiNeXpLaInE', 50)->>'nextCursor')->'entries') as entries;
