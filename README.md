# OXO — Tic Tac Toe

A Flutter Tic-Tac-Toe app featuring **Classic 3×3**, **3-Piece FIFO**, **3-Piece Relocate**, and **Ultimate 9×9** game modes for **Local Multiplayer**, **VS Bot** (Casual, Balanced, and Unbeatable AI), and **Online PvP** (6-character pair-up room keys & shareable invite links), with persistent browser scoreboards.

## Online PvP (Pair-Up Room Key & Invite Link)

- **Create Room**: Select **Online PvP** on the main menu, pick any game mode (*Classic 3×3*, *3-Piece FIFO*, *3-Piece Relocate*, or *Ultimate 9×9*), and share the generated **6-character room key** or click **Invite Link** to copy a direct `?room=XXXXXX` URL.
- **Join Room**: Open the shared `?room=XXXXXX` link directly in any browser or switch to the **Join with Key** tab and enter the 6-character code.
- **Zero-Backend P2P Architecture**: Uses browser-to-browser WebRTC DataChannels (with `BroadcastChannel` local-tab fallback), working out-of-the-box on static Vercel deployments with no external database setup required.

## Local Development

```bash
flutter pub get
flutter test
flutter build web --release
```

## Deploying to Vercel

This repository includes `vercel.json` and `.vercelignore` configured for Flutter Web:

1. Push the repository to GitHub/GitLab/Bitbucket and import it into Vercel (or run `vercel --prod` with the Vercel CLI).
2. During deployment, Vercel runs the configured `buildCommand` to shallow-clone the Flutter `stable` SDK into `/tmp/flutter` and build the release web bundle into `build/web`.
3. Client-side routes and `?room=XXXXXX` invite links rewrite to `/index.html` to prevent 404 errors on refresh, while bootstrap/manifest files revalidate on each deploy and compiled assets/CanvasKit resources are cached.
4. Keep **Framework Preset** set to **Other** in Vercel project settings so `vercel.json` controls the build and output directory directly.
