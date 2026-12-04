create table if not exists public.customers (
  owner_id uuid not null references auth.users (id) on delete cascade,
  phone text not null check (phone ~ '^[0-9]{10}$'),
  primary_contact_name text not null,
  family_members jsonb not null default '[]'::jsonb
    check (jsonb_typeof(family_members) = 'array'),
  updated_at timestamptz not null default now(),
  primary key (owner_id, phone)
);

create table if not exists public.orders (
  owner_id uuid not null references auth.users (id) on delete cascade,
  id text not null,
  phone text not null check (phone ~ '^[0-9]{10}$'),
  family_member_id text not null,
  customer_name text not null,
  category text not null check (category in ('new_stitching', 'alteration')),
  garments jsonb not null default '[]'::jsonb
    check (jsonb_typeof(garments) = 'array'),
  created_at date not null default current_date,
  deadline_date date not null,
  completed_at date,
  status text not null default 'pending' check (status in ('pending', 'completed')),
  paid_amount numeric(12, 2) not null default 0 check (paid_amount >= 0),
  primary key (owner_id, id)
);

create index if not exists orders_owner_deadline_idx
  on public.orders (owner_id, status, deadline_date);

alter table public.customers enable row level security;
alter table public.orders enable row level security;

drop policy if exists "Shop owners manage their customers" on public.customers;
create policy "Shop owners manage their customers"
  on public.customers
  for all
  to authenticated
  using (auth.uid() = owner_id)
  with check (auth.uid() = owner_id);

drop policy if exists "Shop owners manage their orders" on public.orders;
create policy "Shop owners manage their orders"
  on public.orders
  for all
  to authenticated
  using (auth.uid() = owner_id)
  with check (auth.uid() = owner_id);

grant select, insert, update, delete on public.customers to authenticated;
grant select, insert, update, delete on public.orders to authenticated;
