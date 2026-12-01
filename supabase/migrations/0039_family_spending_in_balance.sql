-- The personal balance now includes the user's own family transactions, like the
-- accounts page. Same signature, no data changes.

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
      -- Own family transactions change the account, so they change the balance,
      -- but income and spending stay personal.
      (p_family_group_id is null and t.family_group_id is not null) as is_shared,
      -- Opening balances of archived accounts are left out, so their
      -- transactions must be left out of the overall balance too.
      (p_family_group_id is null and p_account_id is null and a.archived_at is not null) as is_archived
    from public.transactions t
    join public.accounts a on a.id = t.account_id
    where a.currency = p_currency
      and t.transaction_date <= p_month_end
      and (p_account_id is null or t.account_id = p_account_id)
      and (
        (p_family_group_id is null and t.user_id = p_user_id)
        or (p_family_group_id is not null and t.family_group_id = p_family_group_id)
      )
  ),
  category_totals as (
    select coalesce(c.name, 'Uncategorized') as name, sum(s.amount) as value
    from scoped s
    left join public.categories c on c.id = s.category_id
    where s.type = 'expense' and s.transaction_date >= p_month_start and not s.is_transfer and not s.is_shared
    group by 1
  ),
  flow as (
    select
      to_char(transaction_date, 'YYYY-MM') as month,
      coalesce(sum(amount) filter (where type = 'income'), 0) as income,
      coalesce(sum(amount) filter (where type = 'expense'), 0) as expense
    from scoped
    where transaction_date >= p_flow_start and not is_transfer and not is_shared
    group by 1
  )
  select jsonb_build_object(
    'balance', (select coalesce(sum(case when type = 'income' then amount else -amount end), 0) from scoped where not is_archived),
    'income', (select coalesce(sum(amount), 0) from scoped where type = 'income' and transaction_date >= p_month_start and not is_transfer and not is_shared),
    'expenses', (select coalesce(sum(amount), 0) from scoped where type = 'expense' and transaction_date >= p_month_start and not is_transfer and not is_shared),
    'categories', (select coalesce(jsonb_agg(jsonb_build_object('name', name, 'value', value) order by value desc, name), '[]'::jsonb) from category_totals),
    'cashFlow', (select coalesce(jsonb_agg(jsonb_build_object('month', month, 'income', income, 'expense', expense) order by month), '[]'::jsonb) from flow)
  );
$$;

revoke all on function public.dashboard_totals(uuid, uuid, uuid, text, date, date, date) from public, anon, authenticated;
grant execute on function public.dashboard_totals(uuid, uuid, uuid, text, date, date, date) to service_role;

notify pgrst, 'reload schema';
