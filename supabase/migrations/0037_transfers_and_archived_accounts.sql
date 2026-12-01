-- Corrects money totals; same signatures, so older code keeps working.
-- * Transfers between own accounts are neither income nor expense.
-- * Archived accounts no longer distort the overall balance.
-- * Transaction pages also return the account currency and the transfer group.

create or replace function public.dashboard_totals(
  p_user_id uuid,
  p_family_group_id uuid,
  p_account_id uuid,
  p_currency text,
  p_month_start date,
  p_month_end date,
  p_flow_start date
)
returns jsonb
language sql
stable
set search_path = public
as $$
  with scoped as (
    select t.type, t.amount, t.transaction_date, t.category_id,
      t.transfer_group_id is not null as is_transfer,
      -- Opening balances of archived accounts are left out, so their
      -- transactions must be left out of the overall balance too.
      (p_family_group_id is null and p_account_id is null and a.archived_at is not null) as is_archived
    from public.transactions t
    join public.accounts a on a.id = t.account_id
    where a.currency = p_currency
      and t.transaction_date <= p_month_end
      and (p_account_id is null or t.account_id = p_account_id)
      and (
        (p_family_group_id is null and t.user_id = p_user_id and t.family_group_id is null)
        or (p_family_group_id is not null and t.family_group_id = p_family_group_id)
      )
  ),
  category_totals as (
    select coalesce(c.name, 'Uncategorized') as name, sum(s.amount) as value
    from scoped s
    left join public.categories c on c.id = s.category_id
    where s.type = 'expense' and s.transaction_date >= p_month_start and not s.is_transfer
    group by 1
  ),
  flow as (
    select
      to_char(transaction_date, 'YYYY-MM') as month,
      coalesce(sum(amount) filter (where type = 'income'), 0) as income,
      coalesce(sum(amount) filter (where type = 'expense'), 0) as expense
    from scoped
    where transaction_date >= p_flow_start and not is_transfer
    group by 1
  )
  select jsonb_build_object(
    'balance', (select coalesce(sum(case when type = 'income' then amount else -amount end), 0) from scoped where not is_archived),
    'income', (select coalesce(sum(amount), 0) from scoped where type = 'income' and transaction_date >= p_month_start and not is_transfer),
    'expenses', (select coalesce(sum(amount), 0) from scoped where type = 'expense' and transaction_date >= p_month_start and not is_transfer),
    'categories', (select coalesce(jsonb_agg(jsonb_build_object('name', name, 'value', value) order by value desc, name), '[]'::jsonb) from category_totals),
    'cashFlow', (select coalesce(jsonb_agg(jsonb_build_object('month', month, 'income', income, 'expense', expense) order by month), '[]'::jsonb) from flow)
  );
$$;

create or replace function public.list_transactions_page(
  p_user_id uuid,
  p_limit integer,
  p_before_date date default null,
  p_before_created timestamptz default null,
  p_before_id uuid default null,
  p_query text default null
)
returns jsonb
language sql
stable
set search_path = public
as $$
  with families as (
    select family_group_id from public.family_members
    where user_id = p_user_id and invitation_status = 'accepted'
  ),
  page as (
    select t.*
    from public.transactions t
    where (t.user_id = p_user_id or t.family_group_id in (select family_group_id from families))
      and (
        p_before_date is null
        or (t.transaction_date, t.created_at, t.id) < (p_before_date, p_before_created, p_before_id)
      )
      and (
        p_query is null
        or t.title ilike '%' || replace(replace(replace(p_query, '\', '\\'), '%', '\%'), '_', '\_') || '%' escape '\'
      )
    order by t.transaction_date desc, t.created_at desc, t.id desc
    limit least(greatest(p_limit, 1), 101)
  )
  select coalesce(jsonb_agg(jsonb_build_object(
    'id', p.id,
    'type', p.type,
    'amount', p.amount,
    'title', p.title,
    'note', p.note,
    'transaction_date', p.transaction_date,
    'created_at', p.created_at,
    'family_group_id', p.family_group_id,
    'owner_user_id', p.owner_user_id,
    'created_by_user_id', p.created_by_user_id,
    'transfer_group_id', p.transfer_group_id,
    'receipt_path', p.receipt_path,
    'receipt_content_type', p.receipt_content_type,
    'account', case when a.id is null then null else jsonb_build_object('id', a.id, 'name', a.name, 'currency', a.currency) end,
    'category', case when c.id is null then null else jsonb_build_object('id', c.id, 'name', c.name) end
  ) order by p.transaction_date desc, p.created_at desc, p.id desc), '[]'::jsonb)
  from page p
  left join public.accounts a on a.id = p.account_id
  left join public.categories c on c.id = p.category_id;
$$;

revoke all on function public.dashboard_totals(uuid, uuid, uuid, text, date, date, date) from public, anon, authenticated;
grant execute on function public.dashboard_totals(uuid, uuid, uuid, text, date, date, date) to service_role;
revoke all on function public.list_transactions_page(uuid, integer, date, timestamptz, uuid, text) from public, anon, authenticated;
grant execute on function public.list_transactions_page(uuid, integer, date, timestamptz, uuid, text) to service_role;

notify pgrst, 'reload schema';
