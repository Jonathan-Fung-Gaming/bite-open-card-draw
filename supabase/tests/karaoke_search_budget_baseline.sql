-- Only the disposable PostgreSQL CI database needs these Supabase roles.
create role anon nologin;
create role authenticated nologin;
create role service_role nologin;
