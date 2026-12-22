-- Data guardrails: the database enforces every rule the app enforces.
--
-- Anyone signed in can call the API directly with the public key, so app-side
-- checks are only a convenience. This migration closes the gaps:
--   1. Value rules (check constraints) that match src/lib/rules.ts.
--   2. Column permissions, so a row you may edit only exposes the columns you
--      should change (no rewriting owners, links, slugs or results).
--   3. Policy fixes for writes that were too loose.
--   4. Trigger fixes so sign-up always produces valid rows.
--
-- The numbers below are mirrored in src/lib/rules.ts, and a test
-- (src/lib/__tests__/rules-match-db.test.ts) fails if the two drift apart.

-- ---------------------------------------------------------------------------
-- 1. Value rules
-- ---------------------------------------------------------------------------

alter table public.profiles
  add constraint profiles_nickname_shape check (
    nickname = '' or (nickname = btrim(nickname) and char_length(btrim(nickname)) between 2 and 30)
  ),
  add constraint profiles_real_name_shape check (
    real_name = btrim(real_name) and char_length(real_name) <= 80
  ),
  add constraint profiles_avatar_url_length check (char_length(avatar_url) <= 2048);

alter table public.players
  add constraint players_name_shape check (char_length(btrim(name)) between 1 and 80);

alter table public.groups
  add constraint groups_name_shape check (char_length(btrim(name)) between 1 and 60),
  add constraint groups_description_length check (char_length(description) <= 280),
  add constraint groups_avatar_url_length check (char_length(avatar_url) <= 2048);

alter table public.events
  add constraint events_name_shape check (char_length(btrim(name)) between 1 and 80),
  add constraint events_format_known check (
    format in ('stroke', 'stableford', 'match', 'scramble', 'best_ball', 'skins')
  ),
  add constraint events_dates_in_order check (ends_on is null or ends_on >= starts_on),
  add constraint events_settings_size check (pg_column_size(settings) <= 8192);

alter table public.event_members
  add constraint event_members_team_length check (char_length(team) <= 30);

alter table public.round_players
  add constraint round_players_team_length check (char_length(team) <= 30);

alter table public.hole_scores
  add constraint hole_scores_putts_within_strokes check (putts is null or putts <= strokes);

alter table public.round_games
  add constraint round_games_settings_size check (pg_column_size(settings) <= 8192),
  add constraint round_games_results_size check (pg_column_size(results) <= 32768);

alter table public.duels
  add constraint duels_format_known check (
    format in ('stroke', 'stableford', 'match', 'scramble', 'best_ball', 'skins')
  ),
  add constraint duels_not_yourself check (opponent_id is null or opponent_id <> challenger_id);

alter table public.renditions
  add constraint renditions_style_shape check (char_length(btrim(style)) between 1 and 40),
  add constraint renditions_image_path_length check (char_length(image_path) <= 512);

alter table public.invites
  add constraint invites_target_matches_kind check (
    (kind = 'app' and target_id is null) or (kind <> 'app' and target_id is not null)
  );

-- ---------------------------------------------------------------------------
-- 2. Column permissions
--    Row-level security decides which rows you may touch; these grants decide
--    which columns. Anything not listed can only change through a database
--    function (claim_guest, accept_invite, create_group) or the service role.
-- ---------------------------------------------------------------------------

revoke insert, update on all tables in schema public from anon, authenticated;

-- Profiles: created by the sign-up trigger, edited by their owner.
grant update (real_name, nickname, name_display, avatar_url, home_course_id)
  on public.profiles to authenticated;

-- Players: group members add and rename guests. Links to accounts, claims and
-- "Former player" status are set by functions only.
grant insert (name, group_id, created_by) on public.players to authenticated;
grant update (name) on public.players to authenticated;

grant insert (name, description, avatar_url, created_by) on public.groups to authenticated;
grant update (name, description, avatar_url) on public.groups to authenticated;

grant insert (group_id, player_id, role) on public.group_members to authenticated;
grant update (role) on public.group_members to authenticated;

grant insert (kind, group_id, name, format, scoring, rounds_counted, starts_on, ends_on, status, settings, created_by)
  on public.events to authenticated;
grant update (name, format, scoring, rounds_counted, starts_on, ends_on, status, settings, settled_at)
  on public.events to authenticated;

grant insert (event_id, player_id, role, team) on public.event_members to authenticated;
grant update (role, team) on public.event_members to authenticated;

-- Rounds: the share slug and scorer are fixed once created.
grant insert (course_id, tee_id, played_on, holes, format, scorer_id, group_id, event_id, status)
  on public.rounds to authenticated;
grant update (course_id, tee_id, played_on, holes, format, group_id, event_id, status, finished_at)
  on public.rounds to authenticated;

grant insert (round_id, player_id, team) on public.round_players to authenticated;
grant update (team) on public.round_players to authenticated;

-- Scores: which round, player and hole a score belongs to never changes.
grant insert (round_id, player_id, hole, strokes, putts, gir) on public.hole_scores to authenticated;
grant update (strokes, putts, gir) on public.hole_scores to authenticated;

grant insert (round_id, game, settings) on public.round_games to authenticated;
grant update (settings, results) on public.round_games to authenticated;

-- Duels: players link their rounds and respond. The winner and settlement are
-- set by a settle function (to come with the duels feature), never by hand.
grant insert (challenger_id, opponent_id, format) on public.duels to authenticated;
grant update (status, challenger_round_id, opponent_round_id) on public.duels to authenticated;

grant insert (round_id, event_id, player_id, style) on public.renditions to authenticated;

-- Invite codes are generated, never chosen.
grant insert (kind, target_id, created_by, expires_at) on public.invites to authenticated;

-- ---------------------------------------------------------------------------
-- 3. Policy fixes
-- ---------------------------------------------------------------------------

-- Guests are added by members of the guest's group, recorded as theirs.
drop policy "players: add guest" on public.players;
create policy "players: add guest" on public.players for insert with check (
  user_id is null and group_id is not null and public.is_group_member(group_id)
  and created_by = auth.uid()
);

-- Group membership: admins add the group's guests and manage roles, but only
-- the create_group function makes an owner, and nobody can demote or remove
-- the owner. Real accounts join through invite links (accept_invite).
drop policy "group_members: admins add" on public.group_members;
create policy "group_members: admins add guests" on public.group_members for insert with check (
  public.is_group_admin(group_id) and role <> 'owner'
  and exists (select 1 from players p where p.id = player_id and p.group_id = group_members.group_id)
);
drop policy "group_members: admins update" on public.group_members;
create policy "group_members: admins update" on public.group_members for update
  using (public.is_group_admin(group_id) and role <> 'owner')
  with check (public.is_group_admin(group_id) and role <> 'owner');
drop policy "group_members: admins or self remove" on public.group_members;
create policy "group_members: admins or self remove" on public.group_members for delete using (
  (public.is_group_admin(group_id) and role <> 'owner') or player_id = public.my_player_id()
);

-- Event membership: admins add players they can already see.
drop policy "event_members: admins manage" on public.event_members;
create policy "event_members: admins read-write" on public.event_members for all
  using (public.is_event_admin(event_id))
  with check (
    public.is_event_admin(event_id)
    and exists (select 1 from players p where p.id = player_id)
  );

-- Rounds can only be tagged to a group or event you belong to, on create and on edit.
drop policy "rounds: scorer or admin update" on public.rounds;
create policy "rounds: scorer or admin update" on public.rounds for update
  using (public.can_score_round(id))
  with check (
    public.can_score_round(id)
    and (group_id is null or public.is_group_member(group_id))
    and (event_id is null or public.is_event_member(event_id))
  );

-- Round players must be people the scorer can already see (themselves,
-- groupmates, event-mates, duel opponents or their group's guests).
drop policy "round_players: scorer manages" on public.round_players;
create policy "round_players: scorer manages" on public.round_players for all
  using (public.can_score_round(round_id))
  with check (
    public.can_score_round(round_id)
    and exists (select 1 from players p where p.id = player_id)
  );

-- Scores only for players in the round.
drop policy "hole_scores: scorer writes" on public.hole_scores;
create policy "hole_scores: scorer writes" on public.hole_scores for all
  using (public.can_score_round(round_id))
  with check (
    public.can_score_round(round_id)
    and exists (select 1 from round_players rp where rp.round_id = hole_scores.round_id and rp.player_id = hole_scores.player_id)
  );

-- Duels: the opponent must be a real, active account.
drop policy "duels: challenge" on public.duels;
create policy "duels: challenge" on public.duels for insert with check (
  challenger_id = public.my_player_id()
  and (opponent_id is null or exists (
    select 1 from players p where p.id = opponent_id and p.user_id is not null and not p.is_former
  ))
);
drop policy "duels: involved update" on public.duels;
create policy "duels: involved update" on public.duels for update
  using (challenger_id = public.my_player_id() or opponent_id = public.my_player_id())
  with check (
    (challenger_id = public.my_player_id() or opponent_id = public.my_player_id())
    and (challenger_round_id is null or public.can_see_round(challenger_round_id))
    and (opponent_round_id is null or public.can_see_round(opponent_round_id))
  );

-- Renditions only of rounds or events you can see.
drop policy "renditions: create own" on public.renditions;
create policy "renditions: create own" on public.renditions for insert with check (
  player_id = public.my_player_id()
  and (round_id is null or public.can_see_round(round_id))
  and (event_id is null or public.is_event_member(event_id))
);

-- Invites: only admins can invite to a group or event, and only the
-- challenger can share a duel. Before this, anyone could mint an invite to
-- any group id and use it to join.
drop policy "invites: create" on public.invites;
create policy "invites: create" on public.invites for insert with check (
  created_by = auth.uid()
  and case kind
    when 'group' then public.is_group_admin(target_id)
    when 'event' then public.is_event_admin(target_id)
    when 'duel'  then exists (select 1 from duels d where d.id = target_id and d.challenger_id = public.my_player_id())
    else true
  end
);

-- Scores must fit the round: front nine is holes 1-9, back nine 10-18, and a
-- 9-hole course has no back nine.
create or replace function public.check_hole_fits_round()
returns trigger language plpgsql security definer set search_path = public as $$
declare r_holes text; c_holes smallint;
begin
  select r.holes, c.hole_count into r_holes, c_holes
  from rounds r join courses c on c.id = r.course_id where r.id = new.round_id;
  if (r_holes = 'front9' and new.hole > 9)
     or (r_holes = 'back9' and new.hole < 10)
     or (new.hole > c_holes) then
    raise exception 'hole % is not part of this round', new.hole using errcode = 'check_violation';
  end if;
  return new;
end;
$$;
revoke execute on function public.check_hole_fits_round() from public, anon, authenticated;
create trigger hole_scores_fit_round before insert or update on public.hole_scores
  for each row execute function public.check_hole_fits_round();

-- ---------------------------------------------------------------------------
-- 4. Sign-up trigger: always produce valid names, even from long or blank
--    names sent by Apple, Google or the sign-up form.
-- ---------------------------------------------------------------------------

create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
declare full_name text := left(btrim(coalesce(new.raw_user_meta_data ->> 'full_name', new.raw_user_meta_data ->> 'name', '')), 80);
begin
  insert into profiles (id, real_name) values (new.id, btrim(full_name));
  insert into players (user_id, name, created_by)
  values (new.id, coalesce(nullif(btrim(full_name), ''), 'New player'), new.id);
  return new;
end;
$$;
revoke execute on function public.handle_new_user() from public, anon, authenticated;
