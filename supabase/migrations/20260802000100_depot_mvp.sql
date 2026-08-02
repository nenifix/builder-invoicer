create extension if not exists pgcrypto;
create schema if not exists private;

create table public.profiles(id uuid primary key references auth.users(id) on delete cascade,full_name text not null,role text not null default 'cashier' check(role in('owner','cashier')),created_at timestamptz not null default now());
create table public.settings(key text primary key,value jsonb not null);
create table public.numbering(doc_type text primary key,prefix text not null,current_value bigint not null default 0);
create table public.units(id uuid primary key default gen_random_uuid(),code text unique not null,label text not null,is_fractional boolean not null default false);
create table public.products(id uuid primary key default gen_random_uuid(),name text not null,unit_id uuid references public.units(id),sale_price numeric(12,2) not null default 0 check(sale_price>=0),purchase_price numeric(12,2) not null default 0 check(purchase_price>=0),stock_qty numeric(14,3) not null default 0,low_stock_at numeric(14,3) not null default 0,active boolean not null default true,created_at timestamptz not null default now());
create table public.stock_movements(id uuid primary key default gen_random_uuid(),product_id uuid not null references public.products(id),qty numeric(14,3) not null check(qty<>0),movement_type text not null check(movement_type in('opening','purchase','sale','adjustment','cancellation')),note text,order_id uuid,created_by uuid not null references public.profiles(id),created_at timestamptz not null default now());
create table public.customers(id uuid primary key default gen_random_uuid(),name text not null,phone text,credit_limit numeric(12,2) not null default 0 check(credit_limit>=0),notes text,created_at timestamptz not null default now());
create unique index customers_phone_idx on public.customers(phone) where phone is not null;
create table public.orders(id uuid primary key default gen_random_uuid(),order_number text unique not null,customer_id uuid references public.customers(id),subtotal numeric(12,2) not null check(subtotal>=0),discount numeric(12,2) not null default 0 check(discount>=0),total numeric(12,2) not null check(total>=0),amount_paid numeric(12,2) not null default 0 check(amount_paid>=0),balance numeric(12,2) generated always as(total-amount_paid) stored,status text not null default 'open' check(status in('open','fully_paid','cancelled')),notes text,client_uuid uuid not null unique,created_by uuid not null references public.profiles(id),created_at timestamptz not null default now(),check(discount<=subtotal),check(amount_paid<=total));
alter table public.stock_movements add constraint stock_movements_order_id_fkey foreign key(order_id) references public.orders(id);
create table public.order_items(id uuid primary key default gen_random_uuid(),order_id uuid not null references public.orders(id) on delete cascade,product_id uuid not null references public.products(id),qty numeric(14,3) not null check(qty>0),unit_price numeric(12,2) not null check(unit_price>=0),line_total numeric(12,2) not null check(line_total>=0));
create table public.payment_methods(id uuid primary key default gen_random_uuid(),code text unique not null,label text not null,is_cash boolean not null default false);
create table public.payments(id uuid primary key default gen_random_uuid(),receipt_number text unique not null,order_id uuid references public.orders(id),customer_id uuid references public.customers(id),method_id uuid not null references public.payment_methods(id),amount numeric(12,2) not null check(amount>0),reference text,received_by uuid not null references public.profiles(id),client_uuid uuid unique,created_at timestamptz not null default now(),check(order_id is not null or customer_id is not null));

create or replace function private.user_role() returns text language sql stable security definer set search_path='' as $$select coalesce((select role from public.profiles where id=(select auth.uid())),'anon')$$;
revoke all on function private.user_role() from public; grant usage on schema private to authenticated; grant execute on function private.user_role() to authenticated;

create or replace function private.next_number(p_type text) returns text language plpgsql security definer set search_path='' as $$declare v_prefix text;v_value bigint;begin update public.numbering set current_value=current_value+1 where doc_type=p_type returning prefix,current_value into v_prefix,v_value;if not found then raise exception 'Unknown document type';end if;return v_prefix||'-'||to_char(now(),'YYYY')||'-'||lpad(v_value::text,5,'0');end$$;
revoke all on function private.next_number(text) from public;

create or replace function private.handle_new_user() returns trigger language plpgsql security definer set search_path='' as $$declare v_role text;begin perform pg_advisory_xact_lock(731992);select case when exists(select 1 from public.profiles) then 'cashier' else 'owner' end into v_role;insert into public.profiles(id,full_name,role) values(new.id,coalesce(nullif(new.raw_user_meta_data->>'full_name',''),'Team Member'),v_role);return new;end$$;
revoke all on function private.handle_new_user() from public;
create trigger on_auth_user after insert on auth.users for each row execute function private.handle_new_user();

create or replace function private.apply_stock() returns trigger language plpgsql security definer set search_path='' as $$begin update public.products set stock_qty=stock_qty+new.qty where id=new.product_id;return new;end$$;
revoke all on function private.apply_stock() from public;
create trigger apply_stock_after_insert after insert on public.stock_movements for each row execute function private.apply_stock();

create or replace function public.create_sale(p_client_uuid uuid,p_customer_id uuid,p_discount numeric,p_items jsonb,p_payments jsonb default '[]'::jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare v_user uuid:=(select auth.uid());v_order uuid;v_number text;v_subtotal numeric(12,2);v_total numeric(12,2);v_paid numeric(12,2);v_balance numeric(12,2);v_limit numeric(12,2);v_existing numeric(12,2);v_item jsonb;v_payment jsonb;v_product public.products%rowtype;v_method uuid;
begin
 if v_user is null or not exists(select 1 from public.profiles where id=v_user) then raise exception 'Authentication required';end if;
 if jsonb_array_length(p_items)=0 then raise exception 'Cart is empty';end if;
 select coalesce(sum((x->>'qty')::numeric*(x->>'unit_price')::numeric),0) into v_subtotal from jsonb_array_elements(p_items)x;
 if p_discount<0 or p_discount>v_subtotal then raise exception 'Invalid discount';end if;v_total:=v_subtotal-p_discount;
 select coalesce(sum((x->>'amount')::numeric),0) into v_paid from jsonb_array_elements(p_payments)x;if v_paid>v_total then raise exception 'Payment exceeds total';end if;v_balance:=v_total-v_paid;
 if v_balance>0 then if p_customer_id is null then raise exception 'Credit sales require a customer';end if;select credit_limit into v_limit from public.customers where id=p_customer_id for update;if not found then raise exception 'Customer not found';end if;select coalesce(sum(balance),0) into v_existing from public.orders where customer_id=p_customer_id and status='open';if v_existing+v_balance>v_limit then raise exception 'Credit limit exceeded';end if;end if;
 v_number:=private.next_number('order');insert into public.orders(order_number,customer_id,subtotal,discount,total,amount_paid,status,client_uuid,created_by)values(v_number,p_customer_id,v_subtotal,p_discount,v_total,v_paid,case when v_paid=v_total then 'fully_paid' else 'open' end,p_client_uuid,v_user)returning id into v_order;
 for v_item in select * from jsonb_array_elements(p_items) loop select * into v_product from public.products where id=(v_item->>'product_id')::uuid and active for update;if not found then raise exception 'Product unavailable';end if;if (v_item->>'qty')::numeric<=0 then raise exception 'Invalid quantity';end if;if private.user_role()<>'owner' and (v_item->>'unit_price')::numeric<>v_product.sale_price then raise exception 'Only owners can override prices';end if;insert into public.order_items(order_id,product_id,qty,unit_price,line_total)values(v_order,v_product.id,(v_item->>'qty')::numeric,(v_item->>'unit_price')::numeric,(v_item->>'qty')::numeric*(v_item->>'unit_price')::numeric);insert into public.stock_movements(product_id,qty,movement_type,note,order_id,created_by)values(v_product.id,-(v_item->>'qty')::numeric,'sale','Sale '||v_number,v_order,v_user);end loop;
 for v_payment in select * from jsonb_array_elements(p_payments) loop select id into v_method from public.payment_methods where code=v_payment->>'method_code';if not found then raise exception 'Unknown payment method';end if;insert into public.payments(receipt_number,order_id,customer_id,method_id,amount,reference,received_by,client_uuid)values(private.next_number('payment'),v_order,p_customer_id,v_method,(v_payment->>'amount')::numeric,nullif(v_payment->>'reference',''),v_user,gen_random_uuid());end loop;
 return jsonb_build_object('order_id',v_order,'order_number',v_number,'total',v_total,'balance',v_balance);
exception when unique_violation then select id,order_number,total,balance into v_order,v_number,v_total,v_balance from public.orders where client_uuid=p_client_uuid;if found then return jsonb_build_object('order_id',v_order,'order_number',v_number,'total',v_total,'balance',v_balance);end if;raise;end$$;
revoke all on function public.create_sale(uuid,uuid,numeric,jsonb,jsonb) from public;grant execute on function public.create_sale(uuid,uuid,numeric,jsonb,jsonb) to authenticated;

create view public.customer_balances with(security_invoker=true) as select c.id,c.name,c.phone,c.credit_limit,c.notes,c.created_at,coalesce(sum(o.balance)filter(where o.status='open'),0)::numeric(12,2) balance from public.customers c left join public.orders o on o.customer_id=c.id group by c.id;
create view public.v_receivables with(security_invoker=true) as select * from public.customer_balances where balance>0;
create view public.v_daily_sales with(security_invoker=true) as select (o.created_at at time zone 'utc')::date day,count(*)filter(where status<>'cancelled') orders,coalesce(sum(total)filter(where status<>'cancelled'),0) revenue,coalesce(sum(amount_paid)filter(where status<>'cancelled'),0) collected,coalesce(sum(balance)filter(where status<>'cancelled'),0) credit_issued from public.orders o group by 1;

do $$declare t text;begin foreach t in array array['profiles','settings','numbering','units','products','stock_movements','customers','orders','order_items','payment_methods','payments'] loop execute format('alter table public.%I enable row level security',t);execute format('create policy owner_all on public.%I for all to authenticated using ((select private.user_role())=''owner'') with check ((select private.user_role())=''owner'')',t);end loop;end$$;
create policy team_read_profiles on public.profiles for select to authenticated using(true);
create policy team_read_settings on public.settings for select to authenticated using(true);
create policy team_read_units on public.units for select to authenticated using(true);
create policy team_read_products on public.products for select to authenticated using(true);
create policy team_read_customers on public.customers for select to authenticated using(true);
create policy cashier_add_customers on public.customers for insert to authenticated with check((select private.user_role())='cashier');
create policy team_read_orders on public.orders for select to authenticated using(true);
create policy team_read_items on public.order_items for select to authenticated using(true);
create policy team_read_methods on public.payment_methods for select to authenticated using(true);
create policy team_read_payments on public.payments for select to authenticated using(true);
create policy team_read_movements on public.stock_movements for select to authenticated using(true);
create policy cashier_add_movements on public.stock_movements for insert to authenticated with check((select private.user_role())='cashier' and created_by=(select auth.uid()) and movement_type in('purchase','adjustment'));

grant usage on schema public to authenticated;grant select on public.profiles,public.settings,public.units,public.products,public.customers,public.orders,public.order_items,public.payment_methods,public.payments,public.stock_movements,public.customer_balances,public.v_receivables,public.v_daily_sales to authenticated;grant insert on public.customers,public.stock_movements to authenticated;grant insert,update,delete on public.products,public.settings to authenticated;
insert into public.units(code,label,is_fractional)values('BAG25','25 kg Bag',false),('BAG50','50 kg Bag',false),('TON','Ton',true),('M3','Cubic Metre',true),('TRUCK','Truck Load (10t)',false),('PCS','Piece',false);
insert into public.payment_methods(code,label,is_cash)values('CASH','Cash',true),('MOMO','Mobile Money',false),('BANK','Bank Transfer',false),('ACCOUNT','Customer Account',false);
insert into public.numbering(doc_type,prefix,current_value)values('order','SO',0),('payment','PAY',0);
insert into public.settings(key,value)values('brand','{"name":"DEPOT"}'::jsonb),('currency','"GHS"'::jsonb),('receipt_footer','"Thank you for your business!"'::jsonb);
