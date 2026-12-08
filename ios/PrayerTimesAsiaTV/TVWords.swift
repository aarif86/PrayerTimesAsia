import Foundation

/// The few words on the TV screens, in English, Malay and Indonesian. The TV follows the language set on the Apple TV.
/// Malay and Indonesian are first drafts that still need a native read before release.
enum TVWords {
    enum Lang { case en, ms, id }

    static var lang: Lang {
        switch Locale.preferredLanguages.first?.prefix(2).lowercased() {
        case "ms": .ms
        case "id", "in": .id
        default: .en
        }
    }

    private static let table: [String: (en: String, ms: String, id: String)] = [
        "setup": ("Set up from your phone", "Sediakan dari telefon anda", "Atur dari ponsel Anda"),
        "step1": ("1. Scan the picture with your phone camera.", "1. Imbas gambar dengan kamera telefon anda.", "1. Pindai gambar dengan kamera ponsel Anda."),
        "step2": ("2. Choose your place.", "2. Pilih tempat anda.", "2. Pilih tempat Anda."),
        "step3": ("3. Tap send. This screen will change by itself.", "3. Tekan hantar. Skrin ini akan berubah sendiri.", "3. Ketuk kirim. Layar ini akan berubah sendiri."),
        "offline": ("No internet right now. Trying again.", "Tiada internet sekarang. Mencuba lagi.", "Tidak ada internet saat ini. Mencoba lagi."),
        "useSG": ("Use Singapore for now", "Guna Singapura buat sementara", "Pakai Singapura dulu"),
        "back": ("Back", "Kembali", "Kembali"),
        "orType": ("or open prayertimes.asia/tv and type this code", "atau buka prayertimes.asia/tv dan taip kod ini", "atau buka prayertimes.asia/tv dan ketik kode ini"),
        "until": ("until", "sehingga", "hingga"),
        "change": ("Change place from my phone", "Tukar tempat dari telefon saya", "Ganti tempat dari ponsel saya"),
        "iftar": ("Iftar", "Iftar", "Iftar"),
    ]

    static func t(_ key: String) -> String {
        guard let row = table[key] else { return key }
        switch lang {
        case .en: return row.en
        case .ms: return row.ms
        case .id: return row.id
        }
    }

    /// "Calculated on this TV with X. Follow your local religious authority."
    static func footer(method: String) -> String {
        switch lang {
        case .en: return "Calculated on this TV with \(method). Follow your local religious authority."
        case .ms: return "Dikira pada TV ini dengan \(method). Ikut pihak berkuasa agama tempatan anda."
        case .id: return "Dihitung di TV ini dengan \(method). Ikuti otoritas agama setempat Anda."
        }
    }
}
