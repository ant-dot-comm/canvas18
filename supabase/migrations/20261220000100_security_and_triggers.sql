-- Canvas18 row-level security, helper functions, and triggers.
-- Rules:
--   * A round is visible to its players, its group or event, and (through
--     get_shared_round) anyone with its share link.
--   * Only members see a group.
--   * Only the scorer, or a group/event admin, can write scores. Edits to a
--     final round are logged in score_edits.
--   * Courses are readable by everyone signed in; only the server adds them.

-- ---------------------------------------------------------------------------
-- Helpers (security definer so policies can call them without recursion)
-- ---------------------------------------------------------------------------

create or replace function public.my_player_id()
returns uuid language sql stable security definer set search_path = public as $$
  select id from players where user_id = auth.uid()
$$;

create or replace function public.is_group_member(g uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from group_members gm
    join players p on p.id = gm.player_id
    where gm.group_id = g and p.user_id = auth.uid()
  )
$$;

create or replace function public.is_group_admin(g uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from group_members gm
    join players p on p.id = gm.player_id
    where gm.group_id = g and p.user_id = auth.uid() and gm.role in ('owner', 'admin')
  )
$$;

create or replace function public.is_event_member(e uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from event_members em
    join players p on p.id = em.player_id
    where em.event_id = e and p.user_id = auth.uid()
  ) or exists (
    select 1 from events ev where ev.id = e and ev.group_id is not null and public.is_group_member(ev.group_id)
  )
$$;

create or replace function public.is_event_admin(e uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from event_members em
    join players p on p.id = em.player_id
    where em.event_id = e and p.user_id = auth.uid() and em.role = 'admin'
  ) or exists (select 1 from events ev where ev.id = e and ev.created_by = auth.uid())
$$;

create or replace function public.can_see_round(r uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from rounds ro
    where ro.id = r and (
      ro.scorer_id = auth.uid()
      or exists (select 1 from round_players rp join players p on p.id = rp.player_id
                 where rp.round_id = ro.id and p.user_id = auth.uid())
      or (ro.group_id is not null and public.is_group_member(ro.group_id))
      or (ro.event_id is not null and public.is_event_member(ro.event_id))
    )
  )
$$;

create or replace function public.can_score_round(r uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from rounds ro
    where ro.id = r and (
      ro.scorer_id = auth.uid()
      or (ro.group_id is not null and public.is_group_admin(ro.group_id))
      or (ro.event_id is not null and public.is_event_admin(ro.event_id))
    )
  )
$$;

-- ---------------------------------------------------------------------------
-- Enable RLS everywhere
-- ---------------------------------------------------------------------------

alter table public.profiles       enable row level security;
alter table public.players        enable row level security;
alter table public.groups         enable row level security;
alter table public.group_members  enable row level security;
alter table public.courses        enable row level security;
alter table public.course_holes   enable row level security;
alter table public.course_tees    enable row level security;
alter table public.tee_holes      enable row level security;
alter table public.events         enable row level security;
alter table public.event_members  enable row level security;
alter table public.event_results  enable row level security;
alter table public.rounds         enable row level security;
alter table public.round_players  enable row level security;
alter table public.hole_scores    enable row level security;
alter table public.score_edits    enable row level security;
alter table public.round_games    enable row level security;
alter table public.duels          enable row level security;
alter table public.badges         enable row level security;
alter table public.player_badges  enable row level security;
alter table public.renditions     enable row level security;
alter table public.invites        enable row level security;

-- Profiles: own row only. Other people's names come through players.
create policy "profiles: read own" on public.profiles for select using (id = auth.uid());
create policy "profiles: update own" on public.profiles for update using (id = auth.uid());

-- Players: yourself, anyone sharing a group, round, event or duel with you.
-- Nickname search for duels goes through search_players(), not this table.
create policy "players: visible" on public.players for select using (
  user_id = auth.uid()
  or (group_id is not null and public.is_group_member(group_id))
  or exists (select 1 from group_members gm where gm.player_id = players.id and public.is_group_member(gm.group_id))
  or exists (select 1 from round_players rp where rp.player_id = players.id and public.can_see_round(rp.round_id))
  or exists (select 1 from event_members em where em.player_id = players.id and public.is_event_member(em.event_id))
  or exists (select 1 from duels d where (d.challenger_id = players.id or d.opponent_id = players.id)
             and public.my_player_id() in (d.challenger_id, d.opponent_id))
);
create policy "players: add guest" on public.players for insert with check (
  user_id is null and group_id is not null and public.is_group_member(group_id)
);
create policy "players: rename guest" on public.players for update using (
  user_id is null and group_id is not null and public.is_group_member(group_id)
);

-- Groups
create policy "groups: members read" on public.groups for select using (
  public.is_group_member(id) or created_by = auth.uid()
);
create policy "groups: create" on public.groups for insert with check (created_by = auth.uid());
create policy "groups: admins update" on public.groups for update using (public.is_group_admin(id));
create policy "groups: owner deletes" on public.groups for delete using (
  exists (select 1 from group_members gm join players p on p.id = gm.player_id
          where gm.group_id = groups.id and p.user_id = auth.uid() and gm.role = 'owner')
);

create policy "group_members: members read" on public.group_members for select using (public.is_group_member(group_id));
create policy "group_members: admins add" on public.group_members for insert with check (public.is_group_admin(group_id));
create policy "group_members: admins update" on public.group_members for update using (public.is_group_admin(group_id));
create policy "group_members: admins or self remove" on public.group_members for delete using (
  public.is_group_admin(group_id) or player_id = public.my_player_id()
);

-- Courses: read-only for signed-in users. The course importer uses the service role.
create policy "courses: read" on public.courses for select to authenticated using (true);
create policy "course_holes: read" on public.course_holes for select to authenticated using (true);
create policy "course_tees: read" on public.course_tees for select to authenticated using (true);
create policy "tee_holes: read" on public.tee_holes for select to authenticated using (true);

-- Events
create policy "events: members read" on public.events for select using (public.is_event_member(id) or created_by = auth.uid());
create policy "events: create" on public.events for insert with check (
  created_by = auth.uid() and (group_id is null or public.is_group_member(group_id))
);
create policy "events: admins update" on public.events for update using (public.is_event_admin(id));
create policy "events: admins delete" on public.events for delete using (public.is_event_admin(id));

create policy "event_members: read" on public.event_members for select using (public.is_event_member(event_id));
create policy "event_members: admins manage" on public.event_members for all
  using (public.is_event_admin(event_id)) with check (public.is_event_admin(event_id));

create policy "event_results: read" on public.event_results for select using (public.is_event_member(event_id));

-- Rounds
create policy "rounds: read" on public.rounds for select using (public.can_see_round(id));
create policy "rounds: create" on public.rounds for insert with check (
  scorer_id = auth.uid()
  and (group_id is null or public.is_group_member(group_id))
  and (event_id is null or public.is_event_member(event_id))
);
create policy "rounds: scorer or admin update" on public.rounds for update using (public.can_score_round(id));
create policy "rounds: scorer deletes" on public.rounds for delete using (scorer_id = auth.uid());

create policy "round_players: read" on public.round_players for select using (public.can_see_round(round_id));
create policy "round_players: scorer manages" on public.round_players for all
  using (public.can_score_round(round_id)) with check (public.can_score_round(round_id));

create policy "hole_scores: read" on public.hole_scores for select using (public.can_see_round(round_id));
create policy "hole_scores: scorer writes" on public.hole_scores for all
  using (public.can_score_round(round_id)) with check (public.can_score_round(round_id));

create policy "score_edits: read" on public.score_edits for select using (
  exists (select 1 from hole_scores hs where hs.id = score_edits.hole_score_id and public.can_see_round(hs.round_id))
);

create policy "round_games: read" on public.round_games for select using (public.can_see_round(round_id));
create policy "round_games: scorer manages" on public.round_games for all
  using (public.can_score_round(round_id)) with check (public.can_score_round(round_id));

-- Duels: the two players involved.
create policy "duels: involved read" on public.duels for select using (
  challenger_id = public.my_player_id() or opponent_id = public.my_player_id()
);
create policy "duels: challenge" on public.duels for insert with check (challenger_id = public.my_player_id());
create policy "duels: involved update" on public.duels for update using (
  challenger_id = public.my_player_id() or opponent_id = public.my_player_id()
);

-- Badges: the catalog is public; earned badges show app-wide.
create policy "badges: read" on public.badges for select using (true);
create policy "player_badges: read" on public.player_badges for select to authenticated using (true);

-- Renditions: creator manages; public viewing goes through the share link.
create policy "renditions: own read" on public.renditions for select using (player_id = public.my_player_id());
create policy "renditions: create own" on public.renditions for insert with check (player_id = public.my_player_id());
create policy "renditions: delete own" on public.renditions for delete using (player_id = public.my_player_id());

-- Invites: creators see theirs; redeeming goes through accept_invite().
create policy "invites: own read" on public.invites for select using (created_by = auth.uid());
create policy "invites: create" on public.invites for insert with check (created_by = auth.uid());
create policy "invites: delete own" on public.invites for delete using (created_by = auth.uid());

-- ---------------------------------------------------------------------------
-- Triggers
-- ---------------------------------------------------------------------------

-- New account: create the profile and the account's player.
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into profiles (id, real_name)
  values (new.id, coalesce(new.raw_user_meta_data ->> 'full_name', new.raw_user_meta_data ->> 'name', ''));
  insert into players (user_id, name, created_by)
  values (new.id, coalesce(new.raw_user_meta_data ->> 'full_name', new.raw_user_meta_data ->> 'name', 'New player'), new.id);
  return new;
end;
$$;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- Deleted account: keep the player and scores, shown as "Former player".
create or replace function public.handle_deleted_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  update players set is_former = true, name = 'Former player' where user_id = old.id;
  return old;
end;
$$;
create trigger on_auth_user_deleted before delete on auth.users
  for each row execute function public.handle_deleted_user();

-- Keep the player's name in step with the profile's chosen display name.
create or replace function public.sync_player_name()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  new.updated_at := now();
  update players
  set name = case when new.name_display = 'real' or new.nickname = '' then nullif(new.real_name, '') else new.nickname end
  where user_id = new.id and (case when new.name_display = 'real' or new.nickname = '' then nullif(new.real_name, '') else new.nickname end) is not null;
  return new;
end;
$$;
create trigger profiles_sync_name before update on public.profiles
  for each row execute function public.sync_player_name();

-- Log score changes once the round is final.
create or replace function public.log_score_edit()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.strokes <> old.strokes
     and exists (select 1 from rounds where id = new.round_id and status = 'final') then
    insert into score_edits (hole_score_id, edited_by, old_strokes, new_strokes)
    values (new.id, auth.uid(), old.strokes, new.strokes);
  end if;
  new.updated_at := now();
  return new;
end;
$$;
create trigger hole_scores_log_edit before update on public.hole_scores
  for each row execute function public.log_score_edit();

-- ---------------------------------------------------------------------------
-- RPCs
-- ---------------------------------------------------------------------------

-- Create a group and make the caller its owner in one step.
create or replace function public.create_group(p_name text, p_description text default null)
returns uuid language plpgsql security definer set search_path = public as $$
declare g uuid;
begin
  if auth.uid() is null then raise exception 'not signed in'; end if;
  insert into groups (name, description, created_by) values (p_name, p_description, auth.uid()) returning id into g;
  insert into group_members (group_id, player_id, role) values (g, public.my_player_id(), 'owner');
  return g;
end;
$$;

-- Redeem an invite link: join a group or event.
create or replace function public.accept_invite(p_code text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare inv invites; me uuid := public.my_player_id();
begin
  if me is null then raise exception 'not signed in'; end if;
  select * into inv from invites where code = p_code and (expires_at is null or expires_at > now());
  if not found then raise exception 'invite not found or expired'; end if;
  if inv.kind = 'group' then
    insert into group_members (group_id, player_id) values (inv.target_id, me) on conflict do nothing;
  elsif inv.kind = 'event' then
    insert into event_members (event_id, player_id) values (inv.target_id, me) on conflict do nothing;
  end if;
  return jsonb_build_object('kind', inv.kind, 'target_id', inv.target_id);
end;
$$;

-- A guest signs up: link the guest player to the caller's account. The new
-- account's own empty player is folded into the guest so rounds stay intact.
create or replace function public.claim_guest(p_guest_player uuid)
returns void language plpgsql security definer set search_path = public as $$
declare me uuid := public.my_player_id();
begin
  if me is null then raise exception 'not signed in'; end if;
  if not exists (select 1 from players where id = p_guest_player and user_id is null and not is_former) then
    raise exception 'not a claimable guest';
  end if;
  if not exists (select 1 from players g where g.id = p_guest_player and public.is_group_member(g.group_id)) then
    raise exception 'join the guest''s group first';
  end if;
  -- Move anything the fresh account player already has onto the guest player.
  update round_players set player_id = p_guest_player where player_id = me
    and not exists (select 1 from round_players x where x.round_id = round_players.round_id and x.player_id = p_guest_player);
  update hole_scores set player_id = p_guest_player where player_id = me;
  update group_members set player_id = p_guest_player where player_id = me
    and not exists (select 1 from group_members x where x.group_id = group_members.group_id and x.player_id = p_guest_player);
  update event_members set player_id = p_guest_player where player_id = me
    and not exists (select 1 from event_members x where x.event_id = event_members.event_id and x.player_id = p_guest_player);
  update player_badges set player_id = p_guest_player where player_id = me
    and not exists (select 1 from player_badges x where x.badge_code = player_badges.badge_code and x.player_id = p_guest_player);
  update duels set challenger_id = p_guest_player where challenger_id = me;
  update duels set opponent_id = p_guest_player where opponent_id = me;
  update renditions set player_id = p_guest_player where player_id = me;
  delete from players where id = me;
  update players set user_id = auth.uid(), group_id = null, claimed_at = now() where id = p_guest_player;
end;
$$;

-- Find players by name to start a duel. Returns names only.
create or replace function public.search_players(p_query text)
returns table (player_id uuid, name text) language sql stable security definer set search_path = public as $$
  select id, name from players
  where user_id is not null and not is_former and user_id <> auth.uid()
    and length(p_query) >= 2 and name ilike '%' || p_query || '%'
  order by name limit 20
$$;

-- Public view of a round through its share link (no sign-in needed).
create or replace function public.get_shared_round(p_slug text)
returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'round', to_jsonb(r) - 'scorer_id',
    'course', jsonb_build_object('name', c.name, 'city', c.city, 'region', c.region),
    'holes', (select jsonb_agg(jsonb_build_object('hole', h.hole, 'par', h.par) order by h.hole) from course_holes h where h.course_id = c.id),
    'players', (select jsonb_agg(jsonb_build_object('id', p.id, 'name', p.name, 'team', rp.team))
                from round_players rp join players p on p.id = rp.player_id where rp.round_id = r.id),
    'scores', (select jsonb_agg(jsonb_build_object('player_id', s.player_id, 'hole', s.hole, 'strokes', s.strokes))
               from hole_scores s where s.round_id = r.id)
  )
  from rounds r join courses c on c.id = r.course_id
  where r.share_slug = p_slug
$$;

grant execute on function public.get_shared_round(text) to anon, authenticated;
revoke execute on function public.create_group(text, text) from anon;
revoke execute on function public.accept_invite(text) from anon;
revoke execute on function public.claim_guest(uuid) from anon;
revoke execute on function public.search_players(text) from anon;
