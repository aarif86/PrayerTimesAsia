import en from '../../../data/app-words/en.json'
import ms from '../../../data/app-words/ms.json'
import id from '../../../data/app-words/id.json'
import type { Lang3 } from './ramadanContent'

/**
 * Every word on the app's screens, from the shared list in data/app-words (the
 * same list the iPhone and Android apps use). English, Malay and Indonesian have
 * been read by people who speak them; Arabic, Urdu, Bangla, Turkish and French
 * are machine drafts until a native speaker reads them.
 * Lines only the phone apps show start with `phone.` or `widget.`.
 */
export type AppWordKey = Exclude<keyof typeof en, `${string}_one`>
export type AppWordArgs = Record<string, string | number>

/** The languages the app's own words come in. */
export type AppLang = 'en' | 'ms' | 'jawi' | 'id' | 'ar' | 'ur' | 'bn' | 'tr' | 'fr'
export const APP_LANGS: readonly AppLang[] = ['en', 'ms', 'jawi', 'id', 'ar', 'ur', 'bn', 'tr', 'fr']

// English, Malay and Indonesian ship with the page. The other lists are fetched only when someone
// picks one (or their browser asks for it), so English visitors do not download them. Until a list
// arrives its lines show in English.
const WORDS: Partial<Record<AppLang, Record<string, string>>> = { en, ms, id }
const LATER: Partial<Record<AppLang, () => Promise<{ default: Record<string, string> }>>> = {
  // Jawi is a draft list of some lines only, every other line is Malay until a Jawi reader has checked more.
  jawi: () => import('../../../data/app-words-jawi/jawi.json').then((m) => ({ default: { ...ms, ...m.default } })),
  ar: () => import('../../../data/app-words/ar.json'),
  ur: () => import('../../../data/app-words/ur.json'),
  bn: () => import('../../../data/app-words/bn.json'),
  tr: () => import('../../../data/app-words/tr.json'),
  fr: () => import('../../../data/app-words/fr.json'),
}
const loading = new Map<AppLang, Promise<void>>()

/** Fetches a language's words if they are not in the page yet. Resolves when they can be used. */
export function loadAppWords(lang: AppLang): Promise<void> {
  if (WORDS[lang]) return Promise.resolve()
  let p = loading.get(lang)
  if (!p) {
    p = LATER[lang]!().then((m) => { WORDS[lang] = m.default; whenLoaded?.() }, () => { loading.delete(lang) })
    loading.set(lang, p)
  }
  return p
}

let whenLoaded: (() => void) | null = null
/** The store's redraw, run when a fetched word list arrives. */
export function onAppWordsLoaded(fn: () => void): void { whenLoaded = fn }

/** Locale for dates and numbers in each app language (Latin digits everywhere, like the times). */
export const APP_LOCALE: Record<AppLang, string> = {
  en: 'en-GB', ms: 'ms-MY', jawi: 'ms-MY', id: 'id-ID', ar: 'ar-u-nu-latn', ur: 'ur-PK-u-nu-latn', bn: 'bn-BD-u-nu-latn', tr: 'tr-TR', fr: 'fr-FR',
}

/** The language for the longer content that is only in English, Malay and Indonesian so far (Ramadan page, hadith, alert lines, guide). */
export function contentLang(lang: AppLang): Lang3 { return lang === 'ms' || lang === 'id' ? lang : lang === 'jawi' ? 'ms' : 'en' }

/** Arabic, Urdu and Jawi read right to left, so the page is mirrored. */
export function isRightToLeft(lang: AppLang): boolean { return lang === 'ar' || lang === 'ur' || lang === 'jawi' }

/** The line for this key in this language, with its {holes} filled in. `n` of exactly 1 uses the `_one` line when there is one. */
export function appWord(lang: AppLang, key: AppWordKey, args: AppWordArgs = {}): string {
  const words = WORDS[lang] ?? (void loadAppWords(lang), lang === 'jawi' ? WORDS.ms! : WORDS.en!)
  const line = (args.n === 1 && words[`${key}_one`]) || words[key] || WORDS.en![key] || key
  return line.replace(/\{([a-z]+)\}/g, (all, name: string) => (name in args ? String(args[name]) : all))
}

/**
 * The app language from the browser's languages, in order: the first one the
 * app has words in wins. Anything else gives English.
 * (From the device only, never from where you are.)
 */
export function appLangFromLocales(locales: readonly string[]): AppLang {
  for (const raw of locales) {
    if (/^ms[-_]arab/i.test(raw)) return 'jawi'
    const two = raw.toLowerCase().split(/[-_]/)[0]
    const lang = two === 'in' ? 'id' : two
    if ((APP_LANGS as readonly string[]).includes(lang)) return lang as AppLang
  }
  return 'en'
}

/**
 * The language of the app's words: the pick in Settings, else the browser's language. The prayer
 * names setting is never part of it, so Subuh and Zohor can sit on an English Ramadan page.
 */
export function resolveAppLang(pick: AppLang | null, locales: readonly string[]): AppLang {
  return pick ?? appLangFromLocales(locales)
}

/** Each language in its own words, the same in every app language. */
export const APP_LANGUAGE_LABEL: Record<AppLang, string> = {
  en: 'English', ms: 'Bahasa Melayu', jawi: 'Bahasa Melayu (جاوي)', id: 'Bahasa Indonesia', ar: 'العربية', ur: 'اردو', bn: 'বাংলা', tr: 'Türkçe', fr: 'Français',
}

let current: AppLang = 'en'

/** Set by the store whenever the app language changes. */
export function setAppLang(lang: AppLang): void { current = lang; void loadAppWords(lang) }
export function appLang(): AppLang { return current }
export function appLocale(): string { return APP_LOCALE[current] }

/** A line in the current app language: `tr('settings.alerts')`, `tr('today.leftToPray', { n: 19 })`. */
export function tr(key: AppWordKey, args?: AppWordArgs): string {
  return appWord(current, key, args)
}

/** Appearance and Prayer screen style names in the current app language. */
export function appearanceLabel(a: 'system' | 'light' | 'dark'): string { return tr(`appearance.${a}`) }
export function styleLabel(s: 'centre' | 'sunPath' | 'bands' | 'simple' | 'gold'): string { return tr(`style.${s}`) }

/**
 * A line with pieces that are not text (an icon, bold words) in its {holes}:
 * returns the text and the pieces in order, ready to put on screen.
 */
export function trWith<T>(key: AppWordKey, slots: Record<string, T | string | number>): (T | string)[] {
  const n = typeof slots.n === 'number' ? slots.n : undefined
  const line = appWord(current, key, n === undefined ? {} : { n })
  const out: (T | string)[] = []
  let last = 0
  for (const m of line.matchAll(/\{([a-z]+)\}/g)) {
    if (m.index! > last) out.push(line.slice(last, m.index))
    const v = slots[m[1]]
    out.push(v === undefined ? m[0] : typeof v === 'number' ? String(v) : v)
    last = m.index! + m[0].length
  }
  if (last < line.length) out.push(line.slice(last))
  return out
}

/** Short names and notes for the blessed times, and the source grade names, in the current app language. */
export function blessedShort(b: 'imsak' | 'dhuha' | 'midnight' | 'lastThird'): string { return tr(`today.${b}Short`) }
export function blessedNote(b: 'imsak' | 'dhuha' | 'midnight' | 'lastThird'): string { return tr(`today.${b}Note`) }
export function gradeTitle(g: 'A' | 'B' | 'C' | 'D' | 'F'): string { return tr(`source.grade${g}`) }
export function gradeExplanation(g: 'A' | 'B' | 'C' | 'D' | 'F'): string { return tr(`source.explain${g}`) }

/** A calculation method's note in the current app language (its English note when the list has no line for it). */
export function methodNote(m: { id: string; note: string }): string {
  const key = `method.note.${m.id}`
  return key in en ? tr(key as AppWordKey) : m.note
}

/** "MUIS method" in the current app language, for a day worked out with a method. */
export function methodName(m: { shortName: string }): string { return tr('source.methodName', { method: m.shortName }) }
