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

-- 3) Limite de 3 contas (vale mesmo se alguém chamar a API direto)
create or replace function public.limit_signups()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if (select count(*) from auth.users) >= 3 then
    raise exception 'Limite de 3 contas atingido.';
  end if;
  return new;
end;
$$;

drop trigger if exists limit_signups_trigger on auth.users;
create trigger limit_signups_trigger
  before insert on auth.users
  for each row execute function public.limit_signups();
