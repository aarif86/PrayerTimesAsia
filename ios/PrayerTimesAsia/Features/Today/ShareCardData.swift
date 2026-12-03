import Foundation

/// What one rug says on its share card. The place name is the real place the rug draws (or the design name
/// where there is no landmark). Never a logo, never the Merlion, "Marina Bay" only.
struct ShareCardInfo: Equatable {
    enum Glow { case gold, teal, coral, amber }
    /// Word key for the set label, such as "shareCard.setSg".
    let setKey: String
    let number: Int
    let total: Int
    let name: String
    let glow: Glow
}

enum ShareCardData {
    /// Everyday rugs only. The Ramadan sanctuary rugs are held back, so they have no card and no share button.
    static func info(for rugID: String) -> ShareCardInfo? {
        switch rugID {
        case "sg/heritage": return ShareCardInfo(setKey: "shareCard.setSg", number: 1, total: 3, name: "Masjid Sultan", glow: .gold)
        case "sg/marina-bay": return ShareCardInfo(setKey: "shareCard.setSg", number: 2, total: 3, name: "Marina Bay", glow: .gold)
        case "sg/garden-city": return ShareCardInfo(setKey: "shareCard.setSg", number: 3, total: 3, name: "Gardens by the Bay", glow: .gold)
        case "my/modern-malaysia": return ShareCardInfo(setKey: "shareCard.setMy", number: 1, total: 3, name: "Petronas Twin Towers", glow: .teal)
        case "my/royal-nusantara": return ShareCardInfo(setKey: "shareCard.setMy", number: 2, total: 3, name: "Masjid Putra", glow: .teal)
        case "my/garden-nusantara": return ShareCardInfo(setKey: "shareCard.setMy", number: 3, total: 3, name: "Garden of Nusantara", glow: .teal)
        case "id/batik": return ShareCardInfo(setKey: "shareCard.setId", number: 1, total: 3, name: "Batik", glow: .coral)
        case "id/islamic": return ShareCardInfo(setKey: "shareCard.setId", number: 2, total: 3, name: "Masjid Istiqlal", glow: .coral)
        case "id/tropical": return ShareCardInfo(setKey: "shareCard.setId", number: 3, total: 3, name: "Tropical", glow: .coral)
        case "bn/abode-of-peace": return ShareCardInfo(setKey: "shareCard.setBn", number: 1, total: 1, name: "Omar Ali Saifuddien Mosque", glow: .amber)
        default: return nil
        }
    }
}
