/**
 * The ten stressed sunnah rawatib (Shafi'i), shown quietly under each prayer when Show more is open.
 * Fajr 2 before, Dhuhr 2 before and 2 after, Maghrib 2 after, Isha 2 after. No Witir, no 4 before Asr,
 * no extras: only what most people practise. Optional, never counted against anyone.
 *
 * Sources checked on sunnah.com (1 and 3 Dec 2026): Sahih al-Bukhari 1180 and 1181 (Ibn Umar, ten rakat),
 * Sahih Muslim 725a (Aisha, two rakat of dawn). Shafi'i counts: Minhaj al-Talibin, Rawdat al-Talibin and
 * Fath al-Mu'in as cited by ShafiiFiqh.com and Shaykh Muhammad Afifi al-Akiti. The ustaz confirms the ten.
 * Same data in ios and android (to follow).
 */
import type { Prayer } from './prayer'

export type SunnahId = 'fajr-before' | 'dhuhr-before' | 'dhuhr-after' | 'maghrib-after' | 'isha-after'
export interface SunnahGroup { id: SunnahId; prayer: Prayer; when: 'before' | 'after'; rakaat: 2 }

export const SUNNAH: SunnahGroup[] = [
  { id: 'fajr-before', prayer: 'fajr', when: 'before', rakaat: 2 },
  { id: 'dhuhr-before', prayer: 'dhuhr', when: 'before', rakaat: 2 },
  { id: 'dhuhr-after', prayer: 'dhuhr', when: 'after', rakaat: 2 },
  { id: 'maghrib-after', prayer: 'maghrib', when: 'after', rakaat: 2 },
  { id: 'isha-after', prayer: 'isha', when: 'after', rakaat: 2 },
]

export const sunnahFor = (p: Prayer): SunnahGroup[] => SUNNAH.filter((g) => g.prayer === p)

/** A sunnah is worth half a thread on the prayer rug, doubled in Ramadan. A missed one weaves nothing and is never shown. */
export const SUNNAH_THREAD = 0.5

export function sunnahDayThreads(done: number, ramadan: boolean): number {
  return Math.max(0, Math.min(SUNNAH.length, done)) * SUNNAH_THREAD * (ramadan ? 2 : 1)
}

type Words = { en: string; ms: string; id: string }
export interface SunnahHadith {
  /** Exact words as on sunnah.com (English), with the Arabic of that line. */
  quote: Words
  arabic: string
  /** The rest, in plain words, not a quotation. */
  plain: Words
  source: Words
  /** Where to check it. */
  ref: string
}

/** Fajr leans on Aisha, the other four on Ibn Umar's ten rakat. Malay and Indonesian lines need a native read. */
export const SUNNAH_HADITH: Record<'fajr' | 'ten', SunnahHadith> = {
  fajr: {
    quote: {
      en: 'The two rak’ahs at dawn are better than this world and what it contains.',
      ms: 'Dua rakaat sebelum Subuh lebih baik daripada dunia dan segala isinya.',
      id: 'Dua rakaat fajar lebih baik daripada dunia dan seisinya.',
    },
    arabic: 'رَكْعَتَا الْفَجْرِ خَيْرٌ مِنَ الدُّنْيَا وَمَا فِيهَا',
    plain: { en: '', ms: '', id: '' },
    source: { en: 'The Prophet ﷺ, narrated by Aisha in Sahih Muslim', ms: 'Sabda Nabi ﷺ, riwayat Aisyah dalam Sahih Muslim', id: 'Sabda Nabi ﷺ, riwayat Aisyah dalam Sahih Muslim' },
    ref: 'Sahih Muslim 725a',
  },
  ten: {
    quote: {
      en: 'I remember ten Rakat of Nawafil from the Prophet',
      ms: 'Saya menghafal sepuluh rakaat solat sunat daripada Nabi',
      id: 'Saya menghafal sepuluh rakaat shalat sunnah dari Nabi',
    },
    arabic: 'حَفِظْتُ مِنَ النَّبِيِّ صلى الله عليه وسلم عَشْرَ رَكَعَاتٍ',
    plain: {
      en: 'Two before Dhuhr, two after it, two after Maghrib, two after Isha and two before Fajr.',
      ms: 'Dua sebelum Zohor, dua selepasnya, dua selepas Maghrib, dua selepas Isyak dan dua sebelum Subuh.',
      id: 'Dua sebelum Zuhur, dua sesudahnya, dua sesudah Maghrib, dua sesudah Isya dan dua sebelum Subuh.',
    },
    source: { en: 'Ibn Umar, in Sahih al-Bukhari', ms: 'Ibn Umar, dalam Sahih al-Bukhari', id: 'Ibn Umar, dalam Sahih al-Bukhari' },
    ref: 'Sahih al-Bukhari 1180 and 1181',
  },
}

export const hadithForSunnah = (p: Prayer): SunnahHadith => (p === 'fajr' ? SUNNAH_HADITH.fajr : SUNNAH_HADITH.ten)
