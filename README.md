# Canvas18

_Every round is a painting. The course is your canvas, every shot is a stroke._

Canvas18 is a fun golf scorecard app for friend groups, tournaments and leagues. It is built with Expo (iOS, Android and web from one codebase) on top of Supabase.

## Get started

```bash
npm install
cp .env.example .env.local   # fill in the Supabase URL and publishable key
npx expo start
```

## Database

Migrations live in `supabase/migrations/` and test data in `supabase/seed.sql`.

- **Schema:** 21 tables. Every score points at a player, and a player is either an account or a guest. When a guest signs up, `claim_guest()` links their player to the new account, so their rounds move with them.
- **Security:** row-level security on every table. A round is visible to its players, its group or event, and anyone with its share link (`get_shared_round()`).
- **Seed data:** fake people, courses, groups, a tournament in progress, a settled tournament, a league season, a guest to claim, an admin score fix and a deleted account. The header of `seed.sql` lists the test accounts. Never run it against production.

## Decisions

- Expo with Expo Router; the website is Expo's web build, phone layout centered on a designed background.
- Supabase free project during the build with a keep-alive ping, then Pro right before launch.
- Login: Sign in with Apple, Sign in with Google, and an email code. No passwords.
- Courses come from a course data source on demand. No manual course entry.
