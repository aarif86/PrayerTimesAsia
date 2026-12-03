import XCTest
import SwiftUI
@testable import PrayerTimesAsia

/// The share your rug rules (same moments and timing as web/tests/shareNudge.test.ts) and the share card.
final class ShareNudgeTests: XCTestCase {
    private let day = ShareNudges.day

    func testFirstRunSetsEarlierRugsAside() {
        let r = ShareNudges.record([:], finished: 2, baselined: false, now: 100) { "sg/rug\($0)" }
        XCTAssertTrue(r.values.allSatisfy { $0.done })
        XCTAssertNil(ShareNudges.due(r, now: 200, lastPromptAt: 0, enabled: true))
    }

    func testOnlyTheNewestFinishedRugIsOffered() {
        let r = ShareNudges.record([:], finished: 3, baselined: true, now: 100) { "sg/rug\($0)" }
        XCTAssertEqual(r["rug:3"]?.done, false)
        XCTAssertEqual(r["rug:3"]?.rugId, "sg/rug3")
        XCTAssertEqual(r["rug:1"]?.done, true)
        XCTAssertEqual(r["rug:2"]?.done, true)
        XCTAssertEqual(ShareNudges.due(r, now: 21 * 3600, lastPromptAt: 0, enabled: true)?.id, "rug:3")
    }

    func testFirstAskThenTwoRemindersThenStop() {
        var n = ShareNudges.make(id: "rug:1", rugId: "sg/heritage", now: 0)
        n = ShareNudges.afterShown(n, now: 0)
        XCTAssertEqual(n.nextAt, day)
        XCTAssertFalse(ShareNudges.isReminder(n))
        n = ShareNudges.afterShown(n, now: day)
        XCTAssertEqual(n.nextAt, day + 3 * day)
        XCTAssertTrue(ShareNudges.isReminder(n))
        XCTAssertFalse(n.done)
        n = ShareNudges.afterShown(n, now: 4 * day)
        XCTAssertTrue(n.done)
        XCTAssertNil(ShareNudges.due(["rug:1": n], now: 99 * day, lastPromptAt: 0, enabled: true))
    }

    func testSwitchOffAndTheGapBetweenCards() {
        let n = ShareNudges.make(id: "rug:1", rugId: "sg/heritage", now: 0)
        XCTAssertNil(ShareNudges.due(["rug:1": n], now: 10, lastPromptAt: 0, enabled: false))
        XCTAssertNil(ShareNudges.due(["rug:1": n], now: 10 * 3600, lastPromptAt: 0 + 1, enabled: true))
        XCTAssertNotNil(ShareNudges.due(["rug:1": n], now: 21 * 3600, lastPromptAt: 0, enabled: true))
    }

    func testPairNeverRepeatsTheLastOne() {
        var last: String? = "1-1"
        var seed = 7
        for _ in 0..<200 {
            let p = SharePair.next(after: last) { n in seed = (seed &* 31 &+ 11) % 9973; return seed % n }
            XCTAssertNotEqual(p.key, last)
            XCTAssertTrue((1...SharePair.heads).contains(p.head) && (1...SharePair.asks).contains(p.ask))
            last = p.key
        }
        // Even a stuck random source gives a different pair.
        XCTAssertNotEqual(SharePair.next(after: "1-1") { _ in 0 }.key, "1-1")
    }

    func testEveryEverydayRugHasACardAndSanctuaryRugsDoNot() {
        for r in RugCatalog.all {
            XCTAssertEqual(ShareCardData.info(for: r.id) != nil, !r.ramadan, r.id)
        }
        XCTAssertEqual(ShareCardData.info(for: "sg/marina-bay")?.name, "Marina Bay")
        XCTAssertEqual(ShareCardData.info(for: "my/royal-nusantara")?.name, "Masjid Putra")
    }

    func testWordsHaveNoColonsOrDashesAndTheButtonIsExact() {
        for lang in [RamadanContent.Lang.en, .ms, .id] {
            for key in AppWords.enLines.keys where key.hasPrefix("shareCard.") {
                let t = AppWords.text(key, lang, [:])
                XCTAssertFalse(t.contains(":") || t.contains("—") || t.contains("–") || t.contains(" - "), key)
            }
        }
        XCTAssertEqual(AppWords.text("shareCard.button", .en, [:]), "Let us pray on time, together")
        XCTAssertEqual(AppWords.text("shareCard.legal", .en, [:]),
                       "Our own drawing. Not affiliated with or endorsed by the places shown.")
    }

    @MainActor func testCardsDrawAtTheRightSizeForEveryRug() throws {
        let out = ProcessInfo.processInfo.environment["SHARE_CARD_OUT"]
        for r in RugCatalog.all where !r.ramadan {
            for size in ShareCardSize.allCases {
                let img = try XCTUnwrap(ShareCardMaker.picture(rug: r, size: size, pair: SharePair(head: 1, ask: 1)), r.id)
                XCTAssertEqual(img.size.width * img.scale, 1080, r.id)
                XCTAssertEqual(img.size.height * img.scale, size.height, r.id)
                if let out, let data = img.pngData() {
                    try FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
                    try data.write(to: URL(fileURLWithPath: out).appendingPathComponent("\(r.id.replacingOccurrences(of: "/", with: "-"))-\(size.rawValue).png"))
                }
            }
        }
    }
}
