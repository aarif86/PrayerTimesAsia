/**
 * The niat for joining two prayers (jamak) while travelling, Shafi'i. Short customary wordings.
 * The niat is in the heart; showing it is only to help. The same Arabic and Rumi lines are on iPhone and Android.
 */
export type NiatPair = 'zuhr' | 'maghrib'
export type NiatWhen = 'early' | 'later'

export interface NiatLine { prayer: 'dhuhr' | 'asr' | 'maghrib' | 'isha'; rakaat: 2 | 3; arabic: string; rumi: string }

const WHEN_AR: Record<NiatWhen, string> = { early: 'جَمْعَ تَقْدِيمٍ', later: 'جَمْعَ تَأْخِيرٍ' }
const WHEN_RUMI: Record<NiatWhen, string> = { early: "jam'a taqdimin", later: "jam'a ta'khirin" }

const BASE: Record<NiatLine['prayer'], { ar: string; rumi: string; rakaat: 2 | 3 }> = {
  dhuhr: { ar: 'أُصَلِّي فَرْضَ الظُّهْرِ رَكْعَتَيْنِ', rumi: "Usolli fardhaz zuhri rak'ataini", rakaat: 2 },
  asr: { ar: 'أُصَلِّي فَرْضَ الْعَصْرِ رَكْعَتَيْنِ', rumi: "Usolli fardhal 'asri rak'ataini", rakaat: 2 },
  maghrib: { ar: 'أُصَلِّي فَرْضَ الْمَغْرِبِ ثَلَاثَ رَكَعَاتٍ', rumi: "Usolli fardhal maghribi thalatha raka'atin", rakaat: 3 },
  isha: { ar: 'أُصَلِّي فَرْضَ الْعِشَاءِ رَكْعَتَيْنِ', rumi: "Usolli fardhal 'isyai rak'ataini", rakaat: 2 },
}

const END = ' لِلّٰهِ تَعَالَى'
const END_RUMI = " lillahi ta'ala"

/** The pair's two prayers in order, each with its own niat line. */
export function niatPrayers(pair: NiatPair, when: NiatWhen): [NiatLine, NiatLine] {
  const ids: [NiatLine['prayer'], NiatLine['prayer']] = pair === 'zuhr' ? ['dhuhr', 'asr'] : ['maghrib', 'isha']
  const make = (p: NiatLine['prayer']): NiatLine => ({ prayer: p, rakaat: BASE[p].rakaat, arabic: `${BASE[p].ar} ${WHEN_AR[when]}${END}`, rumi: `${BASE[p].rumi} ${WHEN_RUMI[when]}${END_RUMI}` })
  return [make(ids[0]), make(ids[1])]
}

/** "Niat to delay": made while the first prayer's time is open (Join later only). */
export function niatDelay(pair: NiatPair): { arabic: string; rumi: string } {
  return pair === 'zuhr'
    ? { arabic: 'نَوَيْتُ تَأْخِيرَ الظُّهْرِ إِلَى الْعَصْرِ لِلّٰهِ تَعَالَى', rumi: "Nawaitu ta'khiraz zuhri ilal 'asri lillahi ta'ala" }
    : { arabic: 'نَوَيْتُ تَأْخِيرَ الْمَغْرِبِ إِلَى الْعِشَاءِ لِلّٰهِ تَعَالَى', rumi: "Nawaitu ta'khiral maghribi ilal 'isyai lillahi ta'ala" }
}

export function pairOf(prayer: string): NiatPair | null {
  return prayer === 'dhuhr' || prayer === 'asr' ? 'zuhr' : prayer === 'maghrib' || prayer === 'isha' ? 'maghrib' : null
}
