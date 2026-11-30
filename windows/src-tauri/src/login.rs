//! Opening when the PC starts.
//!
//! Two ways, because the app comes two ways:
//!  * installed from the Microsoft Store (packaged): Windows only allows a
//!    "startup task" declared in the package, switched on through the
//!    StartupTask API. A normal Run key would be thrown away.
//!  * installed from the plain installer (not packaged): the usual Run key,
//!    through the autostart plugin, started with `--minimized`.

use tauri::{plugin::TauriPlugin, AppHandle, Wry};
use tauri_plugin_autostart::{MacosLauncher, ManagerExt};

/// Must match the TaskId in the package manifest (windows/msix/AppxManifest.xml).
#[cfg(windows)]
const TASK_ID: &str = "PrayerTimesAsiaStartup";

pub fn plugin() -> TauriPlugin<Wry> {
    tauri_plugin_autostart::init(MacosLauncher::LaunchAgent, Some(vec!["--minimized"]))
}

#[cfg(windows)]
fn packaged() -> bool {
    use windows::Win32::{Foundation::APPMODEL_ERROR_NO_PACKAGE, Storage::Packaging::Appx::GetCurrentPackageFullName};
    let mut len = 0u32;
    let rc = unsafe { GetCurrentPackageFullName(&mut len, None) };
    rc != APPMODEL_ERROR_NO_PACKAGE
}

#[cfg(not(windows))]
fn packaged() -> bool {
    false
}

/// Reads (and when `change` is given, sets) the package's startup task. None when it cannot be reached.
#[cfg(windows)]
fn startup_task(change: Option<bool>) -> Option<bool> {
    use windows::{
        core::HSTRING,
        ApplicationModel::{StartupTask, StartupTaskState},
    };
    let task = StartupTask::GetAsync(&HSTRING::from(TASK_ID)).ok()?.get().ok()?;
    if let Some(on) = change {
        if on {
            task.RequestEnableAsync().ok()?.get().ok()?;
        } else {
            task.Disable().ok()?;
        }
    }
    let state = task.State().ok()?;
    Some(state == StartupTaskState::Enabled || state == StartupTaskState::EnabledByPolicy)
}

#[cfg(not(windows))]
fn startup_task(_change: Option<bool>) -> Option<bool> {
    None
}

pub fn is_enabled(app: &AppHandle) -> bool {
    if packaged() {
        return startup_task(None).unwrap_or(false);
    }
    app.autolaunch().is_enabled().unwrap_or(false)
}

/// Switches it on or off and returns what the PC says afterwards.
pub fn set(app: &AppHandle, on: bool) -> bool {
    if packaged() {
        return startup_task(Some(on)).unwrap_or(false);
    }
    let manager = app.autolaunch();
    let _ = if on { manager.enable() } else { manager.disable() };
    manager.is_enabled().unwrap_or(false)
}

/// True when Windows started the Store package at sign in (the startup task), so it should stay in the tray.
#[cfg(windows)]
pub fn started_at_login() -> bool {
    use windows::ApplicationModel::{Activation::ActivationKind, AppInstance};
    if !packaged() {
        return false;
    }
    AppInstance::GetActivatedEventArgs()
        .ok()
        .and_then(|a| a.Kind().ok())
        .map(|k| k == ActivationKind::StartupTask)
        .unwrap_or(false)
}

#[cfg(not(windows))]
pub fn started_at_login() -> bool {
    false
}
