-- Lock the data down so the database refuses anything the app wouldn't allow.
-- Anyone signed in can call the API directly with their own login, so every
-- rule the app checks is checked here too. The limits match
-- src/lib/helpers/text-rules.ts; supabase/tests/rules.test.ts fails if they drift.
--
--   1. Clean-text helpers and value limits (check constraints).
--   2. Column permissions: players can only write the columns the app writes.
--   3. Tighter policies where a row-level rule had a gap.
--   4. The anonymous role can't write anything.

-- ---------------------------------------------------------------------------
-- 1. Text rules
-- ---------------------------------------------------------------------------

-- True when text has no control characters and no whitespace at either end.
-- The whitespace list matches JavaScript's String.prototype.trim().
create or replace function public.is_clean_text(t text)
returns boolean language sql immutable parallel safe set search_path = '' as $$
  select t !~ '[\x01-\x1f\x7f]'
     and t !~ '^[\s\u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]'
     and t !~ '[\s\u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]$'
$$;

-- Removes control characters, trims, and cuts to max_len characters. For names
-- that arrive from Apple or Google rather than from the player's keyboard.
create or replace function public.clean_text(t text, max_len int)
returns text language sql immutable parallel safe set search_path = '' as $$
  select regexp_replace(
    left(
      regexp_replace(regexp_replace(coalesce(t, ''), '[\x01-\x1f\x7f]', '', 'g'),
        '^[\s\u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]+|[\s\u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]+$', '', 'g'),
      max_len),
    '[\s\u00a0\u1680\u2000-\u200a\u2028\u2029\u202f\u205f\u3000\ufeff]+$', '')
$$;

revoke execute on function public.is_clean_text(text) from public, anon;
revoke execute on function public.clean_text(text, int) from public, anon;
grant execute on function public.is_clean_text(text) to authenticated;
grant execute on function public.clean_text(text, int) to authenticated;

-- Bring any existing rows inside the rules before the rules go on.
update public.profiles set
  real_name = public.clean_text(real_name, 60),
  nickname = case
    when char_length(public.clean_text(nickname, 30)) >= 2 then public.clean_text(nickname, 30)
    else '' end
where not public.is_clean_text(real_name) or char_length(real_name) > 60
   or not public.is_clean_text(nickname) or char_length(nickname) not between 2 and 30 and nickname <> '';
update public.players set name = coalesce(nullif(public.clean_text(name, 60), ''), 'Player')
where not public.is_clean_text(name) or char_length(name) not between 1 and 60;
update public.groups set name = coalesce(nullif(public.clean_text(name, 60), ''), 'Group')
where not public.is_clean_text(name);
update public.groups set description = nullif(public.clean_text(description, 280), '')
where description is not null and (not public.is_clean_text(description) or char_length(description) > 280);
update public.profiles set name_display = 'nickname' where name_display = 'real' and real_name = '';
update public.profiles set avatar_url = null where char_length(avatar_url) > 2048;
update public.groups set avatar_url = null where char_length(avatar_url) > 2048;
update public.events set name = coalesce(nullif(public.clean_text(name, 60), ''), 'Event')
where not public.is_clean_text(name) or char_length(name) not between 1 and 60;
update public.events set ends_on = null where ends_on < starts_on;
update public.events set settings = '{}' where pg_column_size(settings) > 8192;
update public.events set format = 'stroke'
where format not in ('stroke', 'stableford', 'match', 'scramble', 'best_ball', 'skins');
update public.duels set format = 'stroke'
where format not in ('stroke', 'stableford', 'match', 'scramble', 'best_ball', 'skins');
update public.event_members set team = nullif(public.clean_text(team, 30), '')
where team is not null and (not public.is_clean_text(team) or char_length(team) not between 1 and 30);
update public.round_players set team = nullif(public.clean_text(team, 30), '')
where team is not null and (not public.is_clean_text(team) or char_length(team) not between 1 and 30);
update public.round_games set settings = '{}' where pg_column_size(settings) > 8192;
update public.renditions set style = left(coalesce(nullif(style, ''), 'watercolor'), 30)
where char_length(style) not between 1 and 30;
update public.renditions set image_path = null where char_length(image_path) > 300;

-- People. An empty nickname means "not set up yet" (the app sends them to setup).
alter table public.profiles
  add constraint profiles_nickname_rule check (
    nickname = '' or (public.is_clean_text(nickname) and char_length(nickname) between 2 and 30)),
  add constraint profiles_real_name_rule check (
    public.is_clean_text(real_name) and char_length(real_name) <= 60),
  add constraint profiles_avatar_url_rule check (avatar_url is null or char_length(avatar_url) <= 2048),
  -- Showing your real name needs a real name.
  add constraint profiles_name_display_rule check (name_display <> 'real' or real_name <> '');

alter table public.players
  add constraint players_name_rule check (public.is_clean_text(name) and char_length(name) between 1 and 60);

-- Groups and events.
alter table public.groups
  add constraint groups_name_clean check (public.is_clean_text(name)),
  add constraint groups_description_rule check (
    description is null or (public.is_clean_text(description) and char_length(description) <= 280)),
  add constraint groups_avatar_url_rule check (avatar_url is null or char_length(avatar_url) <= 2048);

alter table public.events
  add constraint events_name_rule check (public.is_clean_text(name) and char_length(name) between 1 and 60),
  add constraint events_dates_rule check (ends_on is null or ends_on >= starts_on),
  add constraint events_settings_size check (pg_column_size(settings) <= 8192),
  add constraint events_format_rule check (
    format in ('stroke', 'stableford', 'match', 'scramble', 'best_ball', 'skins'));

alter table public.duels
  add constraint duels_format_rule check (
    format in ('stroke', 'stableford', 'match', 'scramble', 'best_ball', 'skins'));

alter table public.event_members
  add constraint event_members_team_rule check (
    team is null or (public.is_clean_text(team) and char_length(team) between 1 and 30));
alter table public.round_players
  add constraint round_players_team_rule check (
    team is null or (public.is_clean_text(team) and char_length(team) between 1 and 30));

-- Rounds and art.
alter table public.round_games
  add constraint round_games_settings_size check (pg_column_size(settings) <= 8192);
alter table public.renditions
  add constraint renditions_style_rule check (char_length(style) between 1 and 30),
  add constraint renditions_image_path_rule check (image_path is null or char_length(image_path) <= 300);

-- Guests and groups get their creator from the session, so it can't be faked.
alter table public.players alter column created_by set default auth.uid();
alter table public.groups alter column created_by set default auth.uid();
alter table public.events alter column created_by set default auth.uid();
alter table public.invites alter column created_by set default auth.uid();

-- New accounts: names from Apple or Google are cleaned and cut to fit.
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
declare full_name text := public.clean_text(
  coalesce(new.raw_user_meta_data ->> 'full_name', new.raw_user_meta_data ->> 'name', ''), 60);
begin
  insert into profiles (id, real_name) values (new.id, full_name);
  insert into players (user_id, name, created_by) values (new.id, coalesce(nullif(full_name, ''), 'New player'), new.id);
  return new;
end;
$$;
revoke execute on function public.handle_new_user() from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 2. Column permissions
-- ---------------------------------------------------------------------------
-- Supabase grants every table to anon and authenticated by default; row-level
-- security then picks the rows. Here we also pick the columns. Anything not
-- granted (ids, timestamps, who created what, results, badges) is set by
-- defaults, triggers or server functions, never by the app.

revoke insert, update, delete, truncate, references, trigger on all tables in schema public from authenticated;

grant update (real_name, nickname, name_display, avatar_url, home_course_id) on public.profiles to authenticated;

grant insert (name, group_id) on public.players to authenticated;
grant update (name) on public.players to authenticated;

grant insert (name, description, avatar_url) on public.groups to authenticated;
grant update (name, description, avatar_url) on public.groups to authenticated;
grant delete on public.groups to authenticated;

grant insert (group_id, player_id, role) on public.group_members to authenticated;
grant update (role) on public.group_members to authenticated;
grant delete on public.group_members to authenticated;

grant insert (kind, group_id, name, format, scoring, rounds_counted, starts_on, ends_on, settings)
  on public.events to authenticated;
grant update (name, format, scoring, rounds_counted, starts_on, ends_on, settings)
  on public.events to authenticated;
grant delete on public.events to authenticated;

grant insert (event_id, player_id, role, team) on public.event_members to authenticated;
grant update (role, team) on public.event_members to authenticated;
grant delete on public.event_members to authenticated;

grant insert (course_id, tee_id, played_on, holes, format, group_id, event_id) on public.rounds to authenticated;
grant update (tee_id, played_on, holes, format, group_id, event_id) on public.rounds to authenticated;
grant delete on public.rounds to authenticated;

grant insert (round_id, player_id, team) on public.round_players to authenticated;
grant update (team) on public.round_players to authenticated;
grant delete on public.round_players to authenticated;

grant insert (round_id, player_id, hole, strokes, putts, gir) on public.hole_scores to authenticated;
grant update (strokes, putts, gir) on public.hole_scores to authenticated;
grant delete on public.hole_scores to authenticated;

grant insert (round_id, game, settings) on public.round_games to authenticated;
grant update (settings) on public.round_games to authenticated;
grant delete on public.round_games to authenticated;

grant insert (challenger_id, opponent_id, format) on public.duels to authenticated;
grant update (status) on public.duels to authenticated;

grant insert (round_id, event_id, player_id, style, image_path) on public.renditions to authenticated;
grant delete on public.renditions to authenticated;

grant insert (kind, target_id) on public.invites to authenticated;
grant delete on public.invites to authenticated;

-- Changed only through server functions: a round's status (finish_round), an
-- event's status and results (settling, still to come), a duel's rounds and
-- winner (still to come).
-- Not granted at all: courses, course_holes, course_tees, tee_holes (the course
-- importer uses the service role), event_results, score_edits, badges and
-- player_badges (written by triggers and server functions only).

-- ---------------------------------------------------------------------------
-- 3. Tighter policies
-- ---------------------------------------------------------------------------

-- Is this hole part of the round? Front nine is 1-9, back nine 10-18, and a
-- nine-hole course only has holes 1-9.
create or replace function public.round_has_hole(r uuid, h int)
returns boolean language sql stable security definer set search_path = public as $$
  select public.can_see_round(r) and exists (
    select 1 from rounds ro join courses c on c.id = ro.course_id
    where ro.id = r
      and h <= c.hole_count
      and h between (case ro.holes when 'back9' then 10 else 1 end)
                and (case ro.holes when 'front9' then 9 else 18 end)
  )
$$;

create or replace function public.is_round_player(r uuid, p uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select public.can_see_round(r) and exists (select 1 from round_players where round_id = r and player_id = p)
$$;

create or replace function public.round_is_live(r uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select public.can_see_round(r) and exists (select 1 from rounds where id = r and status = 'live')
$$;

-- Group members: nobody becomes, or stops being, the owner through the API.
-- create_group() makes the owner; a transfer will get its own function.
drop policy "group_members: admins add" on public.group_members;
-- Admins add the group's own guests; people with accounts join through an
-- invite link (accept_invite), so nobody is added to a group without agreeing.
create policy "group_members: admins add" on public.group_members for insert with check (
  public.is_group_admin(group_id) and role <> 'owner'
  and exists (select 1 from players p where p.id = player_id and p.group_id = group_members.group_id)
);
drop policy "group_members: admins update" on public.group_members;
create policy "group_members: admins update" on public.group_members for update
  using (public.is_group_admin(group_id) and role <> 'owner')
  with check (public.is_group_admin(group_id) and role <> 'owner');
drop policy "group_members: admins or self remove" on public.group_members;
create policy "group_members: admins or self remove" on public.group_members for delete using (
  role <> 'owner' and (public.is_group_admin(group_id) or player_id = public.my_player_id())
);

-- Rounds: a round can only be tagged to a group or event you belong to, on
-- the way in and on every later change.
drop policy "rounds: scorer or admin update" on public.rounds;
create policy "rounds: scorer or admin update" on public.rounds for update
  using (public.can_score_round(id))
  with check (
    public.can_score_round(id)
    and (group_id is null or public.is_group_member(group_id))
    and (event_id is null or public.is_event_member(event_id))
  );

-- Scores: only for players in the round, and only for holes the round plays.
drop policy "hole_scores: scorer writes" on public.hole_scores;
-- Once a round is final, scores can only be changed (and every change is
-- logged in score_edits), not added or removed.
create policy "hole_scores: scorer adds" on public.hole_scores for insert with check (
  public.can_score_round(round_id)
  and public.round_is_live(round_id)
  and public.is_round_player(round_id, player_id)
  and public.round_has_hole(round_id, hole)
);
create policy "hole_scores: scorer updates" on public.hole_scores for update
  using (public.can_score_round(round_id))
  with check (public.can_score_round(round_id));
create policy "hole_scores: scorer removes" on public.hole_scores for delete using (
  public.can_score_round(round_id) and public.round_is_live(round_id)
);

-- Round players: the scorer adds people they already know (anyone whose player
-- they can see: group mates, round mates, event mates, duel opponents) or themselves.
drop policy "round_players: scorer manages" on public.round_players;
create policy "round_players: scorer adds" on public.round_players for insert with check (
  public.can_score_round(round_id) and exists (select 1 from players p where p.id = player_id)
);
create policy "round_players: scorer updates" on public.round_players for update
  using (public.can_score_round(round_id)) with check (public.can_score_round(round_id));
create policy "round_players: scorer removes" on public.round_players for delete using (public.can_score_round(round_id));

-- Finishing a round. Reopening isn't offered: fixes after the round is final
-- are score updates, and each one is logged.
create or replace function public.finish_round(p_round uuid)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.can_score_round(p_round) then
    raise exception 'only the scorer or an admin can finish this round';
  end if;
  update rounds set status = 'final', finished_at = now() where id = p_round and status = 'live';
end;
$$;
revoke execute on function public.finish_round(uuid) from public, anon;
grant execute on function public.finish_round(uuid) to authenticated;

-- Duels: you can't challenge yourself, and no one settles a duel by hand
-- (a server function will settle it from the two rounds).
drop policy "duels: challenge" on public.duels;
create policy "duels: challenge" on public.duels for insert with check (
  challenger_id = public.my_player_id() and opponent_id is distinct from challenger_id
);
-- Only the opponent accepts or declines; either player can call it off.
drop policy "duels: involved update" on public.duels;
create policy "duels: involved update" on public.duels for update
  using (
    (challenger_id = public.my_player_id() or opponent_id = public.my_player_id())
    and status in ('pending', 'accepted')
  )
  with check (
    (opponent_id = public.my_player_id() and status in ('accepted', 'declined'))
    or ((challenger_id = public.my_player_id() or opponent_id = public.my_player_id()) and status = 'canceled')
  );

-- Invites: only for something you're part of. Group invites need a group
-- member, event invites an event admin, duel invites one of the two players.
drop policy "invites: create" on public.invites;
create policy "invites: create" on public.invites for insert with check (
  created_by = auth.uid() and (
    (kind = 'group' and public.is_group_member(target_id))
    or (kind = 'event' and public.is_event_admin(target_id))
    or (kind = 'duel' and exists (
      select 1 from duels d where d.id = target_id and public.my_player_id() in (d.challenger_id, d.opponent_id)))
    or (kind = 'app' and target_id is null)
  )
);

-- Renditions: only of a round you played or an event you're in.
drop policy "renditions: create own" on public.renditions;
create policy "renditions: create own" on public.renditions for insert with check (
  player_id = public.my_player_id()
  and (round_id is null or public.is_round_player(round_id, player_id))
  and (event_id is null or public.is_event_member(event_id))
);

-- Searching by name: treat % and _ as letters, not wildcards.
create or replace function public.search_players(p_query text)
returns table (player_id uuid, name text) language sql stable security definer set search_path = public as $$
  select id, name from players
  where user_id is not null and not is_former and user_id <> auth.uid()
    and char_length(p_query) between 2 and 60
    and name ilike '%' || replace(replace(replace(p_query, '\', '\\'), '%', '\%'), '_', '\_') || '%'
  order by name limit 20
$$;
revoke execute on function public.search_players(text) from public, anon;
grant execute on function public.search_players(text) to authenticated;

-- Helpers the policies call. Each answers only about rounds the caller can see.
revoke execute on function public.round_has_hole(uuid, int) from public, anon;
revoke execute on function public.is_round_player(uuid, uuid) from public, anon;
revoke execute on function public.round_is_live(uuid) from public, anon;
grant execute on function public.round_is_live(uuid) to authenticated;
grant execute on function public.round_has_hole(uuid, int) to authenticated;
grant execute on function public.is_round_player(uuid, uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- 4. Signed-out visitors
-- ---------------------------------------------------------------------------
-- Signed-out visitors read the badge catalog and shared rounds (through
-- get_shared_round), and nothing else. They can't write anything.
revoke all on all tables in schema public from anon;
grant select on public.badges to anon;

-- Tables added later start with no access for signed-out visitors, and no
-- write access for players until a migration grants the columns.
alter default privileges in schema public revoke all on tables from anon;
alter default privileges in schema public revoke insert, update, delete, truncate, references, trigger on tables from authenticated;

-- ---------------------------------------------------------------------------
-- 6. Score shape, round layout and leftover invites
-- ---------------------------------------------------------------------------

-- You can't putt more times than you swing.
alter table public.hole_scores
  add constraint hole_scores_putts_within_strokes check (putts is null or putts <= strokes);

-- Once a round has scores, its holes (front nine, back nine, all 18) can only
-- change to a layout that still includes every scored hole.
create or replace function public.guard_round_layout()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.holes is distinct from old.holes and exists (
    select 1 from hole_scores s
    where s.round_id = new.id
      and s.hole not between (case new.holes when 'back9' then 10 else 1 end)
                         and (case new.holes when 'front9' then 9 else 18 end)
  ) then
    raise exception 'this round already has scores outside that layout' using errcode = 'check_violation';
  end if;
  return new;
end;
$$;
revoke execute on function public.guard_round_layout() from public, anon, authenticated;
create trigger rounds_guard_layout before update of holes on public.rounds
  for each row execute function public.guard_round_layout();

-- Invites made under the old, open policy: keep only those the creator could
-- make today, so a code minted for someone else's group stops working.
delete from public.invites i
where (i.kind = 'group' and not exists (
         select 1 from public.group_members gm join public.players p on p.id = gm.player_id
         where gm.group_id = i.target_id and p.user_id = i.created_by))
   or (i.kind = 'event' and not exists (
         select 1 from public.event_members em join public.players p on p.id = em.player_id
         where em.event_id = i.target_id and p.user_id = i.created_by and em.role = 'admin'))
   or (i.kind = 'duel' and not exists (
         select 1 from public.duels d join public.players p on p.id in (d.challenger_id, d.opponent_id)
         where d.id = i.target_id and p.user_id = i.created_by))
   or (i.kind = 'app' and i.target_id is not null);
