-- Migração dos dados antigos do dono (Lohan) para a conta nova.
-- Rode DEPOIS de: 1) rodar supabase-multiuser.sql e 2) criar sua conta no site.
-- Não apaga nada da tabela antiga. Reexecutável (só atualiza se for mais novo).
--
-- PASSO 1 — descubra seu user_id e o code antigo:
--   select id, email from auth.users;
--   select distinct code from public.studyos_items;
--
-- PASSO 2 — troque os dois valores abaixo e rode o insert.

-- >>> TROQUE AQUI <<<
-- user_id: 00000000-0000-0000-0000-000000000000
-- code antigo: COLE_AQUI_O_CODE_ANTIGO

insert into public.user_items (user_id, kind, id, data, updated_at, deleted)
select
  '00000000-0000-0000-0000-000000000000'::uuid,
  kind, id, data, updated_at, deleted
from public.studyos_items
where code = 'COLE_AQUI_O_CODE_ANTIGO'
on conflict (user_id, kind, id) do update
  set data = excluded.data,
      updated_at = excluded.updated_at,
      deleted = excluded.deleted
  where public.user_items.updated_at <= excluded.updated_at;

-- PASSO 3 — confira quantos itens vieram (troque o user_id de novo):
--   select kind, count(*) from public.user_items
--   where user_id = '00000000-0000-0000-0000-000000000000' group by kind;
--
-- Depois disso, abra o site logado na sua conta: seus dados antigos aparecem.
-- Se o perfil antigo não tiver bimestre/trimestre, ajuste em Ajustes > Perfil.
