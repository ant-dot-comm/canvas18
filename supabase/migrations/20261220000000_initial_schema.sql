-- Canvas18 initial schema
-- Every round is a painting. Every score points at a player; a player is either
-- a real account (user_id set) or a guest (user_id null). When a guest signs up,
-- their player row gets linked to the new account, so their rounds move with it.

create extension if not exists pgcrypto;

-- ---------------------------------------------------------------------------
-- People
-- ---------------------------------------------------------------------------

create table public.profiles (
  id             uuid primary key references auth.users (id) on delete cascade,
  real_name      text not null default '',
  nickname       text not null default '',
  name_display   text not null default 'nickname' check (name_display in ('nickname', 'real')),
  avatar_url     text,
  home_course_id uuid,
  created_at     timestamptz not null default now(),
  updated_at     timestamptz not null default now()
);

create table public.players (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid unique references auth.users (id) on delete set null,
  name        text not null,
  -- Guests belong to the group that added them; account players have no group.
  group_id    uuid,
  created_by  uuid references auth.users (id) on delete set null,
  claimed_at  timestamptz,
  -- Set when the account is deleted: the player shows as "Former player".
  is_former   boolean not null default false,
  created_at  timestamptz not null default now()
);
create index players_group_idx on public.players (group_id);

-- ---------------------------------------------------------------------------
-- Groups
-- ---------------------------------------------------------------------------

create table public.groups (
  id          uuid primary key default gen_random_uuid(),
  name        text not null check (length(name) between 1 and 60),
  description text,
  avatar_url  text,
  created_by  uuid references auth.users (id) on delete set null,
  created_at  timestamptz not null default now()
);

alter table public.players
  add constraint players_group_fk foreign key (group_id) references public.groups (id) on delete cascade;

create table public.group_members (
  group_id   uuid not null references public.groups (id) on delete cascade,
  player_id  uuid not null references public.players (id) on delete cascade,
  role       text not null default 'member' check (role in ('owner', 'admin', 'member')),
  joined_at  timestamptz not null default now(),
  primary key (group_id, player_id)
);
create index group_members_player_idx on public.group_members (player_id);

-- ---------------------------------------------------------------------------
-- Courses (filled on demand from the course data source; no manual entry)
-- ---------------------------------------------------------------------------

create table public.courses (
  id          uuid primary key default gen_random_uuid(),
  name        text not null,
  city        text,
  region      text,
  country     text,
  lat         double precision,
  lng         double precision,
  hole_count  smallint not null check (hole_count in (9, 18)),
  source      text not null,
  source_id   text not null,
  fetched_at  timestamptz not null default now(),
  unique (source, source_id)
);
create index courses_name_idx on public.courses using gin (to_tsvector('simple', name));

alter table public.profiles
  add constraint profiles_home_course_fk foreign key (home_course_id) references public.courses (id) on delete set null;

create table public.course_holes (
  course_id  uuid not null references public.courses (id) on delete cascade,
  hole       smallint not null check (hole between 1 and 18),
  par        smallint not null check (par between 3 and 6),
  primary key (course_id, hole)
);

create table public.course_tees (
  id         uuid primary key default gen_random_uuid(),
  course_id  uuid not null references public.courses (id) on delete cascade,
  name       text not null,
  color      text
);
create index course_tees_course_idx on public.course_tees (course_id);

create table public.tee_holes (
  tee_id  uuid not null references public.course_tees (id) on delete cascade,
  hole    smallint not null check (hole between 1 and 18),
  yards   smallint not null check (yards between 30 and 800),
  primary key (tee_id, hole)
);

-- ---------------------------------------------------------------------------
-- Tournaments and leagues
-- ---------------------------------------------------------------------------

create table public.events (
  id              uuid primary key default gen_random_uuid(),
  kind            text not null check (kind in ('tournament', 'league')),
  group_id        uuid references public.groups (id) on delete cascade,
  name            text not null,
  format          text not null default 'stroke',
  -- How results are counted: total strokes, average, best round, or league points.
  scoring         text not null default 'total' check (scoring in ('total', 'average', 'best', 'points')),
  rounds_counted  smallint not null default 1 check (rounds_counted between 1 and 52),
  starts_on       date not null default current_date,
  ends_on         date,
  status          text not null default 'active' check (status in ('upcoming', 'active', 'settled', 'canceled')),
  settings        jsonb not null default '{}',
  created_by      uuid references auth.users (id) on delete set null,
  created_at      timestamptz not null default now(),
  settled_at      timestamptz
);

create table public.event_members (
  event_id   uuid not null references public.events (id) on delete cascade,
  player_id  uuid not null references public.players (id) on delete cascade,
  role       text not null default 'player' check (role in ('admin', 'player')),
  team       text,
  primary key (event_id, player_id)
);
create index event_members_player_idx on public.event_members (player_id);

-- Snapshot taken when an event settles, so results never shift later.
create table public.event_results (
  event_id   uuid not null references public.events (id) on delete cascade,
  player_id  uuid not null references public.players (id) on delete cascade,
  position   smallint not null,
  score      numeric,
  points     numeric,
  primary key (event_id, player_id)
);

-- ---------------------------------------------------------------------------
-- Rounds
-- ---------------------------------------------------------------------------

create table public.rounds (
  id          uuid primary key default gen_random_uuid(),
  course_id   uuid not null references public.courses (id),
  tee_id      uuid references public.course_tees (id) on delete set null,
  played_on   date not null default current_date,
  holes       text not null default 'full18' check (holes in ('front9', 'back9', 'full18')),
  format      text not null default 'stroke'
              check (format in ('stroke', 'stableford', 'match', 'scramble', 'best_ball', 'skins')),
  scorer_id   uuid not null default auth.uid() references auth.users (id),
  -- Tagged to at most one group or one event.
  group_id    uuid references public.groups (id) on delete set null,
  event_id    uuid references public.events (id) on delete set null,
  status      text not null default 'live' check (status in ('live', 'final')),
  share_slug  text unique default encode(gen_random_bytes(8), 'hex'),
  created_at  timestamptz not null default now(),
  finished_at timestamptz,
  constraint rounds_one_tag check (group_id is null or event_id is null)
);
create index rounds_group_idx on public.rounds (group_id, played_on desc);
create index rounds_event_idx on public.rounds (event_id);

create table public.round_players (
  round_id   uuid not null references public.rounds (id) on delete cascade,
  player_id  uuid not null references public.players (id) on delete cascade,
  team       text,
  primary key (round_id, player_id)
);
create index round_players_player_idx on public.round_players (player_id);

create table public.hole_scores (
  id         uuid primary key default gen_random_uuid(),
  round_id   uuid not null references public.rounds (id) on delete cascade,
  player_id  uuid not null references public.players (id) on delete cascade,
  hole       smallint not null check (hole between 1 and 18),
  strokes    smallint not null check (strokes between 1 and 15),
  putts      smallint check (putts between 0 and 10),
  gir        boolean not null default false,
  updated_at timestamptz not null default now(),
  unique (round_id, player_id, hole)
);
create index hole_scores_round_idx on public.hole_scores (round_id);

-- Every change to a score after its round is final.
create table public.score_edits (
  id            uuid primary key default gen_random_uuid(),
  hole_score_id uuid not null references public.hole_scores (id) on delete cascade,
  edited_by     uuid references auth.users (id) on delete set null,
  old_strokes   smallint not null,
  new_strokes   smallint not null,
  edited_at     timestamptz not null default now()
);

create table public.round_games (
  id        uuid primary key default gen_random_uuid(),
  round_id  uuid not null references public.rounds (id) on delete cascade,
  game      text not null check (game in ('skins', 'nassau', 'wolf', 'bingo_bango_bongo', 'closest_to_pin', 'longest_drive')),
  settings  jsonb not null default '{}',
  results   jsonb
);

-- ---------------------------------------------------------------------------
-- Duels, badges, art
-- ---------------------------------------------------------------------------

create table public.duels (
  id             uuid primary key default gen_random_uuid(),
  challenger_id  uuid not null references public.players (id) on delete cascade,
  opponent_id    uuid references public.players (id) on delete cascade,
  format         text not null default 'stroke',
  status         text not null default 'pending' check (status in ('pending', 'accepted', 'declined', 'settled', 'canceled')),
  challenger_round_id uuid references public.rounds (id) on delete set null,
  opponent_round_id   uuid references public.rounds (id) on delete set null,
  winner_id      uuid references public.players (id) on delete set null,
  created_at     timestamptz not null default now(),
  settled_at     timestamptz
);

create table public.badges (
  code         text primary key,
  name         text not null,
  description  text not null,
  art          text
);

create table public.player_badges (
  player_id  uuid not null references public.players (id) on delete cascade,
  badge_code text not null references public.badges (code) on delete cascade,
  round_id   uuid references public.rounds (id) on delete cascade,
  earned_at  timestamptz not null default now(),
  primary key (player_id, badge_code)
);

create table public.renditions (
  id          uuid primary key default gen_random_uuid(),
  round_id    uuid references public.rounds (id) on delete cascade,
  event_id    uuid references public.events (id) on delete cascade,
  player_id   uuid not null references public.players (id) on delete cascade,
  style       text not null,
  image_path  text,
  share_slug  text unique default encode(gen_random_bytes(8), 'hex'),
  created_at  timestamptz not null default now(),
  constraint renditions_one_subject check ((round_id is null) <> (event_id is null))
);

-- One invite-link system for groups, events, duels, and the app itself.
create table public.invites (
  code        text primary key default encode(gen_random_bytes(6), 'hex'),
  kind        text not null check (kind in ('group', 'event', 'duel', 'app')),
  target_id   uuid,
  created_by  uuid references auth.users (id) on delete cascade,
  expires_at  timestamptz default now() + interval '30 days',
  created_at  timestamptz not null default now()
);
