# Online daily shrine boards

The Daily shrine (Hall > Daily shrine) shows three boards: today's best climbs from every player, the best
climbs of all time, and your own top 5. The first two are kept in a free Supabase
project. Until it is connected, the game keeps each score on the device and posts it
the next time the boards load once they are connected.

## Status

Connected (Dec 16, 2026): project samurai-rank in Prisinisim's Org (free plan), table and rules below already run. The URL and publishable key are in `godot-src/scripts/online.gd`.

Checked Dec 24, 2026: the project is awake and the table reads back (empty, no rows yet). The game's whole path (post, read back on today's and the all-time board, a second post for the same player and day counting as sent, and the "Couldn't reach the board" line) passes against `godot-src/tests/board_standin.py`, a local stand-in with the same rules; start it before `--selftest`. A real score has not yet been posted to the live table from a device.

## Privacy note

The game shows a short note on the daily shrine and its create screen, and the full note in Menu > Privacy (`D.PRIVACY` in `scripts/data.gd`). Keep it true to what the code sends: one row per shrine climb (name, score, stages, level, day, the save's random player ID), and one visit row a day (the same random ID, the day, the day the save began) unless Menu > Count my visits is off. If what is sent ever changes, change the note too.

## Setting it up (about 10 minutes, free)

1. Sign up at https://supabase.com and create a new project. Pick the region nearest
   your players (West US, for example). Save the database password somewhere safe; the
   game never needs it.
2. In the project, open **SQL Editor**, paste everything in the box below and press
   **Run**.
3. Open **Project Settings > API Keys**. Copy the **Project URL** and the
   **publishable key** (it starts with `sb_publishable_`). Both are meant to be public:
   the publishable key can only do what the rules below allow, which is reading the
   boards and posting a day's score.
4. Put them in `godot-src/scripts/online.gd` (`URL` and `KEY`), then re-export the web
   build into `godot/`.

Never put the **secret** key or the old **service_role** key in the game or the repo.
Those skip every rule.

```sql
create table public.daily_scores (
  id bigint generated always as identity primary key,
  day date not null,
  player uuid not null,
  name text not null check (char_length(name) between 1 and 14),
  score int not null check (score between 0 and 1000000),
  stages int not null check (stages between 0 and 10000),
  lvl int not null check (lvl between 1 and 30),
  created_at timestamptz not null default now(),
  unique (day, player),
  check (score = stages * 100 + lvl)
);

create index daily_scores_day_score on public.daily_scores (day, score desc);
create index daily_scores_score on public.daily_scores (score desc);

alter table public.daily_scores enable row level security;

create policy "anyone can read the boards"
  on public.daily_scores for select
  to anon
  using (true);

create policy "post today's score once"
  on public.daily_scores for insert
  to anon
  with check (
    day between (now() at time zone 'utc')::date - 1
            and (now() at time zone 'utc')::date
  );

grant select, insert on public.daily_scores to anon;
```

## How it works

- Each save file gets a random player id (`M.pid`). One score per player per day: a
  second post for the same day is turned away by the `unique (day, player)` rule.
- A post is accepted only for today or yesterday (UTC), so a run finished just before
  midnight still counts.
- Nobody can change or delete a score through the game's key. You can remove a bad
  entry yourself in the Supabase **Table Editor**.
- The game checks that the score matches its stages and level. A player who edits the
  web build could still post a made-up score that passes these checks; stopping that
  would need a server that replays the run.
- A free project pauses after 7 days with no activity. Players then see "Couldn't reach
  the board". Restore it from the Supabase dashboard; nothing is lost.

## Return counter

Once a UTC day, the game tells the counter that this save played today (`_visit` in
`scripts/main.gd`, `Online.visit`): the save's random ID (`M.pid`), today, and the day the
save began (`M.fd`, set the first time it runs). `M.vday` keeps the last day sent, so it
sends at most once a day per save. Menu > Count my visits (`M.novisit`) turns it off. A
second row for the same day comes back 409 and counts as sent. Until the table below
exists, the post fails quietly and is tried again on the next load.

The rows themselves can never be read with the game's key. Only the `returns` view can,
and it gives totals per starting day: how many saves began that day, how many came back
the next day, and how many came back within 7 days.

To set it up, open **SQL Editor** in the samurai-rank project, paste the box below and
press **Run**. To read the numbers, run `select * from returns;` there (or open the view in
the **Table Editor**). Saves that began before the counter existed show as starting on the
first day they were counted.

```sql
create table public.visits (
  player uuid not null,
  day date not null,
  first_day date not null check (first_day >= date '2026-12-01'),
  created_at timestamptz not null default now(),
  primary key (player, day),
  check (first_day <= day)
);

alter table public.visits enable row level security;

create policy "count today's visit once"
  on public.visits for insert
  to anon
  with check (
    day between (now() at time zone 'utc')::date - 1
            and (now() at time zone 'utc')::date
  );

revoke all on public.visits from anon, authenticated;
grant insert on public.visits to anon;

create view public.returns as
  select first_day,
         count(distinct player) as new_saves,
         count(distinct player) filter (where day = first_day + 1) as back_next_day,
         count(distinct player) filter (where day > first_day and day <= first_day + 7) as back_within_7_days
  from public.visits
  group by first_day
  order by first_day;

revoke all on public.returns from anon, authenticated;
grant select on public.returns to anon;
```

Supabase may mark the `returns` view as a "security definer view". That is on purpose:
it lets the view count rows that the game's key cannot read one by one.

