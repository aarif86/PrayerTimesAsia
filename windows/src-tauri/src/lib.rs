//! Prayer Times Asia for Windows.
//!
//! The app itself is the web app in `web/`, shown in a window. This small shell
//! adds the three things a web page cannot do on its own:
//!  * a tray icon by the clock that shows the next prayer and the time left,
//!  * opening when the PC starts (quietly, straight to the tray),
//!  * prayer alerts that arrive on time with the window closed.
//!
//! The page decides what to alert and when (it knows the times, the settings
//! and the chosen azan) and hands the next couple of days of alerts to this
//! shell. The shell keeps the clock, shows the notification itself, and tells
//! the page to play the azan or alarm sound, which works while the window is
//! hidden because the page is still running.

mod login;

use serde::{Deserialize, Serialize};
use serde_json::json;
use std::{
    collections::HashSet,
    fs,
    path::PathBuf,
    sync::Mutex,
    thread,
    time::{Duration, SystemTime, UNIX_EPOCH},
};
use tauri::{
    menu::{Menu, MenuItem, PredefinedMenuItem},
    tray::{MouseButton, MouseButtonState, TrayIconBuilder, TrayIconEvent},
    AppHandle, Emitter, Manager, WindowEvent,
};
use tauri_plugin_notification::NotificationExt;

/// An alert is shown if it is due within this long ago (a PC that woke from sleep just after the time).
const LATE_LIMIT_MS: f64 = 120_000.0;

#[derive(Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
struct Alert {
    id: String,
    title: String,
    body: String,
    /// When it is due, in milliseconds since 1970.
    at: f64,
    silent: bool,
    /// What the page plays when it is due: "azan", "alarm" or "none".
    sound: String,
    /// Fajr, so the page can pick the Fajr azan.
    fajr: bool,
}

#[derive(Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
struct Settings {
    start_on_login: bool,
    keep_running: bool,
}

impl Default for Settings {
    fn default() -> Self {
        Settings { start_on_login: false, keep_running: true }
    }
}

#[derive(Default)]
struct Shared {
    alerts: Mutex<Vec<Alert>>,
    fired: Mutex<HashSet<String>>,
    settings: Mutex<Settings>,
}

fn now_ms() -> f64 {
    SystemTime::now().duration_since(UNIX_EPOCH).map(|d| d.as_millis() as f64).unwrap_or(0.0)
}

fn settings_path(app: &AppHandle) -> Option<PathBuf> {
    app.path().app_config_dir().ok().map(|d| d.join("desktop.json"))
}

fn load_settings(app: &AppHandle) -> Settings {
    settings_path(app)
        .and_then(|p| fs::read_to_string(p).ok())
        .and_then(|s| serde_json::from_str(&s).ok())
        .unwrap_or_default()
}

fn save_settings(app: &AppHandle, s: &Settings) {
    if let Some(p) = settings_path(app) {
        if let Some(dir) = p.parent() {
            let _ = fs::create_dir_all(dir);
        }
        if let Ok(text) = serde_json::to_string(s) {
            let _ = fs::write(p, text);
        }
    }
}

fn show_main(app: &AppHandle) {
    if let Some(w) = app.get_webview_window("main") {
        let _ = w.show();
        let _ = w.unminimize();
        let _ = w.set_focus();
    }
}

fn notify_now(app: &AppHandle, title: &str, body: &str, silent: bool) -> bool {
    let mut b = app.notification().builder().title(title).body(body);
    if silent {
        b = b.silent();
    }
    b.show().is_ok()
}

// ---------- commands the page can call ----------

#[tauri::command]
fn get_settings(app: AppHandle, state: tauri::State<Shared>) -> Settings {
    let mut s = state.settings.lock().unwrap().clone();
    // The PC is the truth about opening at start, not our saved copy.
    s.start_on_login = login::is_enabled(&app);
    s
}

#[tauri::command]
fn set_start_on_login(app: AppHandle, state: tauri::State<Shared>, on: bool) -> bool {
    let result = login::set(&app, on);
    let mut s = state.settings.lock().unwrap();
    s.start_on_login = result;
    save_settings(&app, &s);
    result
}

#[tauri::command]
fn set_keep_running(app: AppHandle, state: tauri::State<Shared>, on: bool) -> bool {
    let mut s = state.settings.lock().unwrap();
    s.keep_running = on;
    save_settings(&app, &s);
    on
}

#[tauri::command]
fn set_alerts(state: tauri::State<Shared>, alerts: Vec<Alert>) {
    *state.alerts.lock().unwrap() = alerts;
}

#[tauri::command]
fn notify(app: AppHandle, title: String, body: String, silent: bool) -> bool {
    notify_now(&app, &title, &body, silent)
}

#[tauri::command]
fn set_tray(app: AppHandle, tooltip: String, next: String, open: String, quit: String) {
    let Some(tray) = app.tray_by_id("main") else { return };
    let _ = tray.set_tooltip(Some(tooltip));
    if let Ok(menu) = build_menu(&app, &next, &open, &quit) {
        let _ = tray.set_menu(Some(menu));
    }
}

fn build_menu(app: &AppHandle, next: &str, open: &str, quit: &str) -> tauri::Result<Menu<tauri::Wry>> {
    let next = MenuItem::with_id(app, "next", next, false, None::<&str>)?;
    let sep = PredefinedMenuItem::separator(app)?;
    let open = MenuItem::with_id(app, "open", open, true, None::<&str>)?;
    let quit = MenuItem::with_id(app, "quit", quit, true, None::<&str>)?;
    Menu::with_items(app, &[&next, &sep, &open, &quit])
}

// ---------- the clock that fires alerts ----------

fn run_clock(app: AppHandle) {
    thread::spawn(move || loop {
        thread::sleep(Duration::from_secs(1));
        let state = app.state::<Shared>();
        let now = now_ms();
        let due: Vec<Alert> = {
            let alerts = state.alerts.lock().unwrap();
            let fired = state.fired.lock().unwrap();
            alerts
                .iter()
                .filter(|a| a.at <= now && now - a.at < LATE_LIMIT_MS && !fired.contains(&a.id))
                .cloned()
                .collect()
        };
        for a in due {
            state.fired.lock().unwrap().insert(a.id.clone());
            notify_now(&app, &a.title, &a.body, a.silent);
            let _ = app.emit("ptasia-alert", json!({ "id": a.id, "sound": a.sound, "fajr": a.fajr }));
        }
        // Forget old ones so the list never grows.
        let mut fired = state.fired.lock().unwrap();
        if fired.len() > 500 {
            fired.clear();
        }
    });
}

pub fn run() {
    tauri::Builder::default()
        // Opening it a second time brings the first one forward instead of starting another.
        .plugin(tauri_plugin_single_instance::init(|app, _args, _cwd| show_main(app)))
        .plugin(tauri_plugin_notification::init())
        .plugin(tauri_plugin_opener::init())
        .plugin(login::plugin())
        .manage(Shared::default())
        .invoke_handler(tauri::generate_handler![
            get_settings,
            set_start_on_login,
            set_keep_running,
            set_alerts,
            notify,
            set_tray
        ])
        .on_window_event(|window, event| {
            // Closing the window keeps the app running by the clock, so alerts still arrive.
            if let WindowEvent::CloseRequested { api, .. } = event {
                let app = window.app_handle();
                let keep = app.state::<Shared>().settings.lock().unwrap().keep_running;
                if keep {
                    api.prevent_close();
                    let _ = window.hide();
                    let _ = app.emit("ptasia-hidden", ());
                }
            }
        })
        .setup(|app| {
            let handle = app.handle().clone();
            *app.state::<Shared>().settings.lock().unwrap() = load_settings(&handle);

            let menu = build_menu(&handle, "Prayer Times Asia", "Open Prayer Times Asia", "Quit")?;
            let mut tray = TrayIconBuilder::with_id("main")
                .tooltip("Prayer Times Asia")
                .menu(&menu)
                .show_menu_on_left_click(false)
                .on_menu_event(|app, event| match event.id.as_ref() {
                    "open" => show_main(app),
                    "quit" => app.exit(0),
                    _ => {}
                })
                .on_tray_icon_event(|tray, event| {
                    if let TrayIconEvent::Click { button: MouseButton::Left, button_state: MouseButtonState::Up, .. } = event {
                        show_main(tray.app_handle());
                    }
                });
            if let Some(icon) = app.default_window_icon() {
                tray = tray.icon(icon.clone());
            }
            tray.build(app)?;

            // Opened by "open when this PC starts": go straight to the tray, no window.
            let quiet = std::env::args().any(|a| a == "--minimized") || login::started_at_login();
            if !quiet {
                show_main(&handle);
            }
            run_clock(handle);
            Ok(())
        })
        .run(tauri::generate_context!())
        .expect("error while running Prayer Times Asia");
}
