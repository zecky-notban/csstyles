# Deploying the PWA to Netlify

The web build is a Progressive Web App: students open a link once in Safari and
**Add to Home Screen**. It then runs full-screen, works offline, and keeps their
progress on the device.

## 1. Build

```bash
flutter clean
flutter pub get
flutter build web --release --no-web-resources-cdn
```

The output is in `build/web/` and already includes everything the PWA needs:

| File | Purpose |
|------|---------|
| `sw.js` | Our service worker (offline caching) |
| `manifest.json` + `icons/` | Installable app icon & name |
| `sqlite3.wasm` + `drift_worker.js` | Persistent in-browser database |
| `_redirects` | SPA fallback (refreshing a route works) |
| `_headers` | Correct `application/wasm` MIME type |
| `canvaskit/` | Bundled renderer (so it works offline) |

> ⚠️ **`sqlite3.wasm` and `drift_worker.js` must come from the *same* drift
> release.** They are a matched pair. Mixing a `sqlite3.wasm` from a different
> release causes a WASM import error such as
> `import function dart:dispatch_trace must be callable`. To refresh them,
> download both from `https://github.com/simolus3/drift/releases` for the
> drift version in `pubspec.lock` (currently `drift-2.35.3`).

## 2. Deploy (drag & drop, no Git needed)

1. Go to <https://app.netlify.com/drop>.
2. Drag the **`build/web`** folder onto the page.
3. Netlify gives you a URL like `https://<name>.netlify.app`.
4. (Optional) Site settings → *Change site name* to get a nicer URL, or add a
   custom domain.

## 3. Share with students

Send them the URL. On iPhone: **Safari → Share → Add to Home Screen**. On
Android Chrome: **⋮ → Add to Home screen**.

## Updating the app

Change the code, rebuild, and drag the new `build/web` folder onto the same
Netlify site (or connect a Git repo for auto-deploys). Students get the new
version the next time they open it while online.

## Notes

- **HTTPS is required** for service workers and the WASM database — Netlify
  provides it automatically.
- Progress is stored in the browser (OPFS, with an IndexedDB fallback).
- The **teacher PIN is fixed** in `lib/core/constants/app_constants.dart`
  (`AppConstants.teacherPin`, currently `731905`) so it never has to be set up
  per device. Change that value and rebuild to rotate it.
- If you ever need to force a fresh cache, bump the `CACHE` version string at
  the top of `web/sw.js`.
