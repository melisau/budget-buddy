-- The default account follows the user's main currency; it was always TRY.
-- Scanned receipts are in TRY and keep using a TRY account. Same signatures, no
-- data changes. No authorization here: only the server role may call these.

create or replace function public.ensure_account_in_currency(p_user_id uuid, p_currency text)
returns uuid
language plpgsql
set search_path = public
as $$
declare
  v_account_id uuid;
begin
  -- Concurrent first transactions must not create two default accounts.
  perform pg_advisory_xact_lock(hashtextextended('default-account:' || p_user_id::text, 0));

  select id into v_account_id
  from public.accounts
  where user_id = p_user_id
    and family_group_id is null
    and archived_at is null
    and currency = p_currency
  order by created_at, id
  limit 1;

  if v_account_id is null then
    insert into public.accounts (user_id, name, type, currency)
    values (p_user_id, case when p_currency = 'TRY' then 'Nakit' else 'Nakit ' || p_currency end, 'cash', p_currency)
    returning id into v_account_id;
  end if;

  return v_account_id;
end;
$$;

create or replace function public.ensure_default_account(p_user_id uuid)
returns uuid
language sql
set search_path = public
as $$
  select public.ensure_account_in_currency(p_user_id, coalesce((select currency from public.users where id = p_user_id), 'TRY'));
$$;

create or replace function public.save_scanned_receipt(
  p_user_id uuid,
  p_account_id uuid,
  p_category_id uuid,
  p_title text,
  p_receipt jsonb
)
returns uuid
language plpgsql
set search_path = public
as $$
declare
  v_scan_id uuid := (p_receipt ->> 'scanId')::uuid;
  v_total numeric(14, 2) := (p_receipt ->> 'total')::numeric;
  v_date date := (p_receipt ->> 'date')::date;
  v_account_id uuid := p_account_id;
  v_transaction_id uuid;
  v_receipt_id uuid;
begin
  -- A retry after a lost response returns the first result instead of a duplicate.
  perform pg_advisory_xact_lock(hashtextextended('receipt-scan:' || p_user_id::text || ':' || v_scan_id::text, 0));
  select transaction_id into v_transaction_id
  from public.receipts where user_id = p_user_id and client_scan_id = v_scan_id;
  if v_transaction_id is not null then
    return v_transaction_id;
  end if;

  if not exists (
    select 1 from public.categories
    where id = p_category_id and user_id = p_user_id and type = 'expense'
  ) then
    raise exception 'receipt_reference_invalid';
  end if;
  if v_account_id is null then
    -- Receipts are in TRY.
    v_account_id := public.ensure_account_in_currency(p_user_id, 'TRY');
  elsif not exists (select 1 from public.accounts where id = v_account_id and user_id = p_user_id) then
    raise exception 'receipt_reference_invalid';
  end if;

  insert into public.transactions (
    user_id, owner_user_id, created_by_user_id, account_id, category_id,
    type, amount, title, transaction_date
  ) values (
    p_user_id, p_user_id, p_user_id, v_account_id, p_category_id,
    'expense', v_total, p_title, v_date
  ) returning id into v_transaction_id;

  insert into public.receipts (
    user_id, transaction_id, client_scan_id, merchant, receipt_date, total, tax,
    parser_version, merchant_edited, date_edited, total_edited, tax_edited
  ) values (
    p_user_id, v_transaction_id, v_scan_id, nullif(p_receipt ->> 'merchant', ''), v_date, v_total,
    (p_receipt ->> 'tax')::numeric, (p_receipt ->> 'parserVersion')::integer,
    coalesce((p_receipt #>> '{edited,merchant}')::boolean, false),
    coalesce((p_receipt #>> '{edited,date}')::boolean, false),
    coalesce((p_receipt #>> '{edited,total}')::boolean, false),
    coalesce((p_receipt #>> '{edited,tax}')::boolean, false)
  ) returning id into v_receipt_id;

  insert into public.receipt_items (receipt_id, position, name, quantity, unit_price, line_total)
  select v_receipt_id, (item.ordinality - 1)::integer, item.value ->> 'name',
    (item.value ->> 'quantity')::numeric, (item.value ->> 'unitPrice')::numeric,
    (item.value ->> 'lineTotal')::numeric
  from jsonb_array_elements(coalesce(p_receipt -> 'items', '[]'::jsonb)) with ordinality as item(value, ordinality);

  return v_transaction_id;
end;
$$;

revoke all on function public.ensure_account_in_currency(uuid, text) from public, anon, authenticated;
grant execute on function public.ensure_account_in_currency(uuid, text) to service_role;
revoke all on function public.ensure_default_account(uuid) from public, anon, authenticated;
grant execute on function public.ensure_default_account(uuid) to service_role;
revoke all on function public.save_scanned_receipt(uuid, uuid, uuid, text, jsonb) from public, anon, authenticated;
grant execute on function public.save_scanned_receipt(uuid, uuid, uuid, text, jsonb) to service_role;

notify pgrst, 'reload schema';
