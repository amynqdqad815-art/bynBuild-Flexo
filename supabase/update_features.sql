create table if not exists public.settings (key text primary key, value text);
alter table public.settings enable row level security;
drop policy if exists settings_select on public.settings;
drop policy if exists settings_ins on public.settings;
drop policy if exists settings_upd on public.settings;
drop policy if exists settings_del on public.settings;
create policy settings_select on public.settings for select to authenticated using (true);
create policy settings_ins on public.settings for insert to authenticated with check (public.is_admin());
create policy settings_upd on public.settings for update to authenticated using (public.is_admin()) with check (public.is_admin());
create policy settings_del on public.settings for delete to authenticated using (public.is_admin());
revoke all on public.settings from anon, authenticated;
grant select, insert, update, delete on public.settings to authenticated;
do $$ begin alter publication supabase_realtime add table public.settings; exception when duplicate_object then null; end $$;

alter table public.orders add column if not exists admin_note text;

drop function if exists public.admin_set_order_status(uuid, text);
create or replace function public.admin_set_order_status(p_order uuid, p_status text, p_note text default null) returns void
language plpgsql security definer set search_path = public as $$
declare o public.orders;
begin
  if not public.is_admin() then raise exception 'not_admin'; end if;
  select * into o from public.orders where id = p_order for update;
  if not found then raise exception 'order_not_found'; end if;
  if o.status in ('completed', 'rejected') then raise exception 'order_final'; end if;
  if p_status = 'rejected' then
    update public.profiles set balance = balance + o.amount where id = o.user_id;
    insert into public.wallet_tx(user_id, amount, type, description)
      values (o.user_id, o.amount, 'refund', 'استرجاع طلب مرفوض: ' || coalesce(o.offer_title, ''));
  end if;
  update public.orders
    set status = p_status,
        admin_note = coalesce(nullif(trim(coalesce(p_note, '')), ''), admin_note)
    where id = p_order;
end $$;
revoke execute on function public.admin_set_order_status(uuid, text, text) from public, anon;
grant execute on function public.admin_set_order_status(uuid, text, text) to authenticated;
