# Firstrise

**Tomorrow's bread from a small bakery, with your own mark cut into it. When the oven door shuts, nothing inside can change.**

[![A mark is cut into raw dough, the oven door shuts, and the loaf comes back baked with the mark open](media/preview.webp)](https://github.com/Khaled-Karam-DEV/firstrise/raw/main/media/firstrise-promo.mp4)

*Click the picture to download the film (32 seconds, with sound).*

![Firstrise](media/firstrise-cover.png)

When villages shared one oven, every family cut its own mark into the dough, so they'd know their loaf when it came out. Firstrise brings that back, and it answers the baker's evening question at the same time: how many tomorrow?

## What's in it

- **Your mark.** Take a place in tomorrow's oven and cut your mark into the raw loaf with a finger. If you'd rather not draw, it cuts one for you.
- **One oven, a set number of places.** You see it fill up. When the last place goes, that's it.
- **The door shuts at 21:00.** Until then you can change your loaf or take it out. After that nobody can, and the baker knows exactly what to bake.
- **It comes back baked.** The dough browns, your cut opens, and the loaf on your phone is the one to look for on the shelf.
- **At the counter.** The baker taps the mark someone shows them, and that loaf is handed over.

Left out on purpose: delivery, paying in the app and loyalty points.

## Run it

```bash
flutter pub get
flutter run
```

It starts on an invented bakery and keeps everything on the phone. "Be the baker" at the bottom shows the other side.

## Database

Apply `supabase/migrations` and `supabase/seed.sql` to a Supabase project, turn on anonymous sign-ins, then:

```bash
flutter run --dart-define SUPABASE_URL=... --dart-define SUPABASE_PUBLISHABLE_KEY=...
```

Customers join with the word on the card by the till. In the seed it's `marrow`. The first phone to use `marrow-baker-first` becomes the baker, and that code never works again. Change both before using it anywhere public.

These rules are held by the database itself, not only by the app:

- an oven never holds more loaves than it has places: a place is a row, and a loaf has to sit on one
- once the door is shut, nothing inside changes, not even with a direct update as the database's owner
- the door shuts by itself at the hour, and it never opens again for that day
- one loaf each per oven, and only you can change yours
- only the baker is told whose loaf is whose

## Tests

```bash
flutter test                                          # rules, screens, awkward sizes, text at 2×
cd supabase/tests && npm install && npm test          # the real migration, on Postgres in memory
flutter test supabase/tests/live.dart --dart-define … # five phones on a running Supabase
```

`film/shoot.dart` films the app one frame at a time. The large loaves in the film are the app's own shader, drawn in a browser.

## Good to know

- Marrow Lane and everyone who buys bread there are invented.
- No loaf is a photo. The dough, the flour, the cut and the crust are worked out for every pixel in [one shader](shaders/loaf.frag).
- You belong to a phone, not an account. A new phone means joining again, and today's loaf stays with the old one.
- The three breads and their prices are written in the app. There's no screen for editing them.
- It was checked as a release build on an Android emulator, and against a local Supabase. The iPhone version has never been built or run.
