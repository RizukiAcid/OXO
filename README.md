# OXO — Tic Tac Toe

A Flutter Tic-Tac-Toe app featuring **Classic 3×3**, **3-Piece FIFO**, **3-Piece Relocate**, and **Ultimate 9×9** game modes for **Local Multiplayer** and **VS Bot** (Casual, Balanced, and Unbeatable AI), with persistent browser scoreboards.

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
3. Client-side routes rewrite to `/index.html` to prevent 404 errors on refresh, while bootstrap/manifest files revalidate on each deploy and compiled assets/CanvasKit resources are cached.
4. Keep **Framework Preset** set to **Other** in Vercel project settings so `vercel.json` controls the build and output directory directly.
