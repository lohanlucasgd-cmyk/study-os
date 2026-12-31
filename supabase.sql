create table if not exists studyos (code text primary key, data jsonb not null, updated_at bigint not null default 0);
alter table studyos enable row level security;
create or replace function get_state(p_code text) returns jsonb language sql security definer set search_path=public as $$ select data from studyos where code=p_code $$;
create or replace function put_state(p_code text, p_data jsonb, p_updated bigint) returns void language sql security definer set search_path=public as $$ insert into studyos(code,data,updated_at) values(p_code,p_data,p_updated) on conflict (code) do update set data=excluded.data, updated_at=excluded.updated_at where studyos.updated_at <= excluded.updated_at $$;
grant execute on function get_state(text), put_state(text,jsonb,bigint) to anon;
