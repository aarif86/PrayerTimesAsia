# Prayer Times Asia for Windows

The web app (`web/`) inside a small Windows program. The program is a Tauri shell, which
shows the app in the Microsoft Edge WebView2 window that Windows already has, so the
download is a few megabytes rather than a hundred. It adds what a web page cannot do:

- a tray icon by the clock with the next prayer and the time left (hover for the tooltip)
- opening when the PC starts (off until switched on in Settings, then starts quietly in the tray)
- alerts and azan on time with the window closed (closing the window keeps it running by the clock)

Why Tauri and not Electron or a plain WebView2 window: Electron carries its own copy of
Chrome (about 100 MB). A plain WebView2 window needs us to write the tray and the
background timer in C#. Tauri gives both in about 250 lines of Rust.

## How it fits together

- `web/src/services/desktop.ts` is the only web code that knows about the shell. Everything
  in it does nothing in a normal browser, so the website and the installed web app are unchanged.
- The page works out the alerts (it knows the times, the settings and the chosen azan) and hands
  the next two days to the shell with `set_alerts`. The shell keeps the clock, shows the
  notification itself and tells the page to play the azan or alarm. The page keeps running while
  the window is hidden, so the sound works with the window closed.
- `src-tauri/src/lib.rs` is the shell. `src-tauri/src/login.rs` is opening at start, done two ways:
  the Store package uses a startup task declared in `msix/AppxManifest.xml` (a Run key would be
  thrown away inside a Store package), and the plain installer uses the usual Run key.
- Settings gets an "On this PC" group (open at start, keep running, What's new), only inside the app.

## Build on Windows

    cd web && BASE_PATH=./ npm ci && npm run build      (the app, links relative)
    cd windows && npm ci && npx tauri build             (installer in src-tauri/target/release/bundle/nsis)
    python tools/make_msix.py                           (unsigned Store package in dist/)

The `Windows app` workflow does all of this on every pull request, opens the app once, takes a
picture, and keeps the installer and the Store package as downloads on the run.

## Microsoft Store

The Store signs the package itself, so no certificate is needed. Set these repository variables
once the app name is reserved in Partner Center (Product management, Product identity):
`MSSTORE_IDENTITY_NAME`, `MSSTORE_PUBLISHER`, `MSSTORE_PUBLISHER_DISPLAY`. Listing text is in
`docs/store-listings/windows-en.md`. Steps and the real PC checklist are in `docs/windows-app.md`.
