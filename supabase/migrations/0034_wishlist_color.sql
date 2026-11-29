-- Optional background color for a wishlist card. Null keeps the default look.
alter table public.wishlists add column if not exists color text;
alter table public.wishlists drop constraint if exists wishlists_color_check;
alter table public.wishlists add constraint wishlists_color_check
  check (color is null or color in ('blue', 'green', 'yellow', 'orange', 'pink', 'purple'));
