-- STUDY OS multiusuário — rode no SQL Editor do Supabase (projeto xbaegfhhhhgvhjqswtyn).
-- Não apaga nem altera as tabelas antigas (studyos, studyos_items).
-- Reexecutável: pode rodar de novo sem duplicar nada.

-- 1) Itens por usuário (mesmo modelo de sync por item de antes)
create table if not exists public.user_items (
  user_id    uuid not null references auth.users(id) on delete cascade,
  kind       text not null,
  id         text not null,
  data       jsonb,
  updated_at bigint not null default 0,
  deleted    boolean not null default false,
  seq        bigint generated always as identity,
  primary key (user_id, kind, id)
);
create index if not exists user_items_user_seq_idx on public.user_items (user_id, seq);

alter table public.user_items enable row level security;

drop policy if exists "user_items_select_own" on public.user_items;
drop policy if exists "user_items_insert_own" on public.user_items;
drop policy if exists "user_items_update_own" on public.user_items;
drop policy if exists "user_items_delete_own" on public.user_items;

create policy "user_items_select_own" on public.user_items
  for select to authenticated using (user_id = auth.uid());
create policy "user_items_insert_own" on public.user_items
  for insert to authenticated with check (user_id = auth.uid());
create policy "user_items_update_own" on public.user_items
  for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy "user_items_delete_own" on public.user_items
  for delete to authenticated using (user_id = auth.uid());

-- 2) RPC de sincronização: usa auth.uid(), nunca recebe user_id do cliente.
--    p_items: [{kind,id,data,updated_at,deleted}]  |  retorna {items:[...], seq:n}
create or replace function public.sync_items_user(p_since bigint, p_items jsonb)
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  v_item jsonb;
  v_seq bigint;
begin
  if v_uid is null then
    raise exception 'não autenticado';
  end if;

  for v_item in select * from jsonb_array_elements(coalesce(p_items, '[]'::jsonb))
  loop
    insert into public.user_items (user_id, kind, id, data, updated_at, deleted)
    values (
      v_uid,
      v_item->>'kind',
      v_item->>'id',
      case when coalesce((v_item->>'deleted')::boolean, false) then null else v_item->'data' end,
      coalesce((v_item->>'updated_at')::bigint, 0),
      coalesce((v_item->>'deleted')::boolean, false)
    )
    on conflict (user_id, kind, id) do update
      set data = excluded.data,
          updated_at = excluded.updated_at,
          deleted = excluded.deleted
      where public.user_items.updated_at <= excluded.updated_at;
  end loop;

  select coalesce(max(seq), coalesce(p_since, 0)) into v_seq
    from public.user_items where user_id = v_uid;

  return jsonb_build_object(
    'seq', v_seq,
    'items', coalesce((
      select jsonb_agg(jsonb_build_object(
        'kind', kind, 'id', id, 'data', data,
        'updated_at', updated_at, 'deleted', deleted) order by seq)
      from public.user_items
      where user_id = v_uid and seq > coalesce(p_since, 0)
    ), '[]'::jsonb)
  );
end;
$$;

revoke all on function public.sync_items_user(bigint, jsonb) from public, anon;
grant execute on function public.sync_items_user(bigint, jsonb) to authenticated;

-- 3) Limite de 50 contas (vale mesmo se alguém chamar a API direto)
create or replace function public.limit_signups()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if (select count(*) from auth.users) >= 50 then
    raise exception 'Limite de 50 contas atingido.';
  end if;
  return new;
end;
$$;

drop trigger if exists limit_signups_trigger on auth.users;
create trigger limit_signups_trigger
  before insert on auth.users
  for each row execute function public.limit_signups();

-- 4) Username único (4-12, só minúsculas e números)
create table if not exists public.usernames (
  username text primary key check (username ~ '^[a-z0-9]{4,12}$'),
  user_id uuid not null unique references auth.users(id) on delete cascade,
  email text not null,
  created_at timestamptz not null default now()
);
alter table public.usernames enable row level security;
-- sem policies: ninguém lê/escreve direto; só via RPCs security definer abaixo

create or replace function public.claim_username(p_username text)
returns text language plpgsql security definer set search_path = public as $$
declare v_uid uuid := auth.uid(); v_email text; v_cur text;
begin
  if v_uid is null then raise exception 'não autenticado'; end if;
  if p_username !~ '^[a-z0-9]{4,12}$' then raise exception 'username inválido'; end if;
  select username into v_cur from public.usernames where user_id = v_uid;
  if v_cur is not null then
    if v_cur = p_username then return v_cur; end if;
    raise exception 'username já definido';
  end if;
  select email into v_email from auth.users where id = v_uid;
  insert into public.usernames(username,user_id,email) values(p_username,v_uid,v_email);
  return p_username;
exception when unique_violation then raise exception 'username em uso';
end; $$;
revoke all on function public.claim_username(text) from public, anon;
grant execute on function public.claim_username(text) to authenticated;

create or replace function public.my_username()
returns text language sql security definer set search_path = public as $$
  select username from public.usernames where user_id = auth.uid();
$$;
revoke all on function public.my_username() from public, anon;
grant execute on function public.my_username() to authenticated;

-- Login por username: resolve username -> email (trade-off: quem sabe o username descobre o email;
-- necessário porque o Supabase Auth só loga por email/senha)
create or replace function public.resolve_username(p_username text)
returns text language sql security definer set search_path = public as $$
  select email from public.usernames where username = p_username;
$$;
revoke all on function public.resolve_username(text) from public;
grant execute on function public.resolve_username(text) to anon, authenticated;

-- Correção sync (01/01/2027, correcao-sync.sql): edições/exclusões precisam
-- gerar seq novo para chegar aos outros aparelhos.
create or replace function public.bump_seq() returns trigger language plpgsql
security definer set search_path = public as $$
begin
  new.seq := nextval(pg_get_serial_sequence('public.user_items','seq'));
  return new;
end $$;
drop trigger if exists user_items_bump_seq on public.user_items;
create trigger user_items_bump_seq before update on public.user_items
  for each row execute function public.bump_seq();
