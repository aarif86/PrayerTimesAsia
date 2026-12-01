/**
 * Device details a person can choose to send with a note, so the team can find a problem faster.
 * Only plain facts about the app and the device. Never a name, an email, an exact location or an
 * advertising ID. The same lines are shown to the person before anything is sent.
 */
export interface DeviceInput {
  version: string
  ua: string
  language: string
  screen: string
  /** 'granted', 'denied', 'default' or undefined when the browser has no notifications. */
  alerts?: string
  look: string
  theme: string
  largeText: boolean
  countryCode?: string | null
  city?: string | null
  desktopApp: boolean
  installed: boolean
  lastProblem?: string | null
  /** More plain lines about how alerts, times and the place are set up. */
  more?: DetailLine[]
}

export interface DetailLine { key: string; label: string; value: string }

export function osName(ua: string): string {
  let m: RegExpMatchArray | null
  if (/Windows/.test(ua)) return 'Windows'
  if (/Android/.test(ua)) { m = ua.match(/Android ([\d.]+)/); return `Android${m ? ' ' + m[1] : ''}` }
  if (/iPhone|iPad|iPod/.test(ua)) { m = ua.match(/OS (\d+)[_.](\d+)/); return `iOS${m ? ` ${m[1]}.${m[2]}` : ''}` }
  if (/Mac OS X/.test(ua)) return 'macOS'
  if (/Linux/.test(ua)) return 'Linux'
  return 'Unknown'
}

export function browserName(ua: string): string {
  const pick = (re: RegExp, name: string) => { const m = ua.match(re); return `${name}${m ? ' ' + m[1] : ''}` }
  if (/Edg\//.test(ua)) return pick(/Edg\/(\d+)/, 'Edge')
  if (/Firefox\//.test(ua)) return pick(/Firefox\/(\d+)/, 'Firefox')
  if (/Chrome\//.test(ua)) return pick(/Chrome\/(\d+)/, 'Chrome')
  if (/Safari\//.test(ua)) return pick(/Version\/(\d+)/, 'Safari')
  return 'Unknown'
}

/** The lines shown and sent. Exported for tests. */
export function deviceLines(i: DeviceInput): DetailLine[] {
  const out: DetailLine[] = [
    { key: 'device_product', label: 'Product', value: i.desktopApp ? 'Windows app' : i.installed ? 'Web app (installed)' : 'Web app' },
    { key: 'device_version', label: 'Version', value: i.version },
    { key: 'device_system', label: 'System', value: osName(i.ua) },
    { key: 'device_browser', label: 'Browser', value: browserName(i.ua) },
    { key: 'device_language', label: 'Language', value: i.language },
    { key: 'device_look', label: 'Look', value: `${i.look}, ${i.theme}` },
    { key: 'device_text_size', label: 'Text size', value: i.largeText ? 'Large' : 'Normal' },
    { key: 'device_screen', label: 'Screen', value: i.screen },
  ]
  if (i.alerts) out.push({ key: 'device_alerts', label: 'Alerts allowed', value: i.alerts === 'granted' ? 'Yes' : i.alerts === 'denied' ? 'No' : 'Not asked' })
  if (i.countryCode) out.push({ key: 'device_country', label: 'Country', value: i.countryCode.toUpperCase() })
  if (i.city) out.push({ key: 'device_city', label: 'City', value: i.city })
  if (i.more) out.push(...i.more)
  if (i.lastProblem) out.push({ key: 'device_last_problem', label: 'Last problem', value: i.lastProblem })
  return out
}

/** The lines as plain text, added to the note itself so they are there even without the form fields. */
export function deviceText(lines: DetailLine[]): string {
  return ['Device details', ...lines.map((l) => `${l.label}: ${l.value}`)].join('\n')
}

// The last error this page hit, kept only on this device and shown before anything is sent.
const LAST_KEY = 'pta.lastProblem'

/** Remembers the last error (message, file and line only) on this device. No personal data. */
export function rememberProblems(): void {
  const save = (msg: string) => {
    try {
      const d = new Date()
      localStorage.setItem(LAST_KEY, `${msg.replace(/[\r\n]+/g, ' ').slice(0, 160)} on ${d.getDate()} ${d.toLocaleString('en', { month: 'short' })}, ${d.toLocaleTimeString('en', { hour: 'numeric', minute: '2-digit' })}`)
    } catch { /* storage can be blocked */ }
  }
  window.addEventListener('error', (e) => save(`${e.message || 'Error'}${e.filename ? ` (${e.filename.split('/').pop()}:${e.lineno})` : ''}`))
  window.addEventListener('unhandledrejection', (e) => save(`Unhandled ${String((e.reason && (e.reason.message ?? e.reason)) || 'promise error')}`))
}

export function lastProblem(): string | null {
  try { return localStorage.getItem(LAST_KEY) } catch { return null }
}
