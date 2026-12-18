-- FarmaGestão / Farmelhor — schema inicial para Supabase (PostgreSQL)
-- Execute somente em um projeto Supabase novo, criado para esta aplicação.
-- Não habilita emissão fiscal nem substitui validação sanitária/contábil.

create extension if not exists pgcrypto;

create schema if not exists private;
revoke all on schema private from public, anon;
grant usage on schema private to authenticated;

create table if not exists public.pharmacies (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  created_at timestamptz not null default now()
);

create table if not exists public.pharmacy_members (
  pharmacy_id uuid not null references public.pharmacies(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role text not null check (role in ('owner','manager','pharmacist','cashier','stock')),
  active boolean not null default true,
  created_at timestamptz not null default now(),
  primary key (pharmacy_id,user_id)
);

create table if not exists public.products (
  id uuid primary key default gen_random_uuid(),
  pharmacy_id uuid not null references public.pharmacies(id) on delete cascade,
  sku text,
  barcode text,
  name text not null,
  category text not null default 'Outros',
  sale_price numeric(12,2) not null check (sale_price >= 0),
  purchase_price numeric(12,2) not null default 0 check (purchase_price >= 0),
  minimum_stock integer not null default 0 check (minimum_stock >= 0),
  active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (pharmacy_id,sku),
  unique (pharmacy_id,barcode)
);

create table if not exists public.product_lots (
  id uuid primary key default gen_random_uuid(),
  pharmacy_id uuid not null references public.pharmacies(id) on delete cascade,
  product_id uuid not null references public.products(id) on delete cascade,
  lot_number text,
  expires_on date,
  quantity integer not null default 0 check (quantity >= 0),
  created_at timestamptz not null default now(),
  check (expires_on is null or expires_on >= date '2000-01-01')
);

create table if not exists public.customers (
  id uuid primary key default gen_random_uuid(),
  pharmacy_id uuid not null references public.pharmacies(id) on delete cascade,
  name text not null,
  phone text,
  email text,
  created_at timestamptz not null default now()
);

create table if not exists public.sales (
  id uuid primary key default gen_random_uuid(),
  pharmacy_id uuid not null references public.pharmacies(id) on delete cascade,
  sold_by uuid not null references auth.users(id),
  customer_id uuid references public.customers(id) on delete set null,
  payment_method text not null check (payment_method in ('pix','cash','debit','credit','other')),
  total numeric(12,2) not null check (total >= 0),
  status text not null default 'completed' check (status in ('completed','cancelled')),
  created_at timestamptz not null default now()
);

create table if not exists public.sale_items (
  id uuid primary key default gen_random_uuid(),
  sale_id uuid not null references public.sales(id) on delete cascade,
  product_id uuid not null references public.products(id),
  product_name text not null,
  quantity integer not null check (quantity > 0),
  unit_price numeric(12,2) not null check (unit_price >= 0),
  line_total numeric(12,2) not null check (line_total >= 0)
);

create table if not exists public.stock_movements (
  id uuid primary key default gen_random_uuid(),
  pharmacy_id uuid not null references public.pharmacies(id) on delete cascade,
  product_id uuid not null references public.products(id),
  lot_id uuid references public.product_lots(id),
  user_id uuid references auth.users(id),
  movement_type text not null check (movement_type in ('entry','sale','adjustment','return','loss')),
  quantity_delta integer not null check (quantity_delta <> 0),
  reason text,
  created_at timestamptz not null default now()
);

create table if not exists public.audit_logs (
  id bigint generated always as identity primary key,
  pharmacy_id uuid not null references public.pharmacies(id) on delete cascade,
  user_id uuid references auth.users(id),
  action text not null,
  entity text not null,
  entity_id text,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create index if not exists products_pharmacy_name_idx on public.products(pharmacy_id,name);
create index if not exists lots_pharmacy_expiry_idx on public.product_lots(pharmacy_id,expires_on);
create index if not exists sales_pharmacy_date_idx on public.sales(pharmacy_id,created_at desc);
create index if not exists movements_pharmacy_date_idx on public.stock_movements(pharmacy_id,created_at desc);

create or replace function private.is_pharmacy_member(p_pharmacy_id uuid)
returns boolean language sql stable security definer
set search_path = ''
as $
  select exists (
    select 1 from public.pharmacy_members m
    where m.pharmacy_id = p_pharmacy_id and m.user_id = auth.uid() and m.active
  );
$$;

create or replace function private.has_pharmacy_role(p_pharmacy_id uuid, p_roles text[])
returns boolean language sql stable security definer
set search_path = public
as $$
  select exists (
    select 1 from public.pharmacy_members m
    where m.pharmacy_id = p_pharmacy_id and m.user_id = auth.uid()
      and m.active and m.role = any(p_roles)
  );
$$;

alter table public.pharmacies enable row level security;
alter table public.pharmacy_members enable row level security;
alter table public.products enable row level security;
alter table public.product_lots enable row level security;
alter table public.customers enable row level security;
alter table public.sales enable row level security;
alter table public.sale_items enable row level security;
alter table public.stock_movements enable row level security;
alter table public.audit_logs enable row level security;

drop policy if exists "members read pharmacy" on public.pharmacies;
create policy "members read pharmacy" on public.pharmacies for select using (private.is_pharmacy_member(id));
drop policy if exists "members read own membership" on public.pharmacy_members;
create policy "members read own membership" on public.pharmacy_members for select using (user_id = auth.uid() or private.has_pharmacy_role(pharmacy_id,array['owner','manager']));
drop policy if exists "members read products" on public.products;
create policy "members read products" on public.products for select using (private.is_pharmacy_member(pharmacy_id));
drop policy if exists "managers edit products" on public.products;
create policy "managers edit products" on public.products for all using (private.has_pharmacy_role(pharmacy_id,array['owner','manager','pharmacist','stock'])) with check (private.has_pharmacy_role(pharmacy_id,array['owner','manager','pharmacist','stock']));
drop policy if exists "members read lots" on public.product_lots;
create policy "members read lots" on public.product_lots for select using (private.is_pharmacy_member(pharmacy_id));
drop policy if exists "stock roles manage lots" on public.product_lots;
create policy "stock roles manage lots" on public.product_lots for all using (private.has_pharmacy_role(pharmacy_id,array['owner','manager','pharmacist','stock'])) with check (private.has_pharmacy_role(pharmacy_id,array['owner','manager','pharmacist','stock']));
drop policy if exists "members read customers" on public.customers;
create policy "members read customers" on public.customers for select using (private.is_pharmacy_member(pharmacy_id));
drop policy if exists "staff manage customers" on public.customers;
create policy "staff manage customers" on public.customers for all using (private.has_pharmacy_role(pharmacy_id,array['owner','manager','pharmacist','cashier'])) with check (private.has_pharmacy_role(pharmacy_id,array['owner','manager','pharmacist','cashier']));
drop policy if exists "members read sales" on public.sales;
create policy "members read sales" on public.sales for select using (private.is_pharmacy_member(pharmacy_id));
drop policy if exists "members read sale items" on public.sale_items;
create policy "members read sale items" on public.sale_items for select using (exists(select 1 from public.sales s where s.id = sale_id and private.is_pharmacy_member(s.pharmacy_id)));
drop policy if exists "members read movements" on public.stock_movements;
create policy "members read movements" on public.stock_movements for select using (private.is_pharmacy_member(pharmacy_id));
drop policy if exists "members read audit" on public.audit_logs;
create policy "members read audit" on public.audit_logs for select using (private.has_pharmacy_role(pharmacy_id,array['owner','manager']));


drop policy if exists "cashiers create sales" on public.sales;
create policy "cashiers create sales" on public.sales for insert
with check (sold_by = auth.uid() and private.has_pharmacy_role(pharmacy_id,array['owner','manager','pharmacist','cashier']));
drop policy if exists "cashiers create sale items" on public.sale_items;
create policy "cashiers create sale items" on public.sale_items for insert
with check (exists(select 1 from public.sales s where s.id = sale_id and s.sold_by = auth.uid() and private.has_pharmacy_role(s.pharmacy_id,array['owner','manager','pharmacist','cashier'])));
drop policy if exists "staff create stock movements" on public.stock_movements;
create policy "staff create stock movements" on public.stock_movements for insert
with check (user_id = auth.uid() and private.has_pharmacy_role(pharmacy_id,array['owner','manager','pharmacist','cashier','stock']));

-- Venda atômica: valida usuário, estoque e preço no servidor, reduz estoque e grava histórico.
create or replace function public.register_sale(
  p_pharmacy_id uuid,
  p_payment_method text,
  p_items jsonb,
  p_customer_id uuid default null
) returns uuid
language plpgsql security invoker
set search_path = public
as $$
declare
  v_sale_id uuid := gen_random_uuid();
  v_total numeric(12,2) := 0;
  v_item jsonb;
  v_product public.products%rowtype;
  v_qty integer;
begin
  if not private.has_pharmacy_role(p_pharmacy_id,array['owner','manager','pharmacist','cashier']) then
    raise exception 'Usuário sem permissão para registrar vendas.';
  end if;
  if p_payment_method not in ('pix','cash','debit','credit','other') then
    raise exception 'Forma de pagamento inválida.';
  end if;
  if jsonb_typeof(p_items) <> 'array' or jsonb_array_length(p_items) = 0 then
    raise exception 'Adicione pelo menos um produto.';
  end if;

  for v_item in select value from jsonb_array_elements(p_items)
  loop
    v_qty := (v_item->>'quantity')::integer;
    if v_qty <= 0 then raise exception 'Quantidade inválida.'; end if;
    select * into v_product from public.products
      where id = (v_item->>'product_id')::uuid and pharmacy_id = p_pharmacy_id and active
      for update;
    if not found then raise exception 'Produto não encontrado.'; end if;
    if v_qty > coalesce((select sum(quantity) from public.product_lots where product_id = v_product.id),0) then
      raise exception 'Estoque insuficiente para %.', v_product.name;
    end if;
    v_total := v_total + (v_product.sale_price * v_qty);
  end loop;

  insert into public.sales(id,pharmacy_id,sold_by,customer_id,payment_method,total)
  values(v_sale_id,p_pharmacy_id,auth.uid(),p_customer_id,p_payment_method,v_total);

  for v_item in select value from jsonb_array_elements(p_items)
  loop
    v_qty := (v_item->>'quantity')::integer;
    select * into v_product from public.products
      where id = (v_item->>'product_id')::uuid and pharmacy_id = p_pharmacy_id
      for update;
    insert into public.sale_items(sale_id,product_id,product_name,quantity,unit_price,line_total)
    values(v_sale_id,v_product.id,v_product.name,v_qty,v_product.sale_price,v_product.sale_price*v_qty);

    -- Baixa por ordem de vencimento (FEFO), usando lotes.
    while v_qty > 0 loop
      declare v_lot public.product_lots%rowtype;
      begin
        select * into v_lot from public.product_lots
          where product_id = v_product.id and pharmacy_id = p_pharmacy_id and quantity > 0
          order by expires_on nulls last, created_at
          limit 1 for update;
        if not found then raise exception 'Estoque insuficiente para %.', v_product.name; end if;
        if v_lot.expires_on is not null and v_lot.expires_on < current_date then
          raise exception 'Lote vencido não pode ser vendido: %.', v_product.name;
        end if;
        update public.product_lots set quantity = quantity - least(v_qty,v_lot.quantity) where id = v_lot.id;
        insert into public.stock_movements(pharmacy_id,product_id,lot_id,user_id,movement_type,quantity_delta,reason)
        values(p_pharmacy_id,v_product.id,v_lot.id,auth.uid(),'sale',-least(v_qty,v_lot.quantity),'Venda '||v_sale_id::text);
        v_qty := v_qty - least(v_qty,v_lot.quantity);
      end;
    end loop;
  end loop;

  insert into public.audit_logs(pharmacy_id,user_id,action,entity,entity_id)
  values(p_pharmacy_id,auth.uid(),'sale.created','sale',v_sale_id::text);
  return v_sale_id;
end;
$$;

revoke all on function private.is_pharmacy_member(uuid) from public, anon;
revoke all on function private.has_pharmacy_role(uuid,text[]) from public, anon;
grant execute on function private.is_pharmacy_member(uuid) to authenticated;
grant execute on function private.has_pharmacy_role(uuid,text[]) to authenticated;
grant execute on function public.register_sale(uuid,text,jsonb,uuid) to authenticated;

drop policy if exists "staff create audit logs" on public.audit_logs;
create policy "staff create audit logs" on public.audit_logs for insert to authenticated
with check (user_id = (select auth.uid()) and private.has_pharmacy_role(pharmacy_id,array['owner','manager','pharmacist','cashier','stock']));

insert into public.pharmacies(name)
select 'Farmelhor'
where not exists (select 1 from public.pharmacies where name='Farmelhor');

-- Setup inicial:
-- 1) Crie o usuário responsável em Authentication > Users.
-- 2) Insira uma farmácia e associe o UUID do usuário como owner:
-- insert into public.pharmacies(name) values ('Farmelhor') returning id;
-- insert into public.pharmacy_members(pharmacy_id,user_id,role)
-- values ('UUID_DA_FARMACIA','UUID_DO_USUARIO','owner');
