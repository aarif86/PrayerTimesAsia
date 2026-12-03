import Foundation

/// The ten stressed sunnah rawatib (Shafi'i), shown quietly under each prayer when Show more is open.
/// Fajr 2 before, Dhuhr 2 before and 2 after, Maghrib 2 after, Isha 2 after. No Witir, no 4 before Asr,
/// no extras. Optional, and a missed one is never shown or counted anywhere.
///
/// Same rules and data as web/src/core/sunnah.ts. Sources checked on sunnah.com: Sahih al-Bukhari 1180
/// and 1181 (Ibn Umar, ten rakat), Sahih Muslim 725a (Aisha, two rakat of dawn). Malay and Indonesian
/// lines need a native read.
enum Sunnah {
    enum ID: String, CaseIterable, Codable, Sendable {
        case fajrBefore = "fajr-before"
        case dhuhrBefore = "dhuhr-before"
        case dhuhrAfter = "dhuhr-after"
        case maghribAfter = "maghrib-after"
        case ishaAfter = "isha-after"
    }

    struct Group: Identifiable, Hashable, Sendable {
        let id: Sunnah.ID
        let prayer: Prayer
        let isBefore: Bool
        let rakaat: Int
        /// Key of the one line that says what it is (Core/AppWordsData.swift).
        var descriptionKey: String {
            switch id {
            case .fajrBefore: "sunnah.fajrBefore"
            case .dhuhrBefore: "sunnah.dhuhrBefore"
            case .dhuhrAfter: "sunnah.dhuhrAfter"
            case .maghribAfter: "sunnah.maghribAfter"
            case .ishaAfter: "sunnah.ishaAfter"
            }
        }
        /// "Before 2" or "After 2".
        var chipKey: String { isBefore ? "sunnah.before" : "sunnah.after" }
    }

    static let all: [Group] = [
        Group(id: .fajrBefore, prayer: .fajr, isBefore: true, rakaat: 2),
        Group(id: .dhuhrBefore, prayer: .dhuhr, isBefore: true, rakaat: 2),
        Group(id: .dhuhrAfter, prayer: .dhuhr, isBefore: false, rakaat: 2),
        Group(id: .maghribAfter, prayer: .maghrib, isBefore: false, rakaat: 2),
        Group(id: .ishaAfter, prayer: .isha, isBefore: false, rakaat: 2),
    ]

    static func groups(for prayer: Prayer) -> [Group] { all.filter { $0.prayer == prayer } }

    /// A sunnah is worth half a thread on the prayer rug, doubled in Ramadan.
    /// A missed one weaves nothing and is never shown.
    static let threadValue = 0.5

    static func dayThreads(done: Int, ramadan: Bool) -> Double {
        Double(max(0, min(all.count, done))) * threadValue * (ramadan ? 2 : 1)
    }

    struct Hadith: Sendable {
        let arabic: String
        /// Exact words as on sunnah.com, English; Malay and Indonesian are plain translations.
        let quote: [String: String]
        /// The rest in plain words, not a quotation. Empty when none.
        let plain: [String: String]
        let source: [String: String]
        /// Where to check it.
        let ref: String
    }

    /// Fajr leans on Aisha, the other four on Ibn Umar's ten rakat.
    static let fajrHadith = Hadith(
        arabic: "رَكْعَتَا الْفَجْرِ خَيْرٌ مِنَ الدُّنْيَا وَمَا فِيهَا",
        quote: [
            "en": "The two rak’ahs at dawn are better than this world and what it contains.",
            "ms": "Dua rakaat sebelum Subuh lebih baik daripada dunia dan segala isinya.",
            "id": "Dua rakaat fajar lebih baik daripada dunia dan seisinya.",
        ],
        plain: [:],
        source: [
            "en": "The Prophet ﷺ, narrated by Aisha in Sahih Muslim",
            "ms": "Sabda Nabi ﷺ, riwayat Aisyah dalam Sahih Muslim",
            "id": "Sabda Nabi ﷺ, riwayat Aisyah dalam Sahih Muslim",
        ],
        ref: "Sahih Muslim 725a")

    static let tenHadith = Hadith(
        arabic: "حَفِظْتُ مِنَ النَّبِيِّ صلى الله عليه وسلم عَشْرَ رَكَعَاتٍ",
        quote: [
            "en": "I remember ten Rakat of Nawafil from the Prophet",
            "ms": "Saya menghafal sepuluh rakaat solat sunat daripada Nabi",
            "id": "Saya menghafal sepuluh rakaat shalat sunnah dari Nabi",
        ],
        plain: [
            "en": "Two before Dhuhr, two after it, two after Maghrib, two after Isha and two before Fajr.",
            "ms": "Dua sebelum Zohor, dua selepasnya, dua selepas Maghrib, dua selepas Isyak dan dua sebelum Subuh.",
            "id": "Dua sebelum Zuhur, dua sesudahnya, dua sesudah Maghrib, dua sesudah Isya dan dua sebelum Subuh.",
        ],
        source: [
            "en": "Ibn Umar, in Sahih al-Bukhari",
            "ms": "Ibn Umar, dalam Sahih al-Bukhari",
            "id": "Ibn Umar, dalam Sahih al-Bukhari",
        ],
        ref: "Sahih al-Bukhari 1180 and 1181")

    static func hadith(for prayer: Prayer) -> Hadith { prayer == .fajr ? fajrHadith : tenHadith }
}
