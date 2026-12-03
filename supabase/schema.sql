-- شغّل هذا الملف كاملاً في Supabase > SQL Editor
-- ثم: Authentication > Providers > Email > أوقف "Confirm email"

create table public.profiles (
  id uuid primary key references auth.users on delete cascade,
  phone text unique not null,
  name text,
  balance numeric(12,2) not null default 0 check (balance >= 0),
  is_admin boolean not null default false,
  active boolean not null default true,
  created_at timestamptz not null default now()
);
create table public.offers (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  description text,
  price numeric(12,2) not null check (price >= 0),
  data_size text,
  validity text,
  validity_days int check (validity_days > 0),
  image_url text,
  status text not null default 'active' check (status in ('active','disabled')),
  created_at timestamptz not null default now()
);
create table public.orders (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  offer_id uuid references public.offers(id) on delete set null,
  offer_title text,
  target_phone text not null,
  amount numeric(12,2) not null,
  expires_at timestamptz,
  status text not null default 'pending' check (status in ('pending','accepted','processing','completed','rejected')),
  created_at timestamptz not null default now()
);
create table public.wallet_tx (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  amount numeric(12,2) not null,
  type text not null check (type in ('topup','deduct','order','refund')),
  description text,
  status text not null default 'completed',
  created_at timestamptz not null default now()
);
create table public.customers (
  id uuid primary key default gen_random_uuid(),
  phone text unique not null,
  name text,
  created_at timestamptz not null default now()
);

create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path = public as
$$ select coalesce((select is_admin from public.profiles where id = auth.uid()), false) $$;

create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
declare ph text := split_part(new.email, '@', 1);
        nm text := coalesce(nullif(new.raw_user_meta_data->>'name', ''), 'مستخدم');
begin
  insert into public.profiles(id, phone, name) values (new.id, ph, nm);
  insert into public.customers(phone, name) values (ph, nm) on conflict (phone) do nothing;
  return new;
end $$;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

create or replace function public.place_order(p_offer uuid, p_target text) returns uuid
language plpgsql security definer set search_path = public as $$
declare u public.profiles; o public.offers; oid uuid;
begin
  if auth.uid() is null then raise exception 'not_authenticated'; end if;
  if p_target !~ '^0[567][0-9]{8}$' then raise exception 'invalid_phone'; end if;
  select * into u from public.profiles where id = auth.uid() for update;
  if not found or not u.active then raise exception 'account_disabled'; end if;
  select * into o from public.offers where id = p_offer and status = 'active';
  if not found then raise exception 'offer_unavailable'; end if;
  if u.balance < o.price then raise exception 'insufficient_balance'; end if;
  update public.profiles set balance = balance - o.price where id = u.id;
  insert into public.orders(user_id, offer_id, offer_title, target_phone, amount, expires_at)
    values (u.id, o.id, o.title, p_target, o.price,
      case when o.validity_days is not null then now() + make_interval(days => o.validity_days) end) returning id into oid;
  insert into public.wallet_tx(user_id, amount, type, description)
    values (u.id, -o.price, 'order', 'طلب عرض: ' || o.title);
  return oid;
end $$;

create or replace function public.admin_adjust_balance(p_user uuid, p_amount numeric, p_desc text) returns void
language plpgsql security definer set search_path = public as $$
declare b numeric;
begin
  if not public.is_admin() then raise exception 'not_admin'; end if;
  if p_amount = 0 then raise exception 'invalid_amount'; end if;
  select balance into b from public.profiles where id = p_user for update;
  if not found then raise exception 'user_not_found'; end if;
  if b + p_amount < 0 then raise exception 'negative_balance'; end if;
  update public.profiles set balance = balance + p_amount where id = p_user;
  insert into public.wallet_tx(user_id, amount, type, description)
    values (p_user, p_amount, case when p_amount > 0 then 'topup' else 'deduct' end, p_desc);
end $$;

create or replace function public.admin_set_order_status(p_order uuid, p_status text) returns void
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
  update public.orders set status = p_status where id = p_order;
end $$;

create or replace function public.admin_set_active(p_user uuid, p_active boolean) returns void
language plpgsql security definer set search_path = public as $$
begin
  if not public.is_admin() then raise exception 'not_admin'; end if;
  update public.profiles set active = p_active where id = p_user;
end $$;

revoke execute on function public.place_order(uuid, text), public.admin_adjust_balance(uuid, numeric, text),
  public.admin_set_order_status(uuid, text), public.admin_set_active(uuid, boolean) from public, anon;
grant execute on function public.place_order(uuid, text), public.admin_adjust_balance(uuid, numeric, text),
  public.admin_set_order_status(uuid, text), public.admin_set_active(uuid, boolean) to authenticated;

alter table public.profiles enable row level security;
alter table public.offers enable row level security;
alter table public.orders enable row level security;
alter table public.wallet_tx enable row level security;
alter table public.customers enable row level security;

create policy profiles_select on public.profiles for select to authenticated using (id = auth.uid() or public.is_admin());
create policy profiles_update_own on public.profiles for update to authenticated using (id = auth.uid()) with check (id = auth.uid());
create policy offers_select on public.offers for select to authenticated using (status = 'active' or public.is_admin());
create policy offers_admin_ins on public.offers for insert to authenticated with check (public.is_admin());
create policy offers_admin_upd on public.offers for update to authenticated using (public.is_admin()) with check (public.is_admin());
create policy offers_admin_del on public.offers for delete to authenticated using (public.is_admin());
create policy orders_select on public.orders for select to authenticated using (user_id = auth.uid() or public.is_admin());
create policy tx_select on public.wallet_tx for select to authenticated using (user_id = auth.uid() or public.is_admin());
create policy customers_select on public.customers for select to authenticated using (public.is_admin());

-- المستخدم لا يستطيع تعديل الرصيد: فقط قراءة + تعديل الاسم
revoke all on public.profiles, public.orders, public.wallet_tx, public.customers, public.offers from anon, authenticated;
grant select on public.profiles, public.orders, public.wallet_tx, public.customers to authenticated;
grant update (name) on public.profiles to authenticated;
grant select, insert, update, delete on public.offers to authenticated;

alter publication supabase_realtime add table public.profiles, public.offers, public.orders, public.wallet_tx;

-- بطاقات الرصيد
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

-- إعدادات وملاحظات الطلبات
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

-- لإنشاء حساب المدير: سجّل حساباً عادياً من التطبيق ثم شغّل (غيّر الرقم):
-- update public.profiles set is_admin = true where phone = '0550000000';
