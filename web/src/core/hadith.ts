/**
 * Short hadith and ayat shown around the app, chosen by Ustaz Aarif Raziff.
 * Every hadith was checked on sunnah.com (reference and grade below). Same text
 * in ios Core/HadithContent.swift and android core HadithContent.kt.
 *
 * People who want a clean app turn them off in Settings, Hadith, or close any
 * one with its ✕.
 */

export type HadithId =
  | 'fixedTimes' | 'coolPrayers' | 'syuruk' | 'river' | 'illness'
  | 'fajrRakaat' | 'nightPrayer' | 'whiteDays' | 'monThu' | 'azan' | 'iftar'
  | 'falakJibril' | 'falakDawn' | 'falakFeet' | 'lastThird'

type Words = { en: string; ms: string; id: string }

export interface Hadith {
  id: HadithId
  arabic: string
  meaning: Words
  /** Who said it and who narrated it, in a few words. */
  source: Words
  /** Where to check it, e.g. "Sahih al Bukhari 574". Not shown, kept for review. */
  ref: string
}

const prophet = (book: Words): Words => ({
  en: `The Prophet ﷺ, narrated by ${book.en}`,
  ms: `Sabda Nabi ﷺ, riwayat ${book.ms}`,
  id: `Sabda Nabi ﷺ, riwayat ${book.id}`,
})
/** Outside al Bukhari and Muslim the card names the grade too, e.g. "narrated by at Tirmidhi, hasan". */
const graded = (book: Words, en: string, ms: string, id: string): Words => ({ en: `${book.en}, ${en}`, ms: `${book.ms}, ${ms}`, id: `${book.id}, ${id}` })
const BUKHARI: Words = { en: 'al Bukhari', ms: 'al Bukhari', id: 'al Bukhari' }
const MUSLIM: Words = { en: 'Muslim', ms: 'Muslim', id: 'Muslim' }
const TIRMIDHI: Words = { en: 'at Tirmidhi', ms: 'at Tirmizi', id: 'at Tirmidzi' }
const ABU_DAWUD: Words = { en: 'Abu Dawud', ms: 'Abu Daud', id: 'Abu Dawud' }

export const HADITH: Record<HadithId, Hadith> = {
  fixedTimes: {
    id: 'fixedTimes',
    arabic: 'إِنَّ ٱلصَّلَوٰةَ كَانَتْ عَلَى ٱلْمُؤْمِنِينَ كِتَٰبًا مَّوْقُوتًا',
    meaning: {
      en: 'Prayer has been set for the believers at fixed times.',
      ms: 'Sesungguhnya solat itu kewajipan yang ditentukan waktunya ke atas orang beriman.',
      id: 'Sesungguhnya salat itu kewajiban yang ditentukan waktunya atas orang beriman.',
    },
    source: { en: 'Surah an Nisa, ayah 103', ms: 'Surah an Nisa, ayat 103', id: 'Surah an Nisa, ayat 103' },
    ref: 'Quran 4:103',
  },
  coolPrayers: {
    id: 'coolPrayers',
    arabic: 'مَنْ صَلَّى الْبَرْدَيْنِ دَخَلَ الْجَنَّةَ',
    meaning: {
      en: 'Whoever prays the two cool prayers, Fajr and Asr, will enter Paradise.',
      ms: 'Sesiapa yang solat dua waktu sejuk, Subuh dan Asar, akan masuk syurga.',
      id: 'Siapa yang salat dua waktu sejuk, Subuh dan Asar, akan masuk surga.',
    },
    source: prophet(BUKHARI),
    ref: 'Sahih al Bukhari 574',
  },
  syuruk: {
    id: 'syuruk',
    arabic: 'لاَ صَلاَةَ بَعْدَ الصُّبْحِ حَتَّى تَرْتَفِعَ الشَّمْسُ',
    meaning: {
      en: 'No prayer after Fajr until the sun has risen. Sunrise is when Fajr time ends. It is not a prayer.',
      ms: 'Tiada solat selepas Subuh sehingga matahari naik. Syuruk ialah waktu matahari terbit, tamatnya waktu Subuh. Ia bukan waktu solat.',
      id: 'Tidak ada salat setelah Subuh hingga matahari naik. Syuruk adalah terbit matahari, saat waktu Subuh berakhir. Ia bukan waktu salat.',
    },
    source: prophet(BUKHARI),
    ref: 'Sahih al Bukhari 586',
  },
  river: {
    id: 'river',
    arabic: 'فَذَلِكَ مِثْلُ الصَّلَوَاتِ الْخَمْسِ يَمْحُو اللَّهُ بِهَا الْخَطَايَا',
    meaning: {
      en: 'Like a river at your door you bathe in five times a day. That is like the five prayers. Allah wipes away sins with them.',
      ms: 'Seperti sungai di depan pintu yang kamu mandi lima kali sehari. Begitulah solat lima waktu, Allah menghapuskan dosa dengannya.',
      id: 'Seperti sungai di depan pintu yang kamu mandi lima kali sehari. Begitulah salat lima waktu, Allah menghapus dosa dengannya.',
    },
    source: prophet(BUKHARI),
    ref: 'Sahih al Bukhari 528',
  },
  illness: {
    id: 'illness',
    arabic: 'إِذَا مَرِضَ الْعَبْدُ أَوْ سَافَرَ كُتِبَ لَهُ مِثْلُ مَا كَانَ يَعْمَلُ مُقِيمًا صَحِيحًا',
    meaning: {
      en: 'When a servant falls ill or travels, he gets the reward of what he used to do when well and at home.',
      ms: 'Apabila seseorang sakit atau bermusafir, ditulis baginya pahala seperti amalannya ketika sihat dan bermukim.',
      id: 'Apabila seorang hamba sakit atau bepergian, dicatat baginya pahala seperti amalannya ketika sehat dan bermukim.',
    },
    source: prophet(BUKHARI),
    ref: 'Sahih al Bukhari 2996',
  },
  fajrRakaat: {
    id: 'fajrRakaat',
    arabic: 'رَكْعَتَا الْفَجْرِ خَيْرٌ مِنَ الدُّنْيَا وَمَا فِيهَا',
    meaning: {
      en: 'The two rakaat of Fajr are better than the world and all in it.',
      ms: 'Dua rakaat sebelum Subuh lebih baik daripada dunia dan segala isinya.',
      id: 'Dua rakaat sebelum Subuh lebih baik daripada dunia dan seisinya.',
    },
    source: prophet(MUSLIM),
    ref: 'Sahih Muslim 725a',
  },
  nightPrayer: {
    id: 'nightPrayer',
    arabic: 'أَفْضَلُ الصَّلاَةِ بَعْدَ الْفَرِيضَةِ صَلاَةُ اللَّيْلِ',
    meaning: {
      en: 'The best prayer after the obligatory prayers is the night prayer.',
      ms: 'Solat paling utama selepas solat fardhu ialah solat malam.',
      id: 'Salat paling utama setelah salat fardu adalah salat malam.',
    },
    source: prophet(MUSLIM),
    ref: 'Sahih Muslim 1163a',
  },
  whiteDays: {
    id: 'whiteDays',
    arabic: 'صَوْمُ ثَلاَثَةِ أَيَّامٍ صَوْمُ الدَّهْرِ كُلِّهِ',
    meaning: {
      en: 'Fasting three days a month is like fasting the whole year.',
      ms: 'Puasa tiga hari sebulan seperti berpuasa sepanjang tahun.',
      id: 'Puasa tiga hari setiap bulan seperti puasa sepanjang tahun.',
    },
    source: prophet(BUKHARI),
    ref: 'Sahih al Bukhari 1979',
  },
  monThu: {
    id: 'monThu',
    arabic: 'تُعْرَضُ الأَعْمَالُ يَوْمَ الاِثْنَيْنِ وَالْخَمِيسِ فَأُحِبُّ أَنْ يُعْرَضَ عَمَلِي وَأَنَا صَائِمٌ',
    meaning: {
      en: 'Deeds are shown on Monday and Thursday, and I love that mine are shown while I am fasting.',
      ms: 'Amalan dibentangkan pada hari Isnin dan Khamis, dan aku suka amalanku dibentangkan ketika aku berpuasa.',
      id: 'Amal diperlihatkan pada hari Senin dan Kamis, dan aku suka amalku diperlihatkan saat aku berpuasa.',
    },
    source: prophet(graded(TIRMIDHI, 'hasan', 'hasan', 'hasan')),
    ref: 'Jami at Tirmidhi 747 (Hasan)',
  },
  azan: {
    id: 'azan',
    arabic: 'إِذَا سَمِعْتُمُ النِّدَاءَ فَقُولُوا مِثْلَ مَا يَقُولُ الْمُؤَذِّنُ',
    meaning: {
      en: 'When you hear the azan, say what the muazzin says.',
      ms: 'Apabila kamu mendengar azan, ucapkanlah seperti yang diucapkan muazzin.',
      id: 'Apabila kalian mendengar azan, ucapkanlah seperti yang diucapkan muazin.',
    },
    source: prophet(BUKHARI),
    ref: 'Sahih al Bukhari 611',
  },
  iftar: {
    id: 'iftar',
    arabic: 'مَنْ فَطَّرَ صَائِمًا كَانَ لَهُ مِثْلُ أَجْرِهِ',
    meaning: {
      en: 'Whoever gives iftar to a fasting person gets the same reward as him.',
      ms: 'Sesiapa memberi makan orang berbuka, dia mendapat pahala seperti orang itu.',
      id: 'Siapa yang memberi makan orang berbuka, ia mendapat pahala seperti orang itu.',
    },
    source: prophet(graded(TIRMIDHI, 'sahih', 'sahih', 'shahih')),
    ref: 'Jami at Tirmidhi 807 (Sahih)',
  },
  falakJibril: {
    id: 'falakJibril',
    arabic: 'الْوَقْتُ فِيمَا بَيْنَ هَذَيْنِ الْوَقْتَيْنِ',
    meaning: {
      en: 'Jibril led me in prayer at the Kaaba on two days. The time is between these two times.',
      ms: 'Jibril mengimamiku di Kaabah selama dua hari. Waktunya ialah antara dua waktu ini.',
      id: 'Jibril mengimamiku di Kakbah selama dua hari. Waktunya adalah di antara dua waktu ini.',
    },
    source: prophet(graded(ABU_DAWUD, 'hasan sahih', 'hasan sahih', 'hasan shahih')),
    ref: 'Sunan Abi Dawud 393 (Hasan Sahih, al Albani). Also Jami at Tirmidhi 149',
  },
  falakDawn: {
    id: 'falakDawn',
    arabic: 'لَا يَغُرَّنَّكُمْ أَذَانُ بِلَالٍ وَلَا هَذَا الْبَيَاضُ حَتَّى يَسْتَطِيرَ هَكَذَا',
    meaning: {
      en: 'Do not let the azan of Bilal or this upright whiteness fool you, until the light spreads out like this.',
      ms: 'Jangan kamu tertipu oleh azan Bilal dan cahaya putih yang tegak ini, sehingga cahaya itu melebar begini.',
      id: 'Jangan kalian tertipu oleh azan Bilal dan cahaya putih yang tegak ini, sampai cahaya itu melebar seperti ini.',
    },
    source: prophet(MUSLIM),
    ref: 'Sahih Muslim 1094b',
  },
  lastThird: {
    id: 'lastThird',
    arabic: 'مَنْ يَدْعُونِي فَأَسْتَجِيبَ لَهُ',
    meaning: {
      en: 'Our Lord comes down to the lowest heaven when the last third of the night remains, and says, who calls on Me so I may answer him?',
      ms: 'Tuhan kita turun ke langit dunia ketika tinggal sepertiga malam terakhir, lalu berfirman, siapa yang berdoa kepada-Ku, nescaya Aku perkenankan.',
      id: 'Tuhan kita turun ke langit dunia ketika tersisa sepertiga malam terakhir, lalu berfirman, siapa yang berdoa kepada-Ku, niscaya Aku kabulkan.',
    },
    source: prophet(BUKHARI),
    ref: 'Sahih al Bukhari 1145 (also Sahih Muslim 758a). Arabic is the clause quoted from the full hadith',
  },
  falakFeet: {
    id: 'falakFeet',
    arabic: 'كَانَ قَدْرُ صَلَاةِ رَسُولِ اللَّهِ ﷺ الظُّهْرَ فِي الصَّيْفِ ثَلَاثَةَ أَقْدَامٍ إِلَى خَمْسَةِ أَقْدَامٍ',
    meaning: {
      en: 'The shadow when the Prophet ﷺ prayed Dhuhr in summer was three to five feet, and in winter five to seven feet.',
      ms: 'Ukuran bayang ketika Rasulullah ﷺ solat Zohor pada musim panas ialah tiga hingga lima tapak kaki, dan pada musim sejuk lima hingga tujuh tapak kaki.',
      id: 'Ukuran bayangan ketika Rasulullah ﷺ salat Zuhur pada musim panas adalah tiga sampai lima telapak kaki, dan pada musim dingin lima sampai tujuh telapak kaki.',
    },
    source: { en: 'Ibn Masud, narrated by Abu Dawud, sahih', ms: 'Ibn Masud, riwayat Abu Daud, sahih', id: 'Ibnu Masud, riwayat Abu Dawud, shahih' },
    ref: 'Sunan Abi Dawud 400 (Sahih, al Albani)',
  },
}

/** The one line added under an alert, e.g. “When you hear the azan, say what the muazzin says.” al Bukhari */
export function hadithAlertLine(id: HadithId, lang: keyof Words): string {
  const h = HADITH[id]
  const book = h.source[lang].replace(/^.*?(narrated by|riwayat) /, '')
  return `“${h.meaning[lang]}” ${book}`
}
