alter table public.offers add column if not exists validity_days int check (validity_days > 0);
alter table public.orders add column if not exists expires_at timestamptz;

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

