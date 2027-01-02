-- Corrige a sincronização: edições e exclusões não chegavam aos outros aparelhos,
-- porque "seq" só mudava quando o item era criado. Rode uma vez no SQL Editor.
create or replace function public.bump_seq() returns trigger language plpgsql
security definer set search_path = public as $$
begin
  new.seq := nextval(pg_get_serial_sequence('public.user_items','seq'));
  return new;
end $$;
drop trigger if exists user_items_bump_seq on public.user_items;
create trigger user_items_bump_seq before update on public.user_items
  for each row execute function public.bump_seq();
-- reenvia o que já tinha sido editado antes
update public.user_items set updated_at = updated_at;
