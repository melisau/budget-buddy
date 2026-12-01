-- "Every N weeks, months or years" for recurring items, such as a six-month
-- subscription (monthly, 6). Additive: 1 keeps the behavior of existing rows.
alter table public.recurring_items
  add column if not exists interval_count smallint not null default 1
  check (interval_count between 1 and 60);
