import Foundation

/// The niat for joining two prayers (jamak) while travelling, Shafi'i. Short customary wordings.
/// The niat is in the heart; showing it is only to help. Same Arabic and Rumi lines as Android and web.
enum Niat {
    enum Duo { case zuhr, maghrib }
    struct Line { let prayer: Prayer; let rakaat: Int; let arabic: String; let rumi: String }

    private static let end = " لِلّٰهِ تَعَالَى"
    private static let endRumi = " lillahi ta'ala"

    private static func base(_ p: Prayer) -> (ar: String, rumi: String, rakaat: Int) {
        switch p {
        case .dhuhr: return ("أُصَلِّي فَرْضَ الظُّهْرِ رَكْعَتَيْنِ", "Usolli fardhaz zuhri rak'ataini", 2)
        case .asr: return ("أُصَلِّي فَرْضَ الْعَصْرِ رَكْعَتَيْنِ", "Usolli fardhal 'asri rak'ataini", 2)
        case .maghrib: return ("أُصَلِّي فَرْضَ الْمَغْرِبِ ثَلَاثَ رَكَعَاتٍ", "Usolli fardhal maghribi thalatha raka'atin", 3)
        default: return ("أُصَلِّي فَرْضَ الْعِشَاءِ رَكْعَتَيْنِ", "Usolli fardhal 'isyai rak'ataini", 2)
        }
    }

    /// The pair's two prayers in order, each with its own niat line.
    static func prayers(_ duo: Duo, _ choice: JoinChoice) -> [Line] {
        let early = choice == .early
        let ar = early ? "جَمْعَ تَقْدِيمٍ" : "جَمْعَ تَأْخِيرٍ"
        let rumi = early ? "jam'a taqdimin" : "jam'a ta'khirin"
        let ids: [Prayer] = duo == .zuhr ? [.dhuhr, .asr] : [.maghrib, .isha]
        return ids.map { p in
            let b = base(p)
            return Line(prayer: p, rakaat: b.rakaat, arabic: "\(b.ar) \(ar)\(end)", rumi: "\(b.rumi) \(rumi)\(endRumi)")
        }
    }

    /// "Niat to delay": made while the first prayer's time is open (Join later only).
    static func delay(_ duo: Duo) -> (arabic: String, rumi: String) {
        duo == .zuhr
            ? ("نَوَيْتُ تَأْخِيرَ الظُّهْرِ إِلَى الْعَصْرِ لِلّٰهِ تَعَالَى", "Nawaitu ta'khiraz zuhri ilal 'asri lillahi ta'ala")
            : ("نَوَيْتُ تَأْخِيرَ الْمَغْرِبِ إِلَى الْعِشَاءِ لِلّٰهِ تَعَالَى", "Nawaitu ta'khiral maghribi ilal 'isyai lillahi ta'ala")
    }
}
