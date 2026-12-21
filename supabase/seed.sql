-- Canvas18 test data. Fake people, fake courses, every user journey we test.
-- Safe to run on a fresh database only (local `supabase db reset`, or a brand-new
-- dev project). Never run against production.
--
-- Test accounts (sign in with an email code; locally, codes show up in Inbucket):
--   sam@canvas18.test  Solo player: no groups, rounds at three courses, badges, a rendition
--   bea@canvas18.test  Busy player: three groups, shows real name, active duel with Sam
--   gus@canvas18.test  Group owner/admin of Saturday Crew; fixed a score (edit log entry)
--   lou@canvas18.test  League player, halfway through the Work League season
--   tia@canvas18.test  Tournament player in the Winter Classic
--   dee@canvas18.test  Deleted at the end of this script -> "Former player"
-- Guests: Uncle Rick (has old rounds; claimable on sign-up) and Big Mike, both in Saturday Crew.
-- Missing course journey: search for "Augusta"; no seeded course matches.
-- Invite link to test joining: code satcrew1 (Saturday Crew).

do $$ begin perform setseed(0.18); end $$;

-- ---------------------------------------------------------------------------
-- Accounts (the on_auth_user_created trigger makes profiles and players)
-- ---------------------------------------------------------------------------
insert into auth.users (instance_id, id, aud, role, email, email_confirmed_at, raw_app_meta_data, raw_user_meta_data, created_at, updated_at)
values
  ('00000000-0000-0000-0000-000000000000', '11111111-0000-0000-0000-000000000001', 'authenticated', 'authenticated', 'sam@canvas18.test', now(), '{"provider":"email","providers":["email"]}', '{"full_name":"Sam Rivera"}', now(), now()),
  ('00000000-0000-0000-0000-000000000000', '11111111-0000-0000-0000-000000000002', 'authenticated', 'authenticated', 'bea@canvas18.test', now(), '{"provider":"email","providers":["email"]}', '{"full_name":"Bea Okafor"}', now(), now()),
  ('00000000-0000-0000-0000-000000000000', '11111111-0000-0000-0000-000000000003', 'authenticated', 'authenticated', 'gus@canvas18.test', now(), '{"provider":"email","providers":["email"]}', '{"full_name":"Gus Lindqvist"}', now(), now()),
  ('00000000-0000-0000-0000-000000000000', '11111111-0000-0000-0000-000000000004', 'authenticated', 'authenticated', 'lou@canvas18.test', now(), '{"provider":"email","providers":["email"]}', '{"full_name":"Lou Tanaka"}', now(), now()),
  ('00000000-0000-0000-0000-000000000000', '11111111-0000-0000-0000-000000000005', 'authenticated', 'authenticated', 'tia@canvas18.test', now(), '{"provider":"email","providers":["email"]}', '{"full_name":"Tia Moreno"}', now(), now()),
  ('00000000-0000-0000-0000-000000000000', '11111111-0000-0000-0000-000000000006', 'authenticated', 'authenticated', 'dee@canvas18.test', now(), '{"provider":"email","providers":["email"]}', '{"full_name":"Dee Walsh"}', now(), now());

-- Nicknames and name settings (Bea shows her real name).
update public.profiles set nickname = 'Lefty Picasso'   where id = '11111111-0000-0000-0000-000000000001';
update public.profiles set nickname = 'Fairway Frida', name_display = 'real' where id = '11111111-0000-0000-0000-000000000002';
update public.profiles set nickname = 'Gus the Brush'   where id = '11111111-0000-0000-0000-000000000003';
update public.profiles set nickname = 'Lou Van Golf'    where id = '11111111-0000-0000-0000-000000000004';
update public.profiles set nickname = 'Tia Draw'        where id = '11111111-0000-0000-0000-000000000005';
update public.profiles set nickname = 'Dee Fade'        where id = '11111111-0000-0000-0000-000000000006';

-- ---------------------------------------------------------------------------
-- Courses (fake; source = 'seed')
-- ---------------------------------------------------------------------------
insert into public.courses (id, name, city, region, country, lat, lng, hole_count, source, source_id) values
  ('22222222-0000-0000-0000-000000000001', 'Mission Pines Golf Club', 'San Diego', 'CA', 'US', 32.82, -117.05, 18, 'seed', 'mission-pines'),
  ('22222222-0000-0000-0000-000000000002', 'Canyon Nine',             'Poway',     'CA', 'US', 32.96, -117.03,  9, 'seed', 'canyon-nine'),
  ('22222222-0000-0000-0000-000000000003', 'Seaside Links',           'Myrtle Beach', 'SC', 'US', 33.69, -78.89, 18, 'seed', 'seaside-links');

insert into public.course_holes (course_id, hole, par)
select '22222222-0000-0000-0000-000000000001'::uuid, h, (array[4,4,3,5,4,4,3,4,5, 4,3,4,5,4,4,3,5,4])[h] from generate_series(1, 18) h
union all
select '22222222-0000-0000-0000-000000000002'::uuid, h, (array[4,3,4,4,5,3,4,4,5])[h] from generate_series(1, 9) h
union all
select '22222222-0000-0000-0000-000000000003'::uuid, h, (array[5,4,3,4,4,4,3,4,5, 4,4,3,5,4,4,3,4,5])[h] from generate_series(1, 18) h;

insert into public.course_tees (id, course_id, name, color) values
  ('23333333-0000-0000-0000-000000000001', '22222222-0000-0000-0000-000000000001', 'Blue',  '#2F5DA8'),
  ('23333333-0000-0000-0000-000000000002', '22222222-0000-0000-0000-000000000001', 'White', '#F4F1EA');
insert into public.tee_holes (tee_id, hole, yards)
select '23333333-0000-0000-0000-000000000001'::uuid, hole, case par when 3 then 175 when 4 then 395 else 540 end
from public.course_holes where course_id = '22222222-0000-0000-0000-000000000001'
union all
select '23333333-0000-0000-0000-000000000002'::uuid, hole, case par when 3 then 150 when 4 then 360 else 495 end
from public.course_holes where course_id = '22222222-0000-0000-0000-000000000001';

-- ---------------------------------------------------------------------------
-- Groups, guests, memberships
-- ---------------------------------------------------------------------------
insert into public.groups (id, name, description, created_by) values
  ('33333333-0000-0000-0000-000000000001', 'Saturday Crew',     'Dawn patrol at Mission Pines.', '11111111-0000-0000-0000-000000000003'),
  ('33333333-0000-0000-0000-000000000002', 'Work League',       'Thursday nine after work.',     '11111111-0000-0000-0000-000000000002'),
  ('33333333-0000-0000-0000-000000000003', 'Myrtle Beach 2027', 'Four rounds, three days.',      '11111111-0000-0000-0000-000000000002');

insert into public.players (id, name, group_id, created_by) values
  ('44444444-0000-0000-0000-000000000001', 'Uncle Rick', '33333333-0000-0000-0000-000000000001', '11111111-0000-0000-0000-000000000003'),
  ('44444444-0000-0000-0000-000000000002', 'Big Mike',   '33333333-0000-0000-0000-000000000001', '11111111-0000-0000-0000-000000000003');

create temp table seed_p as
select p.id, u.email from public.players p join auth.users u on u.id = p.user_id;
create or replace function pg_temp.pid(e text) returns uuid language sql as $$ select id from seed_p where email = e || '@canvas18.test' $$;

insert into public.group_members (group_id, player_id, role) values
  ('33333333-0000-0000-0000-000000000001', pg_temp.pid('gus'), 'owner'),
  ('33333333-0000-0000-0000-000000000001', pg_temp.pid('bea'), 'member'),
  ('33333333-0000-0000-0000-000000000001', pg_temp.pid('tia'), 'member'),
  ('33333333-0000-0000-0000-000000000001', pg_temp.pid('dee'), 'member'),
  ('33333333-0000-0000-0000-000000000001', '44444444-0000-0000-0000-000000000001', 'member'),
  ('33333333-0000-0000-0000-000000000001', '44444444-0000-0000-0000-000000000002', 'member'),
  ('33333333-0000-0000-0000-000000000002', pg_temp.pid('bea'), 'owner'),
  ('33333333-0000-0000-0000-000000000002', pg_temp.pid('lou'), 'member'),
  ('33333333-0000-0000-0000-000000000002', pg_temp.pid('gus'), 'member'),
  ('33333333-0000-0000-0000-000000000003', pg_temp.pid('bea'), 'owner'),
  ('33333333-0000-0000-0000-000000000003', pg_temp.pid('tia'), 'admin');

insert into public.invites (code, kind, target_id, created_by, expires_at) values
  ('satcrew1', 'group', '33333333-0000-0000-0000-000000000001', '11111111-0000-0000-0000-000000000003', null);

-- ---------------------------------------------------------------------------
-- Events
-- ---------------------------------------------------------------------------
insert into public.events (id, kind, group_id, name, format, scoring, rounds_counted, starts_on, ends_on, status, created_by, settled_at) values
  ('55555555-0000-0000-0000-000000000001', 'tournament', '33333333-0000-0000-0000-000000000001', 'Winter Classic',     'stroke', 'total',  3, current_date - 21, current_date + 14, 'active',  '11111111-0000-0000-0000-000000000003', null),
  ('55555555-0000-0000-0000-000000000002', 'tournament', '33333333-0000-0000-0000-000000000001', 'Fall Invitational',  'stroke', 'best',   2, current_date - 90, current_date - 60, 'settled', '11111111-0000-0000-0000-000000000003', now() - interval '60 days'),
  ('55555555-0000-0000-0000-000000000003', 'league',     '33333333-0000-0000-0000-000000000002', 'Work League Season 1', 'stroke', 'points', 8, current_date - 28, current_date + 28, 'active', '11111111-0000-0000-0000-000000000002', null);

insert into public.event_members (event_id, player_id, role) values
  ('55555555-0000-0000-0000-000000000001', pg_temp.pid('gus'), 'admin'),
  ('55555555-0000-0000-0000-000000000001', pg_temp.pid('tia'), 'player'),
  ('55555555-0000-0000-0000-000000000001', pg_temp.pid('bea'), 'player'),
  ('55555555-0000-0000-0000-000000000001', '44444444-0000-0000-0000-000000000002', 'player'),
  ('55555555-0000-0000-0000-000000000002', pg_temp.pid('gus'), 'admin'),
  ('55555555-0000-0000-0000-000000000002', pg_temp.pid('dee'), 'player'),
  ('55555555-0000-0000-0000-000000000002', pg_temp.pid('tia'), 'player'),
  ('55555555-0000-0000-0000-000000000003', pg_temp.pid('bea'), 'admin'),
  ('55555555-0000-0000-0000-000000000003', pg_temp.pid('lou'), 'player'),
  ('55555555-0000-0000-0000-000000000003', pg_temp.pid('gus'), 'player');

-- ---------------------------------------------------------------------------
-- Rounds: a helper that makes a round with believable scores
-- ---------------------------------------------------------------------------
create or replace function pg_temp.make_round(
  p_course uuid, p_days_ago int, p_holes text, p_scorer text, p_players uuid[],
  p_group uuid default null, p_event uuid default null, p_format text default 'stroke'
) returns uuid language plpgsql as $$
declare r uuid; pl uuid; h record; lo int; hi int;
begin
  insert into public.rounds (course_id, played_on, holes, format, scorer_id, group_id, event_id, status, finished_at)
  values (p_course, current_date - p_days_ago, p_holes, p_format,
          (select id from auth.users where email = p_scorer || '@canvas18.test'),
          p_group, p_event, 'final', now() - make_interval(days => p_days_ago))
  returning id into r;
  lo := case p_holes when 'back9' then 10 else 1 end;
  hi := case p_holes when 'front9' then 9 else 18 end;
  foreach pl in array p_players loop
    insert into public.round_players (round_id, player_id) values (r, pl);
    for h in select hole, par from public.course_holes where course_id = p_course and hole between lo and hi loop
      insert into public.hole_scores (round_id, player_id, hole, strokes, putts, gir)
      values (r, pl, h.hole,
              greatest(2, h.par + (floor(random() * 4) - 1)::int),
              1 + floor(random() * 2)::int,
              random() < 0.35);
    end loop;
  end loop;
  return r;
end;
$$;

do $$
declare
  mp uuid := '22222222-0000-0000-0000-000000000001';
  cn uuid := '22222222-0000-0000-0000-000000000002';
  sl uuid := '22222222-0000-0000-0000-000000000003';
  crew uuid := '33333333-0000-0000-0000-000000000001';
  r uuid;
begin
  -- Solo player: three rounds at three courses, no group.
  perform pg_temp.make_round(mp, 40, 'full18', 'sam', array[pg_temp.pid('sam')]);
  perform pg_temp.make_round(cn, 25, 'front9', 'sam', array[pg_temp.pid('sam')]);
  r := pg_temp.make_round(sl, 10, 'full18', 'sam', array[pg_temp.pid('sam')]);
  insert into public.renditions (round_id, player_id, style, image_path)
  values (r, pg_temp.pid('sam'), 'watercolor', 'renditions/seed/sam-seaside.png');

  -- Guest with old rounds (Uncle Rick), played with the crew.
  perform pg_temp.make_round(mp, 70, 'back9', 'gus', array[pg_temp.pid('gus'), '44444444-0000-0000-0000-000000000001'::uuid], crew);
  perform pg_temp.make_round(mp, 50, 'back9', 'gus', array[pg_temp.pid('gus'), '44444444-0000-0000-0000-000000000001'::uuid, pg_temp.pid('bea')], crew);

  -- Casual group round with skins.
  r := pg_temp.make_round(mp, 7, 'full18', 'gus',
        array[pg_temp.pid('gus'), pg_temp.pid('bea'), pg_temp.pid('tia'), '44444444-0000-0000-0000-000000000002'::uuid], crew);
  insert into public.round_games (round_id, game, settings) values (r, 'skins', '{"stake": 2, "carryover": true}');

  -- Winter Classic: two of three rounds played.
  perform pg_temp.make_round(mp, 14, 'full18', 'gus',
    array[pg_temp.pid('gus'), pg_temp.pid('tia'), pg_temp.pid('bea'), '44444444-0000-0000-0000-000000000002'::uuid], null, '55555555-0000-0000-0000-000000000001');
  r := pg_temp.make_round(mp, 3, 'full18', 'tia',
    array[pg_temp.pid('gus'), pg_temp.pid('tia'), pg_temp.pid('bea'), '44444444-0000-0000-0000-000000000002'::uuid], null, '55555555-0000-0000-0000-000000000001');

  -- Group admin fix: Gus corrects Bea's score on hole 7 on a final round (logged).
  perform set_config('request.jwt.claim.sub', '11111111-0000-0000-0000-000000000003', true);
  update public.hole_scores set strokes = strokes + 1 where round_id = r and player_id = pg_temp.pid('bea') and hole = 7;
  perform set_config('request.jwt.claim.sub', '', true);

  -- Fall Invitational: settled, Dee won (she'll show as Former player).
  perform pg_temp.make_round(mp, 80, 'full18', 'gus',
    array[pg_temp.pid('gus'), pg_temp.pid('dee'), pg_temp.pid('tia')], null, '55555555-0000-0000-0000-000000000002');
  perform pg_temp.make_round(mp, 65, 'full18', 'gus',
    array[pg_temp.pid('gus'), pg_temp.pid('dee'), pg_temp.pid('tia')], null, '55555555-0000-0000-0000-000000000002');
  insert into public.event_results (event_id, player_id, position, score) values
    ('55555555-0000-0000-0000-000000000002', pg_temp.pid('dee'), 1, 79),
    ('55555555-0000-0000-0000-000000000002', pg_temp.pid('gus'), 2, 83),
    ('55555555-0000-0000-0000-000000000002', pg_temp.pid('tia'), 3, 86);

  -- Work League: four weekly back-nine rounds of eight.
  for w in 1..4 loop
    perform pg_temp.make_round(cn, 28 - (w - 1) * 7, 'front9', 'bea',
      array[pg_temp.pid('bea'), pg_temp.pid('lou'), pg_temp.pid('gus')], null, '55555555-0000-0000-0000-000000000003');
  end loop;

  -- Myrtle Beach trip group: one round so far.
  perform pg_temp.make_round(sl, 2, 'full18', 'tia', array[pg_temp.pid('tia'), pg_temp.pid('bea')], '33333333-0000-0000-0000-000000000003');
end $$;

-- Duel: Bea challenged Sam; accepted, waiting on rounds.
insert into public.duels (challenger_id, opponent_id, format, status)
values (pg_temp.pid('bea'), pg_temp.pid('sam'), 'stroke', 'accepted');

-- Badges.
insert into public.player_badges (player_id, badge_code) values
  (pg_temp.pid('sam'), 'first_stroke'), (pg_temp.pid('sam'), 'birdie_brush'), (pg_temp.pid('sam'), 'early_bird'),
  (pg_temp.pid('gus'), 'first_stroke'), (pg_temp.pid('tia'), 'first_stroke'), (pg_temp.pid('bea'), 'first_stroke'),
  (pg_temp.pid('dee'), 'trophy_case');

-- Deleted account journey: Dee leaves; her scores stay as "Former player".
delete from auth.users where email = 'dee@canvas18.test';
