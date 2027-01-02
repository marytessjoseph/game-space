# Game Space — guide for every build chat

Game Space is Tez's board-game web app (PWA). Live: https://game-space.boardgamez.workers.dev
Repo: github.com/marytessjoseph/game-space. Every push to `main` deploys automatically (Cloudflare Workers Builds, about 1 minute).

Tez is the owner. She is not a programmer: explain results in plain language, no code talk unless she asks.

## Build channels
Tez keeps one chat per area. A chat's first message says which one it is:
- **Game Space (main)** — the whole app: home page, settings, accounts, rooms/online play, feedback, ratings, sound, themes, and adding new games.
- **One chat per game** — Pictionary, Codenames, 7 Wonders, Azul, Cascadia, Carcassonne, Ludo, Phase 10. (Chess was removed in Dec 2026 and is only in git history. Phase 10 is hidden with `hidden:true` in `ALL_GAMES`: its code is still in index.html, but it's off the home page and links.)

Players see new names since Dec 2026: Pictionary → **Doodle**, Codenames → **Word Spies**, 7 Wonders → **Wonders of the World**, Azul → **Tile Palace**, Cascadia → **Wild Trails of PNW**, Carcassonne → **Castle Roads** (Ludo unchanged). Only the `name` in `ALL_GAMES` changed; ids, links, code names and chat names stay the old ones. Never show the old names to players in new text.

In a game chat, change only that game's code unless Tez asks for more. If a request needs shared code (turn bar, rooms, settings, sound engine), say so and keep the change small; tell Tez it affects every game.

## Several chats edit the same file — avoid clashes
Everything is in one file, `index.html`, and other chats may push at any time.
1. `git pull` right before you start editing, and again right before you commit.
2. If a pull or `git stash pop` conflicts, keep both sides' work; never throw away another chat's commit. Before every commit run `grep -n '^<<<<<<<\|^>>>>>>>' index.html` and make sure it prints nothing (the `gs-news` line often conflicts: merge both news items into one sentence).
3. Commit small and push soon after testing; don't sit on unpushed work.
4. Publish with this exact sequence, which stops if anything clashed:
   ```
   git stash && git pull && git stash pop && ! grep -n '^<<<<<<<\|^>>>>>>>' index.html && git add -A && git commit ... && git -c push.negotiate=true push
   ```
   If it stops, open the conflict, keep both sides, then commit and push.

## Where things are (search these markers in index.html)
| Area | Marker / name |
|---|---|
| Game list, order, colours, time badges | `GAMES` array; `/* ===== registry` |
| Game modules (init, apply, bot, status, view) | `const MODS={...}` maps id → module |
| Ludo | `/* ===== ludo game module` |
| Azul | `/* ===== azul game module` (`azEndRound`, `azScoreAnim`) |
| Cascadia | `/* ===== cascadia game module`; photos `PHOTOS`, `PHFILE` |
| Phase 10 | `/* ===== phase 10 game module` |
| Codenames | `/* ===== codenames game module` |
| Pictionary | `/* ===== pictionary game module` (word list, bot drawings) |
| 7 Wonders | `/* ===== 7 wonders game module`; images `img/sw-*.webp` |
| Carcassonne | `/* ===== Carcassonne game module` (`CCT` tiles) |
| Hidden puzzle drafts (Pixel Parade, Colour Tubes, Arrow Escape) | `/* ===== pixel parade`, `/* ===== puzzle corner`. Off the home page and links since 29 Dec 2026 (Tez didn't like them); code kept for a redo |
| Home page groups | `GCATS` + `cat:` in `ALL_GAMES` (board / party / puzzle) |
| Rules and guides | `/* ===== rules + guide` (`RULES`, `guideFor`) |
| Logos, backgrounds | `/* ===== game logos + painted scenes` (`LOGO`, `ARCI`) |
| Sessions, game loop | `/* ===== session` (`hostApply`, `loop`) |
| Online rooms | `/* ===== online (Supabase Realtime)` (`openRoom`, `lobby`, `roomDetails`, `roomRevive`) |
| Turn bar, timers, emotes | `/* ===== turn dock` (`turnDock`, `dockPlace`, `dockOff`) |
| Levels, mode pickers, routing | `/* ===== levels`, `/* ===== mode pickers`, `/* ===== routing` |
| Accounts, stats, badges | `/* ===== accounts`, `/* ===== profile` |
| Feedback, reviews, ratings | `/* ===== feedback channel` (`feedbackPage`, `reviewsPop`, `ratePop`, `rateAfterGame`) |
| Settings | `settingsPop` |
| Sound and music | `/* ===== sound` (`SND`, themes `TH`) |
| Database setup | `supabase-setup.sql` (Tez runs new parts herself in Supabase → SQL Editor) |

## Every change
1. Bump `<meta name="gs-version" content="...">` (format `YYYY-MM-DD.NNN`, increase NNN). A new version quietly adds a 🔔 "Update available" item and app-icon badge.
   For a change players should hear about (new feature, a game noticeably improved, an annoying bug fixed), also rewrite `<meta name="gs-news" content="...">` as one or two friendly sentences, e.g. "Azul: Medium bots are now easier." Changing gs-news is what makes players see an "Update available" pop-up when they open the app (or a slide-in note if they're mid-game). Leave gs-news unchanged for small fixes so players aren't interrupted. If you add or rename files in `img/`, also add them to the `IMGS` list in `sw.js` and bump `CACHE` there. The app works offline (bots and pass-the-phone), and `IMGS` is what makes every picture available without internet.
2. Test before pushing: syntax-check every `<script>` block with `node --check`, then load the page in Playwright (serve with `python3 -m http.server`) and check for page errors. Test on a phone-sized screen (about 390×800) as well as desktop.
3. Commit as Tez:
   `git -c user.name=Tez -c user.email=marytessjoseph@users.noreply.github.com commit -m "..."`
   and push with `git -c push.negotiate=true push`.
4. Tell Tez what changed in a few plain sentences, and what she should check on her phone.

## Supabase
URL and public key are in `config.js`. The project is on Supabase's free plan. Tables: `feedback`, `admins`, `ratings`, `help_requests` (forgot-password requests, admins only; the admin RPC `admin_set_password` resets a player's password). Admin page data comes from the function `admin_overview()` (admins only). In the app, `window.GS_ISADMIN` = really an admin; `window.GS_ADMIN` = admin tools showing, which needs the Settings switch "Admin view" (`gs-admview`, off by default). Gate any new admin-only feature on `GS_ADMIN`. New tables or rules need SQL that Tez runs; give it to her as one block to paste, and remember new tables need `grant` lines for `anon` and `authenticated`.
