-- More profile icons. The old choices stay valid, so this is safe to apply before
-- or after the web deploy: the site offers the new icons once
-- avatar_icon_choices() exists, and only the first six until then.
alter table public.users drop constraint if exists users_avatar_icon_check;
alter table public.users add constraint users_avatar_icon_check
  check (avatar_icon in (
    'initials', 'cat', 'dog', 'rabbit', 'panda', 'bird',
    'flower', 'leaf', 'sun', 'moon', 'mountain', 'star',
    'heart', 'coffee', 'book', 'music', 'camera', 'palette',
    'game', 'ball', 'bike', 'plane', 'rocket', 'sailboat'
  ));

create or replace function public.avatar_icon_choices()
returns text[]
language sql
immutable
set search_path = ''
as $$
  select array[
    'initials', 'cat', 'dog', 'rabbit', 'panda', 'bird',
    'flower', 'leaf', 'sun', 'moon', 'mountain', 'star',
    'heart', 'coffee', 'book', 'music', 'camera', 'palette',
    'game', 'ball', 'bike', 'plane', 'rocket', 'sailboat'
  ];
$$;
revoke all on function public.avatar_icon_choices() from public, anon, authenticated;
grant execute on function public.avatar_icon_choices() to service_role;

notify pgrst, 'reload schema';
