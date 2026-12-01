/**
 * The bridge to the Windows app. The Windows app is this same web app inside a
 * small shell (Tauri, the Edge engine that Windows already has). The shell adds
 * what a web page cannot do: a tray icon by the clock, opening when the PC
 * starts, and alerts that still arrive when the window is closed.
 *
 * Everything here does nothing in a normal browser, so the website and the
 * installed web app are untouched.
 */
import { store } from './store'
import { azanUrl, playAzan } from './azan'
import { playAlarm } from './alarmSound'
import { tr } from '../core/appWords'

interface TauriGlobal {
  core: { invoke: <T = unknown>(cmd: string, args?: Record<string, unknown>) => Promise<T> }
  event: { listen: (name: string, cb: (e: { payload: unknown }) => void) => Promise<() => void> }
}

const tauri = (): TauriGlobal | undefined => (typeof window === 'undefined' ? undefined : (window as unknown as { __TAURI__?: TauriGlobal }).__TAURI__)

/** True only inside the Windows app. */
export const isDesktopApp = (): boolean => !!tauri()?.core

async function call<T>(cmd: string, args?: Record<string, unknown>): Promise<T | undefined> {
  try { return await tauri()?.core.invoke<T>(cmd, args) } catch { return undefined }
}

export interface DesktopSettings { startOnLogin: boolean; keepRunning: boolean }

export const getDesktopSettings = (): Promise<DesktopSettings | undefined> => call<DesktopSettings>('get_settings')
export const setStartOnLogin = (on: boolean): Promise<boolean | undefined> => call<boolean>('set_start_on_login', { on })
export const setKeepRunning = (on: boolean): Promise<boolean | undefined> => call<boolean>('set_keep_running', { on })

/** A notification from the Windows shell, so it shows even when the window is closed. */
export async function desktopNotify(title: string, body: string, silent: boolean): Promise<boolean> {
  return (await call<boolean>('notify', { title, body, silent })) === true
}

/** What a due alert asks the page to play. The shell shows the notification itself. */
export interface DueAlert { id: string; sound: 'azan' | 'alarm' | 'none'; fajr: boolean }

export interface AlertForShell { id: string; title: string; body: string; at: number; silent: boolean; sound: 'azan' | 'alarm' | 'none'; fajr: boolean }

/** Hands the next couple of days of alerts to the shell, which keeps time even when the window is closed. */
export function syncAlerts(alerts: AlertForShell[]): void {
  void call('set_alerts', { alerts })
}

/** "5h 42m", "42m", "under a minute". */
export function shortLeft(ms: number): string {
  const m = Math.max(0, Math.ceil(ms / 60_000))
  if (m < 1) return '1m'
  const h = Math.floor(m / 60)
  return h ? `${h}h ${String(m % 60).padStart(2, '0')}m` : `${m}m`
}

/** The tray tooltip and menu: the next prayer and how long is left. */
export function syncTray(): void {
  const now = store.now()
  const next = store.next(now)
  const name = next ? store.name(next.prayer, next.time) : ''
  const line = next ? tr('desktop.trayNext', { name, time: shortLeft(next.time - now) }) : tr('desktop.trayNone')
  void call('set_tray', { tooltip: `${line}`, next: line, open: tr('desktop.trayOpen'), quit: tr('desktop.trayQuit') })
}

let started = false

/** Called once when the app opens: plays the azan or alarm when the shell says an alert is due, and keeps the tray current. */
export function startDesktop(): void {
  const t = tauri()
  if (!t || started) return
  started = true
  // Inside the app there is no website around it, so the "back to prayertimes.asia" pill is hidden.
  document.documentElement.dataset.desktop = '1'
  void t.event.listen('ptasia-alert', (e) => {
    const a = e.payload as DueAlert
    if (a.sound === 'alarm') playAlarm(store.prefs.alarmSound)
    else if (a.sound === 'azan') playAzan(azanUrl(store.prefs.azanVoice, store.prefs.azanFull, a.fajr))
  })
  // The window was closed but the app keeps running by the clock: say so once.
  void t.event.listen('ptasia-hidden', () => {
    let told = false
    try { told = localStorage.getItem('ptasia.desktop.toldHidden') === '1'; localStorage.setItem('ptasia.desktop.toldHidden', '1') } catch { /* fine */ }
    if (!told) void desktopNotify(tr('desktop.stillRunningTitle'), tr('desktop.stillRunningBody'), true)
  })
  syncTray()
  setInterval(syncTray, 30_000)
}
