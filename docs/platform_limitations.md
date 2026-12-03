# Platform limitations

This document is intentionally explicit. The application implements monitoring
and deterrents; it does not claim impossible guarantees.

## Build hosts

| Target | Can be built on this Linux workstation? | Requirements |
|---|---|---|
| Android | Yes | Android SDK 36, JDK, Gradle (verified) |
| iOS | No | macOS, Xcode, CocoaPods |
| Windows | No | Windows 10/11, Visual Studio 2022 with Desktop C++ workload, WebView2 SDK/NuGet access at build time |

The iOS and Windows platform folders are generated. Their binaries must be
produced and smoke-tested on the matching host before release.

## WebView runtimes

- **Windows:** requires the Microsoft Edge WebView2 Runtime. It ships with
  Windows 11 and current Windows 10. The app can detect a missing runtime and
  show guidance, but it cannot install it offline.
- **Android:** WebView is normally provided by the system/Play Store. Extremely
  old or modified devices may have a missing/outdated WebView.
- **iOS:** WKWebView is part of the OS.

## Clipboard restrictions

Copy, paste, cut, drag-and-drop, and select-all are intercepted in the editor.
This is a deterrent, not a security boundary:

- OS-level clipboard tools and clipboard history can bypass it.
- Android's text-selection action mode may still show Paste; some input methods
  insert text without a DOM `paste` event.
- iOS long-press editing menus cannot be completely removed from a normal
  WKWebView.
- External devices, screenshots, and cameras are out of scope.

## Exam mode / lifecycle

- An ordinary Flutter app cannot kiosk-lock a personally owned phone.
- Android may report `paused` for incoming calls, system overlays, or
  permission dialogs. These are logged for teacher review; the app does not
  automatically label them as cheating.
- Desktop lifecycle signals are best-effort and differ per OS.
- The control is a local teacher decision using saved interruption history.
- No remote or cloud approval exists.

## Preview isolation

Student HTML is sanitised and rendered inside a sandboxed iframe with:

- no Flutter JavaScript bridge
- no student JavaScript execution
- no external resource loading (CSP + resource interception)
- navigation cancellation
- data URLs only for images/fonts/media

Computed-style evaluation is used instead of pixel-perfect geometry because
rendering differs across platforms. If a future challenge needs geometry
checks, tolerant rectangles can be added.

## PIN and local data

- The teacher PIN is stored as a salted PBKDF2-HMAC-SHA256 hash. It is not
  plaintext.
- A 6+ digit PIN is required. PBKDF2 slows offline guessing but cannot make a
  short numeric PIN equivalent to a strong password. A determined attacker with
  file-system access to an unlocked device can extract and attack the database.
- The SQLite database is not encrypted. It lives in app-private storage and
  Android backup is disabled; OS device security remains the real boundary.
- "Reset app data" or reinstalling the app destroys local data. There is no
  cloud backup or recovery service.

## Network

Runtime networking is blocked by design, but the strongest guarantee is
architectural: no network clients, APIs, or remote assets exist. The preview
WebView additionally enforces CSP and request interception.
