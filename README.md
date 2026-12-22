# Game Space

An installable web app (PWA). It runs in any browser, and on Android or iPhone you can add it to the home screen, where it opens full screen like an app.

## What works
- Sign in once for all games: email or username + password, phone number (text code), Google, or Continue as guest. Guests can turn their guest progress into an account later.
- Progress saves automatically per game. Reopen a game on any device you're signed in on and tap **Continue**.
- Five ways to play every game:
  - **Play with bot**
  - **Play in a room**: makes a code and a link; send it on WhatsApp or Messages and friends join from their own phones
  - **Play online**: matched with anyone looking for the same game
  - **Pass the phone**: everyone on one device
  - **Main screen + phones**: a laptop, TV or tablet shows the board; friends scan the QR code or open the link to play from their phones
- Rooms: the host can pass host to anyone (in the lobby or mid-game), and must pick a new host when leaving. If the host's connection drops, the earliest-joined player takes over automatically. Anyone who leaves mid-game has their turns played by the bot.
- Online matchmaking for Ludo and Tile Palace can be 2, 3 or 4 players.
- Every move waits for a ✓ Done tap, so players can try options before ending their turn.
- Games: Ludo, Tile Palace (Azul), Wild Trails of PNW (Cascadia), Wonders of the World (7 Wonders), Castle Roads (Carcassonne), Phase 10, Word Spies (Codenames) and Doodle (Pictionary) — all playable, each with Easy / Medium / Hard / Pro levels, rules and a turn-by-turn guide.

Bot and Pass the phone work with no setup. Sign-in, saving to the cloud and all online modes need Supabase (free), set up once:

## 1. Supabase setup (about 10 minutes)
1. Go to supabase.com, sign in, and click **New project**.
2. **SQL Editor** → New query → paste everything in `supabase-setup.sql` → **Run**.
3. **Project Settings → API**: copy the **Project URL** and the **anon public** key into `config.js`.
4. **Authentication → Sign In / Providers**:
   - **Email**: keep it on. Turn **Confirm email** OFF if you want username accounts (usernames have no inbox to confirm from).
   - **Anonymous sign-ins**: turn ON (this is "Continue as guest").
   - **Google** (optional): turn on and paste a Google OAuth client ID and secret. Supabase's Google guide walks you through making them in Google Cloud.
   - **Phone** (optional): needs a text-message provider such as Twilio, which charges per text.
5. **Authentication → URL Configuration**: set **Site URL** to the web address where you host the app.

## 2. Put it online
Upload this whole folder to a free static host (Netlify, Vercel, Cloudflare Pages or GitHub Pages). It must be served over https.

## 3. Install on a phone
- iPhone (Safari): Share → Add to Home Screen
- Android (Chrome): ⋮ menu → Install app

## Later: App Store / Google Play
Wrap this same folder with Capacitor (`npx cap init`, `npx cap add android`, `npx cap add ios`). Needs a Google Play developer account ($25 once) and an Apple developer account ($99/year). Google sign-in inside the store apps needs an extra redirect setting; ask Claude when you get there.

## Files
- `index.html`: the whole app
- `config.js`: your Supabase settings
- `supabase-setup.sql`: creates the table for saved games
- `manifest.webmanifest`, `sw.js`, `icons/`: installing and offline support
- `vendor/`: bundled libraries (Supabase client, QR codes)
