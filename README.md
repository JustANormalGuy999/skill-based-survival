# Skill Based Survival

You are a blue square. Dodge the red lasers, jump between the platforms, survive as long as you can.

## Play

Double-click `index.html`.

| Action | Keys |
| --- | --- |
| Move | A / D or ← / → |
| Jump (hold for higher) | W, ↑ or Space |
| Dash (short burst, invulnerable, recharges) | Shift or left click |
| Pause | Esc |

## Turn on the global leaderboard

Until you do this, times are only saved on your own computer, and the place-based
unlocks (top 20, 3rd, 2nd, 1st) stay locked.

1. Make a free account and project at https://supabase.com.
2. In the project, open **SQL Editor**, paste all of `supabase.sql`, and press **Run**.
3. Copy the project URL and the public **publishable** (or **anon**) key from the project's API settings.
4. Put both in `config.js`. Never use the secret / service_role key.

## Let other people play

Upload the folder to any static web host, such as GitHub Pages, Netlify or itch.io.

## Known limit

Times are reported by the player's browser, so someone who knows how to use
developer tools could send a fake one. You can delete bad rows in the Supabase
table editor.

## Where things are

| File | What it holds |
| --- | --- |
| `game.js` | Movement, lasers, difficulty, screens |
| `cosmetics.js` | Colors, hats, trails and their unlock rules |
| `leaderboard.js` | Saving and loading times |
