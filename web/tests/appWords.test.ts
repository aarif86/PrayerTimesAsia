import { describe, expect, it } from 'vitest'
import en from '../../data/app-words/en.json'
import ms from '../../data/app-words/ms.json'
import id from '../../data/app-words/id.json'
import ar from '../../data/app-words/ar.json'
import ur from '../../data/app-words/ur.json'
import bn from '../../data/app-words/bn.json'
import tr from '../../data/app-words/tr.json'
import fr from '../../data/app-words/fr.json'
import ramadan from '../../data/ramadan-words.json'

// The shared word list for every screen (data/app-words). The same rules run in
// tools/check_app_words.py. The apps switch over to it screen by screen.
const WORDS: Record<string, Record<string, string>> = { en, ms, id, ar, ur, bn, tr, fr }
const holes = (s: string) => [...s.matchAll(/\{([a-z]+)\}/g)].map((m) => m[1]).sort()

describe('shared app words in every app language', () => {
  it('every key is in every language, and no language has extra keys', () => {
    for (const lang of ['ms', 'id', 'ar', 'ur', 'bn', 'tr', 'fr']) expect(Object.keys(WORDS[lang]).sort(), lang).toEqual(Object.keys(en).sort())
  })

  it('keys look like screen.name, and every _one has its plural', () => {
    for (const k of Object.keys(en)) {
      expect(k).toMatch(/^[a-z][a-zA-Z0-9]*(\.[a-z][a-zA-Z0-9]*)+(_one)?$/)
      if (k.endsWith('_one')) expect(en, k).toHaveProperty([k.slice(0, -4)])
    }
  })

  it('every line has the same {holes} as English and no broken braces', () => {
    const base = en as Record<string, string>
    for (const [lang, w] of Object.entries(WORDS)) {
      for (const [k, line] of Object.entries(w)) {
        expect(holes(line), `${lang}.${k}`).toEqual(holes(base[k]))
        expect(line.replace(/\{[a-z]+\}/g, ''), `${lang}.${k}`).not.toMatch(/[{}]/)
      }
    }
  })

  it('plain words, with no colons or dashes, no empty lines and no lah', () => {
    for (const [lang, w] of Object.entries(WORDS)) {
      for (const [k, line] of Object.entries(w)) {
        expect(line.length, `${lang}.${k}`).toBeGreaterThan(0)
        expect(line, `${lang}.${k}`).toBe(line.trim())
        // A hyphen inside a word (kira-kira, al-Fitr) is fine, a dash is not.
        expect(line, `${lang}.${k}`).not.toMatch(/[:–—]|(?<!\w)-|-(?!\w)/)
        if (lang === 'ms') expect(line, `ms.${k}`).not.toMatch(/\blah\b/i)
      }
    }
  })

  it('does not repeat the Ramadan words, which stay in data/ramadan-words.json for now', () => {
    expect(Object.keys(en).filter((k) => k.startsWith('ramadan.'))).toEqual([])
    expect(Object.keys(ramadan.en).length).toBeGreaterThan(100)
  })
})

describe('app language choice', async () => {
  const { appLangFromLocales, appWord, contentLang, isRightToLeft, loadAppWords, APP_LANGS } = await import('../src/core/appWords')
  it('fetches the five drafted lists only when asked, English until then', async () => {
    expect(appWord('tr', 'settings.alerts')).toBe(appWord('en', 'settings.alerts'))
    await Promise.all((['ar', 'ur', 'bn', 'tr', 'fr'] as const).map(loadAppWords))
    expect(appWord('tr', 'settings.alerts')).not.toBe(appWord('en', 'settings.alerts'))
  })

  it('follows the first browser language the app has words in', () => {
    expect(appLangFromLocales(['fr-FR', 'en'])).toBe('fr')
    expect(appLangFromLocales(['de-DE', 'ar-SA'])).toBe('ar')
    expect(appLangFromLocales(['in-ID'])).toBe('id')
    expect(appLangFromLocales(['ur-PK'])).toBe('ur')
    expect(appLangFromLocales(['bn-BD'])).toBe('bn')
    expect(appLangFromLocales(['tr-TR'])).toBe('tr')
    expect(appLangFromLocales(['de-DE', 'ja'])).toBe('en')
  })

  it('reads Arabic and Urdu right to left, and keeps longer content in English for the new languages', () => {
    expect(APP_LANGS.filter(isRightToLeft)).toEqual(['jawi', 'ar', 'ur'])
    expect(contentLang('ms')).toBe('ms')
    expect(contentLang('id')).toBe('id')
    expect(contentLang('jawi')).toBe('ms')
    for (const l of ['ar', 'ur', 'bn', 'tr', 'fr'] as const) expect(contentLang(l)).toBe('en')
  })

  it('fills holes in the new languages', () => {
    expect(appWord('fr', 'phone.today.nextIn', { name: 'Asr', left: '5 min' })).toBe('Prochaine Asr, dans 5 min.')
    expect(appWord('ar', 'menu.days', { n: 1 })).toBe('1 يوم')
  })
})

describe('Jawi (draft, some lines only)', () => {
  it('uses Jawi lines where drafted and Malay for the rest', async () => {
    const { appWord, loadAppWords, appLangFromLocales } = await import('../src/core/appWords')
    expect(appWord('jawi', 'settings.title')).toBe('Tetapan')
    await loadAppWords('jawi')
    expect(appWord('jawi', 'settings.title')).toBe('تتڤن')
    expect(appWord('jawi', 'settings.privacyFull')).toBe(appWord('ms', 'settings.privacyFull'))
    expect(appLangFromLocales(['ms-Arab-MY', 'en'])).toBe('jawi')
    expect(appLangFromLocales(['ms-MY'])).toBe('ms')
  })
  it('keeps the same {holes} as English and has no colons or dashes', async () => {
    const jawi = (await import('../../data/app-words-jawi/jawi.json')).default as Record<string, string>
    const en = (await import('../../data/app-words/en.json')).default as Record<string, string>
    const holes = (t: string) => (t.match(/\{[a-z]+\}/g) ?? []).sort()
    for (const [k, v] of Object.entries(jawi)) {
      expect(en[k], k).toBeDefined()
      expect(holes(v), k).toEqual(holes(en[k]))
      expect(/[:;\u2013\u2014]/.test(v), k).toBe(false)
    }
  })
})
