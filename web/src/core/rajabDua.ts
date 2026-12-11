/**
 * The dua many Muslims make when Rajab begins. Shown only on 1 Rajab.
 *
 * Checked 10 Dec 2026. Narrated from Anas ibn Malik by Abdullah ibn Ahmad (Zawaid
 * al-Musnad 2346), at-Tabarani (al-Awsat 3939), al-Bayhaqi (Shuab al-Iman 3534),
 * Abu Nuaym (al-Hilyah 6/269) and al-Bazzar. The chain runs through Zaidah ibn Abi
 * ar-Ruqad and Ziyad an-Numayri, both weak. Graded da'if by adh-Dhahabi (Mizan
 * al-I'tidal), an-Nawawi (al-Adhkar), Ibn Rajab (Lataif al-Maarif), al-Albani
 * (Da'if al-Jami 4395) and Shuaib al-Arnaut. So it is offered as a dua people
 * make, never as a saying of the Prophet, and the card says its chain is weak.
 * Owner asked for it (10 Dec 2026). Arabic and BM/ID wording wait for a scholar read.
 */
type Lang = 'en' | 'ms' | 'id'
export interface RajabDuaWords { title: string; meaning: string; weak: string; close: string }

export const RAJAB_DUA_ARABIC = 'اللَّهُمَّ بَارِكْ لَنَا فِي رَجَبٍ وَشَعْبَانَ وَبَلِّغْنَا رَمَضَانَ'

const WORDS: Record<Lang, RajabDuaWords> = {
  en: {
    title: 'Rajab begins today',
    meaning: "O Allah, bless us in Rajab and Sha'ban, and let us reach Ramadan.",
    weak: 'Many Muslims make this dua when Rajab begins. Its chain is weak, so we share it as a dua, not as a confirmed saying of the Prophet ﷺ.',
    close: 'Close',
  },
  ms: {
    title: 'Hari ini awal Rejab',
    meaning: 'Ya Allah, berkatilah kami pada bulan Rejab dan Syaaban, dan sampaikanlah kami ke bulan Ramadan.',
    weak: 'Ramai orang berdoa begini bila Rejab bermula. Sanadnya lemah, maka ia dikongsi sebagai doa, bukan sabda Nabi ﷺ yang pasti.',
    close: 'Tutup',
  },
  id: {
    title: 'Hari ini awal Rajab',
    meaning: "Ya Allah, berkahilah kami di bulan Rajab dan Sya'ban, dan pertemukan kami dengan Ramadan.",
    weak: 'Banyak orang berdoa seperti ini saat Rajab tiba. Sanadnya lemah, jadi dibagikan sebagai doa, bukan sabda Nabi ﷺ yang pasti.',
    close: 'Tutup',
  },
}

export const rajabDuaWords = (appLang: string): RajabDuaWords => WORDS[appLang === 'ms' || appLang === 'id' ? appLang : 'en']
