-- Starter badge catalog. Badges belong to the player and show app-wide.
insert into public.badges (code, name, description) values
  ('first_stroke',  'First Stroke',  'Signed your first round.'),
  ('early_bird',    'Early Bird',    'Teed off before sunrise.'),
  ('birdie_brush',  'Birdie Brush',  'Made your first birdie.'),
  ('eagle_eye',     'Eagle Eye',     'Made an eagle.'),
  ('masterpiece',   'Masterpiece',   'Shot a new personal best.'),
  ('ace',           'Gallery Ace',   'Made a hole-in-one.'),
  ('duel_winner',   'Brush Duelist', 'Won your first duel.'),
  ('trophy_case',   'Trophy Case',   'Won a tournament.')
on conflict (code) do nothing;
