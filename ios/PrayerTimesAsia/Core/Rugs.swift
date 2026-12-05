import Foundation

/// The prayer rug in the tracker: every prayer ticked weaves a thread, on time or made up. A rest day
/// (haid or nifas) weaves a soft gold thread for each of the five. A missed prayer never unweaves
/// anything. 150 threads finish one rug, about 30 full days. Finished rugs go to a private collection
/// kept on the phone. Pure functions only.
///
/// Same rules as web/src/core/rugs.ts. The pictures and the list (RugsData.swift) come from
/// web/src/assets/rugs through tools/build_ios_rugs.py.
struct RugInfo: Identifiable, Hashable, Sendable {
    let id: String
    let country: String
    /// Name of the picture in the app, without ".webp".
    let resource: String
    let name: String
    let note: String
    /// Ramadan editions are never part of the everyday order.
    let ramadan: Bool
}

enum Rugs {
    static let threadsPerRug = 150
    static let threadsPerDay = 5

    /// Countries with rugs ready, then the order the rest follow. Countries not listed come after, A to Z.
    static let countryOrder = ["SG", "MY", "ID", "BN"]

    /// The order rugs are woven in: the user's country first, then the rest by `countryOrder`. Stable, never reshuffled.
    static func order(_ all: [RugInfo], country: String?) -> [RugInfo] {
        let cc = (country ?? "").uppercased()
        let everyday = all.filter { !$0.ramadan }
        func rank(_ c: String) -> Int { c == cc ? -1 : (countryOrder.firstIndex(of: c) ?? 100) }
        var countries: [String] = []
        for r in everyday where !countries.contains(r.country) { countries.append(r.country) }
        countries.sort { rank($0) != rank($1) ? rank($0) < rank($1) : $0 < $1 }
        return countries.flatMap { c in everyday.filter { $0.country == c } }
    }

    /// Threads one day weaves. Rest days weave all five.
    static func dayThreads(prayed: Int, excused: Bool) -> Int {
        excused ? threadsPerDay : min(threadsPerDay, max(0, prayed))
    }

    struct Progress: Equatable {
        /// Rugs finished so far, which are in the collection.
        var finished: Int
        /// Threads woven into the rug in progress, 0 to 149.
        var woven: Int
        /// 0 to 1.
        var fraction: Double
    }

    /// Half threads (sunnah) count toward the next whole thread: 149.5 is still 149 woven.
    static func progress(totalThreads: Double) -> Progress {
        let t = max(0, totalThreads).rounded(.down)
        let per = Double(threadsPerRug)
        let into = t.truncatingRemainder(dividingBy: per)
        return Progress(finished: Int(t / per), woven: Int(into), fraction: into / per)
    }

    /// Which rug sits at a position in the order. After the last one the collection starts over, so it never runs dry.
    static func rug(at index: Int, in order: [RugInfo]) -> RugInfo? {
        order.isEmpty ? nil : order[index % order.count]
    }

    // MARK: Ramadan editions
    //
    // Ramadan rugs are not woven thread by thread. A user picks one to work toward, and it is
    // unlocked only on the last day of Ramadan, like an achievement. A day counts when all five
    // prayers are ticked (on time or made up) or it is a rest day (haid, nifas). Nothing here
    // ever shames a miss: a user who falls short simply sees no new rug.

    /// Days of Ramadan that must count to earn the rug (of 29 or 30). One easy number to change.
    static let ramadanRequiredDays = 20

    /// From this Ramadan night on, the pick is locked in, so nobody swaps rugs at the finish line.
    static let ramadanPickLockNight = 21

    struct RamadanState: Equatable {
        /// Hijri year as text, the key for picks and earned rugs ("1448").
        var year: String
        /// Days of this Ramadan that count so far.
        var counted: Int
        /// Days needed.
        var required: Int
        /// The last day of Ramadan, when the rug unlocks.
        var lastDay: String
        /// Today is the last day or later, so it can be settled.
        var ended: Bool
        /// The pick may still be changed.
        var canPick: Bool
        /// Rug id picked for this year, or nil.
        var pick: String?
        /// Rug id earned this year, or nil.
        var earned: String?
    }

    /// Is the pick locked. From Ramadan night 21 on, and after Ramadan. Inside Ramadan a missing night number
    /// (the 30th day of a 30 day month has none) counts as locked, so nobody picks on the last day and
    /// gets the rug at once. Syaaban, before Ramadan, is open.
    static func pickLocked(phase: Season.Phase, night: Int?) -> Bool {
        switch phase {
        case .syaaban: return (night ?? 0) >= ramadanPickLockNight
        case .ramadan: return night.map { $0 >= ramadanPickLockNight } ?? true
        default: return true
        }
    }

    /// Does a day count toward the Ramadan rug. Rest days always count.
    static func ramadanDayCounts(prayed: Int, excused: Bool) -> Bool { excused || prayed >= threadsPerDay }

    /// Rug to grant when Ramadan ends: the pick, if it was made and enough days counted. Never grants twice.
    static func ramadanGrant(_ s: RamadanState) -> String? {
        guard s.ended, s.earned == nil, let pick = s.pick, s.counted >= s.required else { return nil }
        return pick
    }

    static func ramadanRugs(_ all: [RugInfo]) -> [RugInfo] { all.filter { $0.ramadan } }
}
