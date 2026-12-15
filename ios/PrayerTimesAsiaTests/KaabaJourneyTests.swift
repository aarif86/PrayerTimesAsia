import XCTest
@testable import PrayerTimesAsia

/// Same cases as Android's KaabaJourneyTest and KaabaGlobeTest (and web/tests for the tracker).
final class KaabaJourneyTests: XCTestCase {
    private let sg = Kaaba.Here(name: "Singapore", countryCode: "SG", coordinates: Coordinates(latitude: 1.3521, longitude: 103.8198))
    private let doha = Kaaba.Here(name: "Doha", countryCode: "QA", coordinates: Coordinates(latitude: 25.2731, longitude: 51.6081))
    private let jeddah = Kaaba.Here(name: "Jeddah", countryCode: "SA", coordinates: Coordinates(latitude: 21.6796, longitude: 39.1565))
    private let makkah = Kaaba.Here(name: "Makkah", countryCode: "SA", coordinates: Coordinates(latitude: 21.4229, longitude: 39.8262))
    private let hotel = Kaaba.Here(name: "Makkah", countryCode: "SA", coordinates: Coordinates(latitude: 21.43, longitude: 39.85))
    private let day = 86_400_000.0

    func testRunsFromHomeToTheKaaba() {
        var j = Kaaba.start(.umrah, from: sg, now: 0)
        XCTAssertTrue(j.isActive)
        XCTAssertGreaterThan(j.stops[0].km, 7000)
        XCTAssertEqual(Kaaba.hereAction(j, sg), .same)
        j = Kaaba.markHere(j, doha, now: day / 2)
        j = Kaaba.markHere(j, jeddah, now: day)
        XCTAssertEqual(j.stops.map(\.kind), [.start, .stop, .stop])
        XCTAssertEqual(Kaaba.hereAction(j, hotel), .stop)
        j = Kaaba.markHere(j, hotel, now: day * 1.2)
        XCTAssertEqual(Kaaba.hereAction(j, makkah), .haram)
        j = Kaaba.markHere(j, makkah, now: day * 1.3)
        XCTAssertEqual(Kaaba.hereAction(j, makkah), .kaaba)
        j = Kaaba.markHere(j, makkah, now: day * 1.4)
        XCTAssertEqual(j.doneAt, day * 1.4)
        XCTAssertEqual(j.last.kind, .kaaba)
        XCTAssertEqual(j.last.km, 0)
        XCTAssertEqual(j.last.coordinates, Geo.kaaba)
        XCTAssertTrue(j.arrived)
        XCTAssertEqual(Kaaba.progress(j), 1)
        let sum = Kaaba.summary(j, now: day * 2)
        XCTAssertEqual(sum.stops, 5)
        XCTAssertEqual(sum.countries, 3)
        XCTAssertEqual(sum.days, 2)
        XCTAssertGreaterThan(sum.qiblaTurned, 100)
        XCTAssertGreaterThan(sum.travelledKm, j.stops[0].km)
    }

    func testTakesBackTheLastStopButNeverTheStart() {
        var j = Kaaba.markHere(Kaaba.start(.hajj, from: sg, now: 0), doha, now: 1)
        j = Kaaba.undoLast(j)
        XCTAssertEqual(j.stops.count, 1)
        XCTAssertEqual(Kaaba.undoLast(j), j)
    }

    func testAsksOncePerNewCountryAndOnceOnReachingMakkah() {
        var j = Kaaba.start(.umrah, from: sg, now: 0)
        XCTAssertFalse(Kaaba.shouldAsk(j, sg))
        XCTAssertTrue(Kaaba.shouldAsk(j, doha))
        j = Kaaba.markAsked(j, "QA")
        XCTAssertFalse(Kaaba.shouldAsk(j, doha))
        j = Kaaba.markHere(j, jeddah, now: 1)
        XCTAssertTrue(Kaaba.shouldAsk(j, hotel))
        XCTAssertFalse(Kaaba.shouldAsk(nil, doha))
    }

    func testRoundsDistancesHonestly() {
        XCTAssertEqual(Kaaba.rounded(7234.4), .km(7230))
        XCTAssertEqual(Kaaba.rounded(73.6), .km(74))
        XCTAssertEqual(Kaaba.rounded(1.26), .km(1.3))
        XCTAssertEqual(Kaaba.rounded(0.213), .m(200))
        XCTAssertEqual(Kaaba.rounded(0.001), .m(50))
    }

    func testKeepsTheSameJsonAsTheWebApp() throws {
        let j = Kaaba.markHere(Kaaba.start(.umrah, from: sg, now: 0, id: "j1"), doha, now: 5)
        let text = String(decoding: try JSONEncoder().encode(j), as: UTF8.self)
        XCTAssertTrue(text.contains("\"kind\":\"umrah\""), text)
        XCTAssertTrue(text.contains("\"kind\":\"start\""), text)
        XCTAssertEqual(try JSONDecoder().decode(Kaaba.Journey.self, from: Data(text.utf8)), j)
    }

    func testSavedWithThePreferences() throws {
        var p = Preferences()
        p.kaabaJourneys = Kaaba.demo("jeddah", now: day * 3)
        let back = try JSONDecoder().decode(Preferences.self, from: JSONEncoder().encode(p))
        XCTAssertEqual(back.kaabaJourneys, p.kaabaJourneys)
    }

    func testDemoStepsStopWhereAsked() {
        XCTAssertEqual(Kaaba.demo(nil, now: day * 3), [])
        XCTAssertEqual(Kaaba.demo("jeddah", now: day * 3).first?.stops.count, 3)
        XCTAssertEqual(Kaaba.demo("done", now: day * 3).first?.arrived, true)
    }

    // MARK: The globe

    private let singapore = Coordinates(latitude: 1.3521, longitude: 103.8198)
    private let dohaAt = Coordinates(latitude: 25.2731, longitude: 51.6081)

    func testTurnsTheRouteToTheFront() {
        let v = KaabaGlobe.viewFor([singapore, dohaAt], size: 300)
        for c in [singapore, dohaAt, Geo.kaaba] {
            let p = KaabaGlobe.project(v, c)
            XCTAssertGreaterThan(p.front, 0.5)
            XCTAssertTrue((0...300).contains(p.x) && (0...300).contains(p.y))
        }
        // Singapore is east of Makkah, so it draws to the right of it.
        XCTAssertGreaterThan(KaabaGlobe.project(v, singapore).x, KaabaGlobe.project(v, Geo.kaaba).x)
    }

    func testFollowsTheGreatCircleEndToEnd() {
        let pts = KaabaGlobe.greatCircle(singapore, Geo.kaaba, steps: 10)
        XCTAssertEqual(pts.count, 11)
        XCTAssertEqual(pts[0].lon, 103.8198, accuracy: 1e-6)
        XCTAssertEqual(pts[10].lat, 21.422487, accuracy: 1e-6)
    }

    func testDrawsBeenSolidAndToGoDashed() {
        let v = KaabaGlobe.viewFor([singapore, dohaAt], size: 300)
        let r = KaabaGlobe.route(v, stops: [singapore, dohaAt], arrived: false)
        XCTAssertEqual(r.been.count, 1)
        XCTAssertEqual(r.toGo.count, 1)
        XCTAssertEqual(KaabaGlobe.route(v, stops: [singapore, dohaAt], arrived: true).been.count, 2)
        XCTAssertFalse(KaabaGlobe.grid(v).isEmpty)
    }

    func testKeepsNamesApart() {
        let v = KaabaGlobe.viewFor([singapore], size: 300)
        var labels = KaabaGlobe.Labels(v: v, size: 300)
        XCTAssertTrue(labels.fits(140, 150, 40, 10))
        XCTAssertFalse(labels.fits(145, 152, 40, 10))
        XCTAssertFalse(labels.fits(0, 10, 40, 10))
    }
}
