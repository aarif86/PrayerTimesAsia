import { describe, expect, it } from 'vitest'
import fixture from '../../testdata/move-settings.json'
import { applyMoved, decodeMove, describeMoved, encodeForQR, encodeMove, latestRamadanYear, movedFrom, type MovedSettings } from '../src/services/move'
import type { FastMark } from '../src/core/ramadanContent'
import { DEFAULT_PREFS } from '../src/services/prefs'

describe('Move my settings', () => {
  it('reads every shared code (testdata/move-settings.json, also read by the iPhone and Android tests)', async () => {
    for (const c of fixture.cases) expect(await decodeMove(c.code), c.name).toEqual(c.settings)
  })

  it('finds the code inside a link or a pasted message', async () => {
    const c = fixture.cases[1]
    expect(await decodeMove(`Here: https://aarif86.github.io/PrayerTimesAsia/app/#move=${c.code} `)).toEqual(c.settings)
    expect(await decodeMove('PTA1.not-a-code')).toBeNull()
    expect(await decodeMove('hello')).toBeNull()
  })

  it('round-trips: settings in, the same settings out on the other side', async () => {
    const m = fixture.cases[1].settings as MovedSettings
    const prefs = applyMoved(structuredClone(DEFAULT_PREFS), m)
    expect(prefs.hasOnboarded).toBe(true)
    expect(prefs.home?.name).toBe('Singapore')
    expect(prefs.savedPlaces[1].district).toBe('Kota Bandung')
    expect(prefs.todayStyle).toBe('bands')
    expect(prefs.notifyPrayers).toEqual(['fajr', 'maghrib', 'isha'])
    const back = movedFrom(prefs)
    // The tracker is on by default now, so an "on" choice is the default and is not sent.
    const sent = { ...m, trackerEnabled: undefined }
    expect(back).toEqual(sent)
    expect(await decodeMove(await encodeMove(back))).toEqual(sent)
  })

  it('alerts Off travel with the code, and a code without the choice leaves this device as it is', () => {
    const off = structuredClone(DEFAULT_PREFS)
    off.notificationsEnabled = false
    const code = movedFrom(off)
    expect(code.notificationsEnabled).toBe(false)
    // A fresh device (alerts on by default) receiving it ends up Off.
    expect(applyMoved(structuredClone(DEFAULT_PREFS), code).notificationsEnabled).toBe(false)
    // An older or fresh code says nothing: the device keeps its own choice.
    const quiet = structuredClone(DEFAULT_PREFS)
    quiet.notificationsEnabled = false
    expect(applyMoved(quiet, { v: 1 }).notificationsEnabled).toBe(false)
    expect(applyMoved(structuredClone(DEFAULT_PREFS), { v: 1 }).notificationsEnabled).toBe(true)
  })

  it('the Fun reminders choice travels, and the default is not sent', () => {
    const p = structuredClone(DEFAULT_PREFS)
    p.funReminders = 'rhyme'
    expect(movedFrom(p).funReminders).toBe('rhyme')
    expect(applyMoved(structuredClone(DEFAULT_PREFS), movedFrom(p)).reminderPicks).toEqual(['rhyme'])
    expect(movedFrom(DEFAULT_PREFS).funReminders).toBeUndefined()
    // The new mix and pet names travel too, and a file from before them keeps the older choice.
    const q = structuredClone(DEFAULT_PREFS)
    q.reminderMixOn = false; q.reminderPicks = ['loving']; q.petNamesOn = true; q.petNames = ['Aarif']
    const back = applyMoved(structuredClone(DEFAULT_PREFS), movedFrom(q))
    expect([back.reminderMixOn, back.reminderPicks, back.petNamesOn, back.petNames]).toEqual([false, ['loving'], true, ['Aarif']])
    const old = applyMoved(structuredClone(DEFAULT_PREFS), { funReminders: 'plain' } as never)
    expect([old.reminderMixOn, old.reminderPicks]).toEqual([false, ['classic']])
  })

  it('a fresh install moves as an empty code', () => {
    expect(movedFrom(DEFAULT_PREFS)).toEqual({ v: 1 })
  })

  it('adds tracker history to what is already there, and replaces the rest', () => {
    const here = structuredClone(DEFAULT_PREFS)
    here.prayedLog = { '2026-10-25': ['isha'], '2026-10-01': ['fajr'] }
    here.excusedDays = ['2026-09-01']
    here.use24Hour = true
    const prefs = applyMoved(here, { v: 1, prayedLog: { '2026-10-25': ['fajr'] }, excusedDays: ['2026-10-20'] })
    expect(prefs.prayedLog).toEqual({ '2026-10-25': ['fajr', 'isha'], '2026-10-01': ['fajr'] })
    expect(prefs.excusedDays).toEqual(['2026-09-01', '2026-10-20'])
    expect(prefs.use24Hour).toBe(false)
  })

  it('ignores wrong values instead of breaking', () => {
    const prefs = applyMoved(structuredClone(DEFAULT_PREFS), { v: 1, appearance: 'purple', use24Hour: 'yes' as unknown as boolean, home: { name: 1 } as never })
    expect(prefs.appearance).toBe('system')
    expect(prefs.use24Hour).toBe(false)
    expect(prefs.home).toBeNull()
  })

  it('trims old tracker days so a long history still fits a QR code', async () => {
    const log: Record<string, ['fajr', 'isha']> = {}
    for (let i = 0; i < 2000; i++) log[new Date(Date.UTC(2021, 0, 1 + i)).toISOString().slice(0, 10)] = ['fajr', 'isha']
    const m: MovedSettings = { v: 1, trackerEnabled: true, prayedLog: log }
    const { code, keptDays } = await encodeForQR(m, 600)
    expect(code.length).toBeLessThanOrEqual(600)
    expect(keptDays).toBeGreaterThan(0)
    const back = await decodeMove(code)
    expect(Object.keys(back!.prayedLog!)).toContain('2026-06-23')
    expect(describeMoved(back!)[0]).toMatch(/Prayer tracker/)
  })

  it('carries the Ramadan record there and back (fasts, Tarawih and juz)', async () => {
    const m = fixture.cases.find((c) => c.name.startsWith('Ramadan record'))!.settings as MovedSettings
    const prefs = applyMoved(structuredClone(DEFAULT_PREFS), m)
    expect(prefs.fastLog['2026-02-25']).toBe('period')
    expect(prefs.fastLog['2026-04-10']).toBe('qadha')
    expect(prefs.tarawihLog).toEqual(['2026-02-17', '2026-02-18', '2026-03-16'])
    expect(prefs.quranLog).toEqual(['2026-02-18', '2026-02-19'])
    const back = movedFrom(prefs)
    expect(back).toEqual(m)
    expect(await decodeMove(await encodeMove(back))).toEqual(m)
    expect(describeMoved(back)).toContain('Your Ramadan record of fasts, Tarawih and juz')
  })

  it('adds the Ramadan record to what is already there', () => {
    const here = structuredClone(DEFAULT_PREFS)
    here.fastLog = { '2026-02-18': 'sick', '2025-03-01': 'fasted' }
    here.tarawihLog = ['2025-03-01']
    const prefs = applyMoved(here, { v: 1, fastLog: { '2026-02-18': 'fasted', bad: 'fasted', '2026-02-19': 'nope' as never }, tarawihLog: ['2026-02-18', 'x'], quranLog: 'x' as never })
    expect(prefs.fastLog).toEqual({ '2026-02-18': 'fasted', '2025-03-01': 'fasted' })
    expect(prefs.tarawihLog).toEqual(['2025-03-01', '2026-02-18'])
    expect(prefs.quranLog).toEqual([])
  })

  it('an older code without the Ramadan record leaves this device\'s record alone', async () => {
    const here = structuredClone(DEFAULT_PREFS)
    here.fastLog = { '2026-02-18': 'fasted' }
    here.tarawihLog = ['2026-02-18']
    here.quranLog = ['2026-02-19']
    const old = await decodeMove(fixture.cases[1].code)
    const prefs = applyMoved(here, old!)
    expect(prefs.home?.name).toBe('Singapore')
    expect(prefs.fastLog).toEqual({ '2026-02-18': 'fasted' })
    expect(prefs.tarawihLog).toEqual(['2026-02-18'])
    expect(prefs.quranLog).toEqual(['2026-02-19'])
  })

  it('keeps only this year\'s Ramadan record when the QR code would be too long', async () => {
    const fastLog: Record<string, 'fasted'> = {}
    const tarawihLog: string[] = []
    for (let y = 2020; y <= 2026; y++) {
      for (let i = 0; i < 30; i++) {
        const d = new Date(Date.UTC(y, 2, 1 + i)).toISOString().slice(0, 10)
        fastLog[d] = 'fasted'
        tarawihLog.push(d)
      }
    }
    const m: MovedSettings = { v: 1, fastLog, tarawihLog, quranLog: tarawihLog }
    const full = await encodeMove(m)
    const { code, ramadanTrimmed, keptDays } = await encodeForQR(m, full.length - 1)
    expect(ramadanTrimmed).toBe(true)
    expect(keptDays).toBeNull()
    const back = await decodeMove(code)
    expect(Object.keys(back!.fastLog!).every((d) => d.startsWith('2026-'))).toBe(true)
    expect(back!.tarawihLog).toHaveLength(30)
    // Short enough already: nothing is left out.
    expect((await encodeForQR(m, full.length)).ramadanTrimmed).toBe(false)
  })
  it('a fast replaced just before next Ramadan still keeps this year\'s whole Ramadan', () => {
    const fastLog: Record<string, FastMark> = {}
    const tarawihLog: string[] = []
    for (const y of [2025, 2026]) {
      for (let i = 0; i < 30; i++) {
        const d = new Date(Date.UTC(y, 1, 18 + i)).toISOString().slice(0, 10)
        fastLog[d] = 'fasted'
        tarawihLog.push(d)
      }
    }
    fastLog['2027-02-05'] = 'qadha'
    const kept = latestRamadanYear({ v: 1, fastLog, tarawihLog })!
    expect(Object.keys(kept.fastLog!).filter((d) => d.startsWith('2026-'))).toHaveLength(30)
    expect(kept.fastLog!['2027-02-05']).toBe('qadha')
    expect(Object.keys(kept.fastLog!).some((d) => d.startsWith('2025-'))).toBe(false)
    expect(kept.tarawihLog).toHaveLength(30)
  })

  it('carries the sunnah switch and ticks there and back, kept apart from the five prayers', async () => {
    const here = structuredClone(DEFAULT_PREFS)
    here.showSunnah = false
    here.sunnahLog = { '2026-12-01': ['isha-after', 'fajr-before'], '2026-12-02': [] }
    here.prayedLog = { '2026-12-01': ['fajr'] }
    const code = movedFrom(here)
    expect(code.showSunnah).toBe(false)
    expect(code.sunnahLog).toEqual({ '2026-12-01': ['fajr-before', 'isha-after'] })
    expect(code.prayedLog).toEqual({ '2026-12-01': ['fajr'] })
    const back = await decodeMove(await encodeMove(code))
    const there = structuredClone(DEFAULT_PREFS)
    there.sunnahLog = { '2026-12-01': ['dhuhr-after'] }
    const prefs = applyMoved(there, back!)
    expect(prefs.showSunnah).toBe(false)
    expect(prefs.sunnahLog).toEqual({ '2026-12-01': ['fajr-before', 'dhuhr-after', 'isha-after'] })
    // The five prayers never see a sunnah.
    expect(prefs.prayedLog).toEqual({ '2026-12-01': ['fajr'] })
    expect(describeMoved(code)).toContain('Your sunnah ticks')
  })

  it('drops unknown sunnah ids and bad days, and a code without them leaves the ticks here', () => {
    const here = structuredClone(DEFAULT_PREFS)
    here.sunnahLog = { '2026-12-01': ['fajr-before'] }
    const prefs = applyMoved(here, { v: 1, sunnahLog: { 'x': ['fajr-before'], '2026-12-03': ['witir', 'maghrib-after'] } })
    expect(prefs.sunnahLog).toEqual({ '2026-12-01': ['fajr-before'], '2026-12-03': ['maghrib-after'] })
    expect(applyMoved(here, { v: 1 }).sunnahLog).toEqual({ '2026-12-01': ['fajr-before'] })
    // Switch on is the default, so a plain code turns it back on.
    const off = structuredClone(DEFAULT_PREFS); off.showSunnah = false
    expect(applyMoved(off, { v: 1 }).showSunnah).toBe(true)
  })
})
