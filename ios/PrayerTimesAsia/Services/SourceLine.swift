import Foundation

/// The plain source line under the prayer list: "Times from JAKIM, 2026 timetable · Grade A, Official".
/// Same words as the web and Android apps (data/app-words, keys source.line.* and nudge.*).
extension AppModel {
    func sourceLine(_ day: PrayerDay) -> String {
        let authority: String
        switch day.grade {
        case .official: authority = officialSource?.authority ?? method.shortName
        case .masjid, .community: authority = day.mosqueName ?? method.shortName
        default: authority = method.shortName
        }
        let base: String
        switch timeKind(day) {
        case .published: base = W("source.line.published", ["authority": authority, "year": day.year])
        case .masjid: base = W("source.line.masjid", ["authority": authority])
        case .formula: base = W("source.line.worked", ["authority": authority])
        case .calculated: base = W("source.line.worked", ["authority": method.name])
        }
        if let missing = missingTableAuthority(day) {
            return "\(base) · \(W("source.noTable", ["authority": missing]))"
        }
        if day.grade == .calculated { return "\(base) · \(W("source.notChecked"))" }
        // The letter carries its word, so a D or an F never reads like a failing mark.
        return "\(base) · \(W("source.gradeWord", ["grade": day.grade.rawValue, "name": day.grade.title]))"
    }

    /// The authority whose published timetable doesn't cover this day yet (not published,
    /// or not downloaded), so the day is worked out with its method. Nil otherwise.
    func missingTableAuthority(_ day: PrayerDay) -> String? {
        guard day.grade == .calculated, let source = officialSource else { return nil }
        return source.authority
    }

    /// "Maghrib +2 min, set by you" for each prayer the person moved.
    func nudgeNotes(_ day: PrayerDay) -> [String] {
        Nudge.prayers.compactMap { p in
            guard let m = day.nudged[p], m != 0 else { return nil }
            return W("nudge.line", ["name": p.name(naming), "n": Nudge.label(m)])
        }
    }
}
