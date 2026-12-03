create table if not exists public.cards (
  id uuid primary key default gen_random_uuid(),
  code text unique not null,
  amount numeric(12,2) not null check (amount > 0),
  used_by uuid references public.profiles(id) on delete set null,
  used_at timestamptz,
  created_at timestamptz not null default now()
);
create table if not exists public.card_attempts (
  id bigserial primary key,
  user_id uuid not null references public.profiles(id) on delete cascade,
  attempted_at timestamptz not null default now()
);
alter table public.cards enable row level security;
alter table public.card_attempts enable row level security;
drop policy if exists cards_admin_select on public.cards;
drop policy if exists cards_admin_delete on public.cards;
create policy cards_admin_select on public.cards for select to authenticated using (public.is_admin());
create policy cards_admin_delete on public.cards for delete to authenticated using (public.is_admin() and used_at is null);
revoke all on public.cards, public.card_attempts from anon, authenticated;
grant select, delete on public.cards to authenticated;

create or replace function public.redeem_card(p_code text) returns jsonb
language plpgsql security definer set search_path = public as $$
declare u public.profiles; c public.cards; norm text;
begin
  if auth.uid() is null then raise exception 'not_authenticated'; end if;
  select * into u from public.profiles where id = auth.uid() for update;
  if not found or not u.active then raise exception 'account_disabled'; end if;
  if (select count(*) from public.card_attempts where user_id = u.id and attempted_at > now() - interval '15 minutes') >= 5 then
    return jsonb_build_object('status', 'locked');
  end if;
  norm := upper(regexp_replace(coalesce(p_code, ''), '[^0-9A-Za-z]', '', 'g'));
  select * into c from public.cards where code = norm for update;
  if not found then
    insert into public.card_attempts(user_id) values (u.id);
    return jsonb_build_object('status', 'invalid');
  end if;
  if c.used_at is not null then
    insert into public.card_attempts(user_id) values (u.id);
    return jsonb_build_object('status', 'used');
  end if;
  update public.cards set used_by = u.id, used_at = now() where id = c.id;
  update public.profiles set balance = balance + c.amount where id = u.id;
  insert into public.wallet_tx(user_id, amount, type, description)
    values (u.id, c.amount, 'topup', 'شحن ببطاقة رصيد');
  delete from public.card_attempts where user_id = u.id;
  return jsonb_build_object('status', 'ok', 'amount', c.amount);
end $$;

create or replace function public.admin_create_cards(p_amount numeric, p_count int) returns setof text
language plpgsql security definer set search_path = public as $$
declare i int; h text; cd text;
begin
  if not public.is_admin() then raise exception 'not_admin'; end if;
  if p_amount <= 0 or p_count < 1 or p_count > 100 then raise exception 'invalid_amount'; end if;
  for i in 1..p_count loop
    h := replace(gen_random_uuid()::text, '-', '');
    cd := upper(substr(h, 1, 12) || substr(h, 21, 8));
    insert into public.cards(code, amount) values (cd, p_amount);
    return next cd;
  end loop;
end $$;

revoke execute on function public.redeem_card(text), public.admin_create_cards(numeric, int) from public, anon;
grant execute on function public.redeem_card(text), public.admin_create_cards(numeric, int) to authenticated;

alter publication supabase_realtime add table public.cards;
