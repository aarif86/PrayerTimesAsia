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

    // MARK: Fair calendar (count starts on install day)

    /// Days a person can still tick or fix: today and the 2 before.
    static let editWindowDays = 3

    /// Holy-site Ramadan rugs (Makkah, Madinah, Rawdah) can be previewed now. Earning them stays off until
    /// the owner says so. Previews, the line about the drawings and the pick UI never depend on this.
    static let ramadanEarningEnabled = false

    enum DayState: Equatable {
        /// Before the count started. Greyed, not tappable.
        case beforeStart
        /// Today or one of the 2 days before: can still be ticked.
        case open
        /// Older than the window: ticks are kept, nothing new.
        case closed
        /// After today.
        case future
    }

    /// Where a day sits in the fair calendar. Day keys are "yyyy-MM-dd", so text order is date order.
    static func dayState(_ key: String, today: String, start: String?) -> DayState {
        if key > today { return .future }
        if let start, key < start { return .beforeStart }
        let earliestOpen = CivilDay(today)?.adding(-(editWindowDays - 1)).key ?? today
        return key >= earliestOpen ? .open : .closed
    }

    /// The day the phone's clock says, but never earlier than a day already seen: a clock set backwards cannot reopen days.
    static func effectiveToday(clock: String, lastSeen: String?) -> String {
        guard let seen = lastSeen, let c = CivilDay(clock), seen <= c.adding(1).key else { return clock }
        return max(clock, seen)
    }

    /// The latest day seen, kept to stop a clock set back from reopening days. It is never more than a day ahead of the
    /// clock, so one wrong clock cannot lock real days: a value further ahead is dropped.
    static func nextLastSeen(clock: String, lastSeen: String?) -> String {
        guard let seen = lastSeen, let c = CivilDay(clock) else { return clock }
        let limit = c.adding(1).key
        if seen > limit { return clock }
        return max(seen, clock)
    }

    /// First day of the count: the first tick already made, or today for a new person.
    static func startDay(existingKeys: [String], today: String) -> String {
        existingKeys.min().map { min($0, today) } ?? today
    }

    /// One day's threads after the cap of 5 (only from `from`; earlier days keep what they wove).
    static func cappedThreads(_ raw: Double, day: String, from: String?) -> Double {
        if let from, day >= from { return min(Double(threadsPerDay), raw) }
        return raw
    }

    /// Can a rest day be set on this day: inside the window, or from today on.
    static func canSetRest(_ state: DayState) -> Bool { state == .open }

    // MARK: Choosing the next rug

    /// The rug woven at a position. A rug the person chose comes first; after that the usual order, skipping rugs already chosen.
    static func rug(at index: Int, order: [RugInfo], chosen: [String], all: [RugInfo]) -> RugInfo? {
        if index < chosen.count, let r = all.first(where: { $0.id == chosen[index] }) { return r }
        guard !order.isEmpty else { return nil }
        let used = Set(chosen.prefix(index))
        // Legacy people have no choices yet: the plain order, one rug after another.
        if chosen.isEmpty { return order[index % order.count] }
        let rest = order.filter { !used.contains($0.id) }
        let slot = max(0, index - chosen.count)
        return rest.isEmpty ? order[index % order.count] : rest[slot % rest.count]
    }

    /// Rugs that can be picked next. Home country rugs are open. Finishing one home country rug opens every country.
    /// A country with no rugs of its own has nothing to finish, so all are open.
    static func isOpen(_ rug: RugInfo, home: String?, finished: [RugInfo], order: [RugInfo]) -> Bool {
        let cc = (home ?? "").uppercased()
        let homeRugs = order.filter { $0.country == cc }
        if homeRugs.isEmpty { return true }
        if finished.contains(where: { $0.country == cc }) { return true }
        return rug.country == cc
    }

    /// The first `count` rugs finished, as the person wove them (chosen first, then the usual order).
    static func finishedRugs(count: Int, order: [RugInfo], chosen: [String], all: [RugInfo]) -> [RugInfo] {
        (0..<max(0, count)).compactMap { rug(at: $0, order: order, chosen: chosen, all: all) }
    }

    /// New choices after picking `pick` for position `index` (the rug after the finished ones). Earlier positions are frozen
    /// as they are now, so what was already woven never changes.
    static func choosing(_ pick: String, at index: Int, order: [RugInfo], chosen: [String], all: [RugInfo]) -> [String] {
        var out = (0..<index).compactMap { rug(at: $0, order: order, chosen: chosen, all: all)?.id }
        out.append(pick)
        return out
    }

    /// A random open rug that is not finished and not the one weaving now. Nil when nothing is left.
    static func surprise(open: [RugInfo], finished: [RugInfo], current: RugInfo?, pick: (Int) -> Int) -> RugInfo? {
        let ids = Set(finished.map(\.id))
        let pool = open.filter { !ids.contains($0.id) && $0.id != current?.id }
        guard !pool.isEmpty else { return nil }
        return pool[min(max(0, pick(pool.count)), pool.count - 1)]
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

    /// Does a day count toward the Ramadan rug. Rest days always count.
    static func ramadanDayCounts(prayed: Int, excused: Bool) -> Bool { excused || prayed >= threadsPerDay }

    /// Rug to grant when Ramadan ends: the pick, if it was made and enough days counted. Never grants twice.
    static func ramadanGrant(_ s: RamadanState) -> String? {
        guard s.ended, s.earned == nil, let pick = s.pick, s.counted >= s.required else { return nil }
        return pick
    }

    static func ramadanRugs(_ all: [RugInfo]) -> [RugInfo] { all.filter { $0.ramadan } }
}
