alter table public.orders
  add column if not exists picked_up_at date;

create index if not exists orders_owner_pickup_idx
  on public.orders (owner_id, picked_up_at);
