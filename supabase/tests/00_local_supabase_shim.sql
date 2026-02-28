-- LOCAL TEST ONLY. Never run this against a Supabase project.
--
-- A minimal stand-in for the parts of Supabase the migrations rely on, so
-- they can be tested on a plain PostgreSQL 16: the anon, authenticated and
-- service_role roles, auth.users, auth.uid() (same lookup Supabase uses),
-- and the extensions schema. It does not reproduce PostgREST, JWT checks,
-- Supabase Auth or the hosted platform.
create role anon nologin;
create role authenticated nologin;
create role service_role nologin bypassrls;
create schema auth;
create schema extensions;
create table auth.users (id uuid primary key, email text);
create function auth.uid() returns uuid language sql stable as $$
  select coalesce(
    nullif(current_setting('request.jwt.claim.sub', true), ''),
    (nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'sub')
  )::uuid
$$;
grant usage on schema public, auth, extensions to anon, authenticated, service_role;
grant execute on function auth.uid() to anon, authenticated, service_role;
