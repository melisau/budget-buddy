-- Optional price (in the owner's currency when it was entered) and a
-- "really want this" mark for wishes. Existing wishes keep working unchanged.
alter table public.wishlist_items add column if not exists price numeric(14, 2);
alter table public.wishlist_items add column if not exists price_currency text;
alter table public.wishlist_items add column if not exists is_priority boolean not null default false;
alter table public.wishlist_items drop constraint if exists wishlist_items_price_check;
alter table public.wishlist_items add constraint wishlist_items_price_check
  check (
    (price is null and price_currency is null)
    or (price > 0 and price <= 1000000000 and price_currency in ('TRY', 'EUR', 'USD', 'GBP'))
  );
