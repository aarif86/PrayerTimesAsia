package com.prayertimesasia.core

/**
 * The dua many Muslims make when Rajab begins. Shown only on 1 Rajab.
 *
 * Checked 10 Dec 2026. Narrated from Anas ibn Malik by Abdullah ibn Ahmad (Zawaid
 * al-Musnad 2346), at-Tabarani (al-Awsat 3939), al-Bayhaqi (Shuab al-Iman 3534),
 * Abu Nuaym (al-Hilyah 6/269) and al-Bazzar. The chain runs through Zaidah ibn Abi
 * ar-Ruqad and Ziyad an-Numayri, both weak. Graded da'if by adh-Dhahabi, an-Nawawi,
 * Ibn Rajab, al-Albani and Shuaib al-Arnaut. So it is offered as a dua people make,
 * never as a saying of the Prophet, and the card says its chain is weak.
 * Same text as web/src/core/rajabDua.ts. Arabic and BM/ID wait for a scholar read.
 */
object RajabDua {
    const val ARABIC = "اللَّهُمَّ بَارِكْ لَنَا فِي رَجَبٍ وَشَعْبَانَ وَبَلِّغْنَا رَمَضَانَ"

    data class Words(val title: String, val meaning: String, val weak: String, val close: String)

    fun words(lang: RamadanContent.Lang): Words = when (lang) {
        RamadanContent.Lang.MS -> Words(
            "Hari ini awal Rejab",
            "Ya Allah, berkatilah kami pada bulan Rejab dan Syaaban, dan sampaikanlah kami ke bulan Ramadan.",
            "Ramai orang berdoa begini bila Rejab bermula. Sanadnya lemah, maka ia dikongsi sebagai doa, bukan sabda Nabi ﷺ yang pasti.",
            "Tutup",
        )
        RamadanContent.Lang.ID -> Words(
            "Hari ini awal Rajab",
            "Ya Allah, berkahilah kami di bulan Rajab dan Sya'ban, dan pertemukan kami dengan Ramadan.",
            "Banyak orang berdoa seperti ini saat Rajab tiba. Sanadnya lemah, jadi dibagikan sebagai doa, bukan sabda Nabi ﷺ yang pasti.",
            "Tutup",
        )
        RamadanContent.Lang.EN -> Words(
            "Rajab begins today",
            "O Allah, bless us in Rajab and Sha'ban, and let us reach Ramadan.",
            "Many Muslims make this dua when Rajab begins. Its chain is weak, so we share it as a dua, not as a confirmed saying of the Prophet ﷺ.",
            "Close",
        )
    }
}
