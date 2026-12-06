import type { Prayer } from './prayer'

/**
 * The parameters one authority uses to turn the sun's position into prayer times.
 * Every time the engine produces is ceil(astronomical time + offset) to the
 * minute. The offsets are each authority's precautionary minutes (ihtiyat),
 * fitted for MUIS, JAKIM and Kemenag on their full 2026 official timetables, so
 * the offline calculation is never earlier than the official time.
 * (Values identical to the iOS app's CalculationMethod.swift.)
 */
export interface CalculationMethod {
  id: string
  name: string
  shortName: string
  fajrAngle: number
  /** Sun depression for Isha; null when Isha is a fixed interval after Maghrib. */
  ishaAngle: number | null
  ishaInterval: number | null
  ramadanIshaInterval: number | null
  /** Sun depression for Maghrib; null means at sunset. */
  maghribAngle: number | null
  offsets: Partial<Record<Prayer, number>>
  /** Replaces the offsets for these prayers at or north of NORTH_FROM_LATITUDE (the Kazakhstan board's own rule). */
  northOffsets: Partial<Record<Prayer, number>>
  matchesOfficialTable: boolean
  note: string
  /**
   * What to do on nights when twilight barely ends (far north or south in
   * summer). 'fallback' (the original rule) only steps in when the sun never
   * reaches the angle: one seventh of the night. 'angle', 'seventh' and
   * 'middle' cap Fajr and Isha at that share of the night every day.
   * 'moonsighting' is the Moonsighting Committee's seasonal rule.
   */
  highLatitude: HighLatitudeRule
  /**
   * Fajr and Isha angles that change with place: [latitude, longitude, fajr, isha]
   * for each city of the authority's timetable. The nearest one replaces
   * fajrAngle and ishaAngle (FIANZ uses different angles across New Zealand).
   */
  nearestAngles?: [number, number, number, number][]
}

/** Latitude from which a method's northOffsets apply. */
export const NORTH_FROM_LATITUDE = 48

export type HighLatitudeRule = 'fallback' | 'angle' | 'seventh' | 'middle' | 'moonsighting'

/** The same method with another high-latitude rule (a country's own, see countries.ts). */
export function withHighLatitude(m: CalculationMethod, rule: HighLatitudeRule | undefined): CalculationMethod {
  return !rule || rule === m.highLatitude ? m : { ...m, highLatitude: rule }
}

function fmt(v: number): string {
  return Math.round(v) === v ? String(v) : v.toFixed(1)
}

export function parameterSummary(m: CalculationMethod): string {
  const isha = m.ishaAngle != null ? `Isha ${fmt(m.ishaAngle)}°` : `Isha +${Math.trunc(m.ishaInterval ?? 0)} min`
  return `Fajr ${fmt(m.fajrAngle)}° · ${isha}`
}

const M = (m: Omit<CalculationMethod, 'ramadanIshaInterval' | 'maghribAngle' | 'ishaInterval' | 'highLatitude' | 'northOffsets'> &
  Partial<Pick<CalculationMethod, 'ramadanIshaInterval' | 'maghribAngle' | 'ishaInterval' | 'highLatitude' | 'northOffsets'>>): CalculationMethod => ({
  ishaInterval: null, ramadanIshaInterval: null, maghribAngle: null, highLatitude: 'fallback', northOffsets: {}, ...m,
})

export const METHODS = {
  muis: M({
    id: 'muis', name: 'MUIS · Singapore', shortName: 'MUIS', fajrAngle: 20, ishaAngle: 18,
    offsets: { fajr: 0.625, sunrise: -0.375, dhuhr: 1.5, asr: 0.5, maghrib: 0.875, isha: 0.5 },
    matchesOfficialTable: true,
    note: "Majlis Ugama Islam Singapura. Online, the app shows MUIS's official timetable; offline it calculates, never earlier than the official time.",
  }),
  jakim: M({
    id: 'jakim', name: 'JAKIM · Malaysia', shortName: 'JAKIM', fajrAngle: 18, ishaAngle: 18,
    offsets: { fajr: 2.375, sunrise: -1.375, dhuhr: 3, asr: 2.25, maghrib: 2.25, isha: 2.375 },
    matchesOfficialTable: true,
    note: "Malaysia's 18° Fajr criterion (since 2019). Online, the app shows JAKIM's official e-Solat timetable for your zone; offline it calculates to within about 2 minutes.",
  }),
  kemenag: M({
    id: 'kemenag', name: 'Kemenag · Indonesia', shortName: 'Kemenag', fajrAngle: 20, ishaAngle: 18,
    offsets: { fajr: 2.25, sunrise: -4.5, dhuhr: 3.25, asr: 2.5, maghrib: 3.25, isha: 2.5 },
    matchesOfficialTable: true,
    note: "Kementerian Agama. Online, the app shows Kemenag's official timetable for your city or regency; offline it calculates with offsets fitted on the full 2026 Jakarta, Surabaya and Makassar tables.",
  }),
  sea: M({
    id: 'sea', name: 'Southeast Asia standard', shortName: 'SEA 20°/18°', fajrAngle: 20, ishaAngle: 18,
    offsets: { dhuhr: 1 }, matchesOfficialTable: false,
    note: 'The 20°/18° convention used across the Malay world. A sensible default where no national timetable exists.',
  }),
  mwl: M({
    id: 'mwl', name: 'Muslim World League', shortName: 'MWL', fajrAngle: 18, ishaAngle: 17,
    offsets: {}, matchesOfficialTable: false,
    note: 'A widely used international method.',
  }),
  karachi: M({
    id: 'karachi', name: 'Karachi · University of Islamic Sciences', shortName: 'Karachi', fajrAngle: 18, ishaAngle: 18,
    offsets: {}, matchesOfficialTable: false,
    note: 'Standard across Pakistan, India, Bangladesh and Afghanistan.',
  }),
  ummalqura: M({
    id: 'ummalqura', name: 'Umm al-Qura · Makkah', shortName: 'Umm al-Qura', fajrAngle: 18.5, ishaAngle: null,
    ishaInterval: 90, ramadanIshaInterval: 120, offsets: {}, matchesOfficialTable: false,
    note: 'The official calendar of Saudi Arabia, followed by the Haramain in Makkah and Madinah. Isha is 90 minutes after Maghrib, 120 in Ramadan.',
  }),
  dubai: M({
    id: 'dubai', name: 'Dubai · UAE', shortName: 'UAE', fajrAngle: 18.2, ishaAngle: 18.2,
    offsets: { sunrise: -3, dhuhr: 3, asr: 3, maghrib: 3 }, matchesOfficialTable: false,
    note: 'United Arab Emirates convention.',
  }),
  qatar: M({
    id: 'qatar', name: 'Qatar', shortName: 'Qatar', fajrAngle: 18, ishaAngle: null, ishaInterval: 90,
    offsets: {}, matchesOfficialTable: false, note: 'Isha 90 minutes after Maghrib.',
  }),
  kuwait: M({
    id: 'kuwait', name: 'Kuwait', shortName: 'Kuwait', fajrAngle: 18, ishaAngle: 17.5,
    offsets: {}, matchesOfficialTable: false, note: 'Kuwait convention.',
  }),
  diyanet: M({
    id: 'diyanet', name: 'Diyanet · Türkiye', shortName: 'Diyanet', fajrAngle: 18, ishaAngle: 17,
    offsets: { sunrise: -7.25, dhuhr: 4.75, asr: 3.25, maghrib: 5.875, isha: -1.125 }, matchesOfficialTable: false,
    highLatitude: 'angle',
    note: "Diyanet's method (Fajr 18°, Isha 17°, Asr at one shadow length), with precautionary minutes fitted on its published Istanbul timetable. Used by Turkish masjids across Europe too.",
  }),
  tehran: M({
    id: 'tehran', name: 'Tehran · Jafari', shortName: 'Jafari', fajrAngle: 17.7, ishaAngle: 14, maghribAngle: 4.5,
    offsets: {}, matchesOfficialTable: false,
    note: 'Institute of Geophysics, University of Tehran. Maghrib when the sun is 4.5° below the horizon.',
  }),
  egyptian: M({
    id: 'egyptian', name: 'Egyptian General Authority', shortName: 'Egypt', fajrAngle: 19.5, ishaAngle: 17.5,
    offsets: {}, matchesOfficialTable: false, note: 'The Egyptian General Authority of Survey. Also common in Syria, Libya and Sudan.',
  }),
  isna: M({
    id: 'isna', name: 'ISNA · North America', shortName: 'ISNA', fajrAngle: 15, ishaAngle: 15,
    offsets: {}, matchesOfficialTable: false, highLatitude: 'angle',
    note: 'The Islamic Society of North America. Followed by many masjids in the United States and Canada.',
  }),
  moonsighting: M({
    id: 'moonsighting', name: 'Moonsighting Committee', shortName: 'Moonsighting', fajrAngle: 18, ishaAngle: 18,
    offsets: { dhuhr: 5, maghrib: 3 }, matchesOfficialTable: false, highLatitude: 'moonsighting',
    note: 'Made for northern countries. Fajr and Isha follow the seasons so summer nights stay workable. Common in the UK, Ireland and North America.',
  }),
  uoif: M({
    id: 'uoif', name: 'Musulmans de France · 12°', shortName: 'France 12°', fajrAngle: 12, ishaAngle: 12,
    offsets: {}, matchesOfficialTable: false, highLatitude: 'angle',
    note: 'The 12° angle used by Musulmans de France (formerly UOIF). Fajr is later and Isha earlier than most methods.',
  }),
  gmp: M({
    id: 'gmp', name: 'Grande Mosquée de Paris', shortName: 'Mosquée de Paris', fajrAngle: 18, ishaAngle: null, ishaInterval: 90,
    offsets: { sunrise: -1, dhuhr: 5, maghrib: 3 }, matchesOfficialTable: false, highLatitude: 'moonsighting',
    note: "The method of the Grande Mosquée de Paris, fitted on its published 2026 Paris timetable. Fajr follows the seasons and is never earlier than 18°, Isha is 90 minutes after sunset, 5 minutes are added at midday and 3 after sunset, and Asr is at one shadow length.",
  }),
  fianz: M({
    id: 'fianz', name: 'FIANZ · New Zealand', shortName: 'FIANZ', fajrAngle: 18, ishaAngle: 18,
    offsets: {}, matchesOfficialTable: false,
    nearestAngles: [
      [-35.7251, 174.3237, 18, 18], // Whangarei
      [-36.8485, 174.7633, 18, 18], // Auckland
      [-37.6878, 176.1651, 17, 16.5], // Tauranga
      [-37.787, 175.279, 18, 18], // Hamilton
      [-38.1368, 176.2497, 17, 17], // Rotorua
      [-38.6857, 176.0702, 17, 17], // Taupo
      [-39.0556, 174.0752, 17, 17], // New Plymouth
      [-39.4928, 176.912, 16, 15], // Napier
      [-39.5917, 174.2833, 17, 17], // Hawera
      [-39.6764, 175.7975, 17, 17], // Taihape
      [-40.3523, 175.6082, 17, 17], // Palmerston North
      [-40.9597, 175.6575, 17, 17], // Masterton
      [-41.2706, 173.284, 16, 15], // Nelson
      [-41.2865, 174.7762, 16, 15], // Wellington
      [-41.5134, 173.9612, 15.5, 15], // Blenheim
      [-43.5321, 172.6362, 16, 15], // Christchurch
      [-45.0312, 168.6626, 16, 15], // Queenstown
      [-45.8788, 170.5028, 16, 15], // Dunedin
      [-46.0988, 168.9456, 16, 15], // Gore
      [-46.4132, 168.3538, 16, 15], // Invercargill
    ],
    note: "The method of FIANZ, the Federation of Islamic Associations of New Zealand, fitted on its published 2026 timetables. Fajr and Isha use the angles of the nearest FIANZ city, 18° around Auckland and Hamilton, 17° in much of the central North Island, and about 16° and 15° from Wellington south. Dhuhr at noon and Asr at one shadow length.",
  }),
  russia: M({
    id: 'russia', name: 'Muslims of Russia', shortName: 'Russia', fajrAngle: 16, ishaAngle: 15,
    offsets: {}, matchesOfficialTable: false, highLatitude: 'angle',
    note: 'The Spiritual Administration of Muslims of Russia.',
  }),
  algeria: M({
    id: 'algeria', name: 'Algeria', shortName: 'Algeria', fajrAngle: 18, ishaAngle: 17,
    offsets: { maghrib: 3 }, matchesOfficialTable: false,
    note: "The method of Algeria's Ministry of Religious Affairs and Endowments.",
  }),
  tunisia: M({
    id: 'tunisia', name: 'Tunisia', shortName: 'Tunisia', fajrAngle: 18, ishaAngle: 18,
    offsets: { dhuhr: 7, maghrib: 2 }, matchesOfficialTable: false,
    note: "The method of Tunisia's Ministry of Religious Affairs.",
  }),
  morocco: M({
    id: 'morocco', name: 'Morocco', shortName: 'Morocco', fajrAngle: 19, ishaAngle: 17,
    offsets: { dhuhr: 5, maghrib: 2 }, matchesOfficialTable: false,
    note: "The method of Morocco's Ministry of Habous and Islamic Affairs.",
  }),
  icbih: M({
    id: 'icbih', name: 'Islamic Community · Bosnia and Herzegovina', shortName: 'IC BiH', fajrAngle: 18, ishaAngle: 16,
    offsets: { sunrise: -7.875, dhuhr: 0.625, asr: 0.25, maghrib: 6.25, isha: 0.375 }, matchesOfficialTable: false,
    note: "The Islamic Community of Bosnia and Herzegovina and its Takvim method (Fajr 18°, Isha 16°, Asr at one shadow length), with its minutes of caution at sunrise and sunset, fitted on its published times for Sarajevo. Never earlier than the published time.",
  }),
  kmsh: M({
    id: 'kmsh', name: 'KMSH · Albania', shortName: 'KMSH', fajrAngle: 18, ishaAngle: 17,
    offsets: { sunrise: -7.75, dhuhr: 4.75, asr: 4.125, maghrib: 7.625, isha: 1.125 }, matchesOfficialTable: false,
    note: "The method of the Muslim Community of Albania, KMSH (Fajr 18°, Isha 17°, Asr at one shadow length), with minutes fitted on its 2026 Tirana calendar. Never earlier than the published time.",
  }),
  qmdb: M({
    id: 'qmdb', name: 'QMDB · Kazakhstan', shortName: 'QMDB', fajrAngle: 15, ishaAngle: 15,
    offsets: { fajr: -0.5, sunrise: -3.5, dhuhr: 2.5, asr: 2.5, maghrib: 2.5, isha: -0.5 },
    northOffsets: { sunrise: -5.5, dhuhr: 4.5, asr: 4.5, maghrib: 4.5 }, matchesOfficialTable: false, highLatitude: 'angle',
    note: "The method of the Spiritual Administration of Muslims of Kazakhstan (QMDB), with Fajr and Isha at 15°, Asr at two shadow lengths, with minutes added at midday, Asr and sunset and taken off at sunrise, more of them from latitude 48° north. Checked against its published formula for a full year.",
  }),
  muftiyatkg: M({
    id: 'muftiyatkg', name: 'Muftiyat · Kyrgyzstan', shortName: 'Muftiyat', fajrAngle: 18, ishaAngle: 16,
    offsets: { fajr: -0.125, sunrise: -1, asr: 1.5, maghrib: 6.875, isha: 0.125 }, matchesOfficialTable: false,
    note: "The method of the Spiritual Administration of Muslims of Kyrgyzstan, Muftiyat (Fajr 18°, Isha 16°, Asr at two shadow lengths), with minutes fitted on its published 2026 Bishkek calendar. Never earlier than the published time.",
  }),
  jordan: M({
    id: 'jordan', name: 'Jordan', shortName: 'Jordan', fajrAngle: 18, ishaAngle: 18,
    offsets: {}, matchesOfficialTable: false,
    note: "The method of Jordan's Ministry of Awqaf and Islamic Affairs. Also used in Palestine.",
  }),
} satisfies Record<string, CalculationMethod>

export const ALL_METHODS: CalculationMethod[] = [
  METHODS.muis, METHODS.jakim, METHODS.kemenag, METHODS.sea, METHODS.mwl, METHODS.karachi,
  METHODS.ummalqura, METHODS.dubai, METHODS.qatar, METHODS.kuwait, METHODS.diyanet, METHODS.tehran, METHODS.egyptian,
  METHODS.isna, METHODS.moonsighting, METHODS.uoif, METHODS.gmp, METHODS.fianz, METHODS.russia, METHODS.algeria, METHODS.tunisia, METHODS.morocco,
  METHODS.jordan, METHODS.icbih, METHODS.kmsh, METHODS.qmdb, METHODS.muftiyatkg,
]

/** The person's own angles are kept as a method id like "custom-15-15" (Fajr degrees, then Isha degrees). */
export const CUSTOM_PREFIX = 'custom-'
export const CUSTOM_ANGLES = Array.from({ length: 21 }, (_, i) => 10 + i / 2)

/** Whole and half degrees only, kept between 10 and 20, so an odd start (Dubai 18.2, Tehran 17.7) still gives a usable id. */
function snap(d: number): number {
  return Math.min(20, Math.max(10, Math.round(d * 2) / 2))
}

export function customMethodID(fajr: number, isha: number): string {
  return `${CUSTOM_PREFIX}${fmt(snap(fajr))}-${fmt(snap(isha))}`
}

export function isCustomMethodID(id: string | null | undefined): boolean {
  return !!id && id.startsWith(CUSTOM_PREFIX)
}

/** [Fajr, Isha] degrees from a custom id, or null when it is not one (or the numbers are out of range). */
export function customAngles(id: string | null | undefined): [number, number] | null {
  const m = id ? /^custom-(\d+(?:\.5)?)-(\d+(?:\.5)?)$/.exec(id) : null
  if (!m) return null
  const fajr = Number(m[1]), isha = Number(m[2])
  return fajr >= 10 && fajr <= 20 && isha >= 10 && isha <= 20 ? [fajr, isha] : null
}

function customMethod(id: string): CalculationMethod | undefined {
  const a = customAngles(id)
  if (!a) return undefined
  return M({
    id, name: 'My own angles', shortName: 'My angles', fajrAngle: a[0], ishaAngle: a[1], offsets: {},
    matchesOfficialTable: false, highLatitude: 'angle',
    note: 'The Fajr and Isha angles you chose yourself, for a masjid or authority that uses different ones. Follow your local religious authority.',
  })
}

export function methodWithId(id: string | null | undefined): CalculationMethod | undefined {
  return id ? ALL_METHODS.find((m) => m.id === id) ?? customMethod(id) : undefined
}
