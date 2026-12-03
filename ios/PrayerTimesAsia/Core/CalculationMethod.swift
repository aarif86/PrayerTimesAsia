import Foundation

/// The parameters one authority uses to turn the sun's position into prayer times.
///
/// Every time the engine produces is `ceil(astronomical time + offset)` to the
/// minute. The offsets are each authority's precautionary minutes (ihtiyat). For
/// MUIS and JAKIM they were fitted against the full 2026 official timetables
/// (tools/validate_official.py): for MUIS the offline calculation is never earlier
/// than the official time (prayers up to 2 minutes later, sunrise up to 1 earlier);
/// for JAKIM, whose zones each use their own reference point, it is within about
/// 2 minutes and errs late.
/// When online, OfficialTimetables replaces the calculation with the exact table.
/// The rule for nights when the sun barely gets below the twilight angle.
/// `fallback` (the original rule) only steps in when the angle is never reached:
/// one seventh of the night. `angle`, `seventh` and `middle` cap Fajr and Isha at
/// that share of the night every day. `moonsighting` is the Moonsighting
/// Committee's seasonal rule. Same as the web and Android engines.
enum HighLatitudeRule: String, Sendable, Hashable {
    case fallback, angle, seventh, middle, moonsighting
}

struct CalculationMethod: Identifiable, Hashable, Sendable {
    let id: String
    /// Long name, e.g. "MUIS · Singapore".
    let name: String
    /// Short label for chips, e.g. "MUIS".
    let shortName: String
    var fajrAngle: Double
    /// Sun depression for Isha. Nil when Isha is a fixed interval after Maghrib.
    var ishaAngle: Double?
    /// Minutes after Maghrib, used instead of `ishaAngle` (Umm al-Qura, Qatar).
    let ishaInterval: Double?
    /// Ramadan override for `ishaInterval` (Umm al-Qura uses 120).
    let ramadanIshaInterval: Double?
    /// Sun depression for Maghrib. Nil means at sunset (Jafari uses 4.5°).
    let maghribAngle: Double?
    /// Precautionary minutes added before rounding up.
    let offsets: [Prayer: Double]
    /// True when the angles and offsets reproduce an authority's own published
    /// timetable; false for widely used international conventions.
    let matchesOfficialTable: Bool
    let note: String
    /// What to do on nights when twilight barely ends (far north or south in
    /// summer). See HighLatitudeRule. Countries can set their own (Countries.swift).
    var highLatitude: HighLatitudeRule = .fallback
    /// Replaces `offsets` for these prayers at or north of `northFromLatitude` (the Kazakhstan board's own rule).
    var northOffsets: [Prayer: Double] = [:]
    /// Fajr and Isha angles that change with place: [latitude, longitude, fajr, isha] for each city of the
    /// authority's timetable. The nearest one replaces fajrAngle and ishaAngle (FIANZ uses different angles across New Zealand).
    var nearestAngles: [[Double]] = []

    /// The method with the angles of the nearest city in nearestAngles. Same as localAngles() in the web engine.
    func localAngles(latitude lat: Double, longitude lng: Double) -> CalculationMethod {
        guard !nearestAngles.isEmpty else { return self }
        let k = cos(lat * .pi / 180)
        var best = nearestAngles[0]
        var bestD = Double.infinity
        for row in nearestAngles {
            let d = (row[0] - lat) * (row[0] - lat) + (row[1] - lng) * k * (row[1] - lng) * k
            if d < bestD { bestD = d; best = row }
        }
        var copy = self
        copy.fajrAngle = best[2]
        copy.ishaAngle = best[3]
        return copy
    }
    static let northFromLatitude = 48.0

    /// The same method with another high-latitude rule.
    func withHighLatitude(_ rule: HighLatitudeRule?) -> CalculationMethod {
        guard let rule, rule != highLatitude else { return self }
        var copy = self
        copy.highLatitude = rule
        return copy
    }

    var parameterSummary: String {
        let isha = ishaAngle.map { W("phone.method.isha", ["n": Self.format($0)]) } ?? W("phone.method.ishaMin", ["n": Int(ishaInterval ?? 0)])
        return W("phone.method.fajrIsha", ["n": Self.format(fajrAngle), "rest": isha])
    }

    private static func format(_ v: Double) -> String {
        v.rounded() == v ? String(Int(v)) : String(format: "%.1f", v)
    }
}

extension CalculationMethod {
    static let muis = CalculationMethod(
        id: "muis", name: "MUIS · Singapore", shortName: "MUIS",
        fajrAngle: 20, ishaAngle: 18, ishaInterval: nil, ramadanIshaInterval: nil, maghribAngle: nil,
        offsets: [.fajr: 0.625, .sunrise: -0.375, .dhuhr: 1.5, .asr: 0.5, .maghrib: 0.875, .isha: 0.5],
        matchesOfficialTable: true,
        note: W("method.note.muis"))

    static let jakim = CalculationMethod(
        id: "jakim", name: "JAKIM · Malaysia", shortName: "JAKIM",
        fajrAngle: 18, ishaAngle: 18, ishaInterval: nil, ramadanIshaInterval: nil, maghribAngle: nil,
        offsets: [.fajr: 2.375, .sunrise: -1.375, .dhuhr: 3, .asr: 2.25, .maghrib: 2.25, .isha: 2.375],
        matchesOfficialTable: true,
        note: W("method.note.jakim"))

    static let kemenag = CalculationMethod(
        id: "kemenag", name: "Kemenag · Indonesia", shortName: "Kemenag",
        fajrAngle: 20, ishaAngle: 18, ishaInterval: nil, ramadanIshaInterval: nil, maghribAngle: nil,
        offsets: [.fajr: 2.25, .sunrise: -4.5, .dhuhr: 3.25, .asr: 2.5, .maghrib: 3.25, .isha: 2.5],
        matchesOfficialTable: true,
        note: W("method.note.kemenag"))

    static let southeastAsia = CalculationMethod(
        id: "sea", name: "Southeast Asia standard", shortName: "SEA 20°/18°",
        fajrAngle: 20, ishaAngle: 18, ishaInterval: nil, ramadanIshaInterval: nil, maghribAngle: nil,
        offsets: [.dhuhr: 1],
        matchesOfficialTable: false,
        note: W("method.note.sea"))

    static let mwl = CalculationMethod(
        id: "mwl", name: "Muslim World League", shortName: "MWL",
        fajrAngle: 18, ishaAngle: 17, ishaInterval: nil, ramadanIshaInterval: nil, maghribAngle: nil,
        offsets: [:], matchesOfficialTable: false,
        note: W("method.note.mwl"))

    static let karachi = CalculationMethod(
        id: "karachi", name: "Karachi · University of Islamic Sciences", shortName: "Karachi",
        fajrAngle: 18, ishaAngle: 18, ishaInterval: nil, ramadanIshaInterval: nil, maghribAngle: nil,
        offsets: [:], matchesOfficialTable: false,
        note: W("method.note.karachi"))

    static let ummAlQura = CalculationMethod(
        id: "ummalqura", name: "Umm al-Qura · Makkah", shortName: "Umm al-Qura",
        fajrAngle: 18.5, ishaAngle: nil, ishaInterval: 90, ramadanIshaInterval: 120, maghribAngle: nil,
        offsets: [:], matchesOfficialTable: false,
        note: W("method.note.ummalqura"))

    static let dubai = CalculationMethod(
        id: "dubai", name: "Dubai · UAE", shortName: "UAE",
        fajrAngle: 18.2, ishaAngle: 18.2, ishaInterval: nil, ramadanIshaInterval: nil, maghribAngle: nil,
        offsets: [.sunrise: -3, .dhuhr: 3, .asr: 3, .maghrib: 3], matchesOfficialTable: false,
        note: W("method.note.dubai"))

    static let qatar = CalculationMethod(
        id: "qatar", name: "Qatar", shortName: "Qatar",
        fajrAngle: 18, ishaAngle: nil, ishaInterval: 90, ramadanIshaInterval: nil, maghribAngle: nil,
        offsets: [:], matchesOfficialTable: false,
        note: W("method.note.qatar"))

    static let kuwait = CalculationMethod(
        id: "kuwait", name: "Kuwait", shortName: "Kuwait",
        fajrAngle: 18, ishaAngle: 17.5, ishaInterval: nil, ramadanIshaInterval: nil, maghribAngle: nil,
        offsets: [:], matchesOfficialTable: false, note: W("method.note.kuwait"))

    static let turkey = CalculationMethod(
        id: "diyanet", name: "Diyanet · Türkiye", shortName: "Diyanet",
        fajrAngle: 18, ishaAngle: 17, ishaInterval: nil, ramadanIshaInterval: nil, maghribAngle: nil,
        offsets: [.sunrise: -7.25, .dhuhr: 4.75, .asr: 3.25, .maghrib: 5.875, .isha: -1.125], matchesOfficialTable: false,
        note: W("method.note.diyanet"),
        highLatitude: .angle)

    static let tehran = CalculationMethod(
        id: "tehran", name: "Tehran · Jafari", shortName: "Jafari",
        fajrAngle: 17.7, ishaAngle: 14, ishaInterval: nil, ramadanIshaInterval: nil, maghribAngle: 4.5,
        offsets: [:], matchesOfficialTable: false,
        note: W("method.note.tehran"))

    static let egyptian = CalculationMethod(
        id: "egyptian", name: "Egyptian General Authority", shortName: "Egypt",
        fajrAngle: 19.5, ishaAngle: 17.5, ishaInterval: nil, ramadanIshaInterval: nil, maghribAngle: nil,
        offsets: [:], matchesOfficialTable: false, note: W("method.note.egyptian"))

    static let isna = CalculationMethod(
        id: "isna", name: "ISNA · North America", shortName: "ISNA",
        fajrAngle: 15, ishaAngle: 15, ishaInterval: nil, ramadanIshaInterval: nil, maghribAngle: nil,
        offsets: [:], matchesOfficialTable: false,
        note: W("method.note.isna"),
        highLatitude: .angle)

    static let moonsighting = CalculationMethod(
        id: "moonsighting", name: "Moonsighting Committee", shortName: "Moonsighting",
        fajrAngle: 18, ishaAngle: 18, ishaInterval: nil, ramadanIshaInterval: nil, maghribAngle: nil,
        offsets: [.dhuhr: 5, .maghrib: 3], matchesOfficialTable: false,
        note: W("method.note.moonsighting"),
        highLatitude: .moonsighting)

    static let uoif = CalculationMethod(
        id: "uoif", name: "Musulmans de France · 12°", shortName: "France 12°",
        fajrAngle: 12, ishaAngle: 12, ishaInterval: nil, ramadanIshaInterval: nil, maghribAngle: nil,
        offsets: [:], matchesOfficialTable: false,
        note: W("method.note.uoif"),
        highLatitude: .angle)

    static let grandeMosqueeParis = CalculationMethod(
        id: "gmp", name: "Grande Mosquée de Paris", shortName: "Mosquée de Paris",
        fajrAngle: 18, ishaAngle: nil, ishaInterval: 90, ramadanIshaInterval: nil, maghribAngle: nil,
        offsets: [.sunrise: -1, .dhuhr: 5, .maghrib: 3], matchesOfficialTable: false,
        note: W("method.note.gmp"),
        highLatitude: .moonsighting)

    static let fianz = CalculationMethod(
        id: "fianz", name: "FIANZ · New Zealand", shortName: "FIANZ",
        fajrAngle: 18, ishaAngle: 18, ishaInterval: nil, ramadanIshaInterval: nil, maghribAngle: nil,
        offsets: [:], matchesOfficialTable: false,
        note: W("method.note.fianz"),
        nearestAngles: [
            [-35.7251, 174.3237, 18.0, 18.0], // Whangarei
            [-36.8485, 174.7633, 18.0, 18.0], // Auckland
            [-37.6878, 176.1651, 17.0, 16.5], // Tauranga
            [-37.787, 175.279, 18.0, 18.0], // Hamilton
            [-38.1368, 176.2497, 17.0, 17.0], // Rotorua
            [-38.6857, 176.0702, 17.0, 17.0], // Taupo
            [-39.0556, 174.0752, 17.0, 17.0], // New Plymouth
            [-39.4928, 176.912, 16.0, 15.0], // Napier
            [-39.5917, 174.2833, 17.0, 17.0], // Hawera
            [-39.6764, 175.7975, 17.0, 17.0], // Taihape
            [-40.3523, 175.6082, 17.0, 17.0], // Palmerston North
            [-40.9597, 175.6575, 17.0, 17.0], // Masterton
            [-41.2706, 173.284, 16.0, 15.0], // Nelson
            [-41.2865, 174.7762, 16.0, 15.0], // Wellington
            [-41.5134, 173.9612, 15.5, 15.0], // Blenheim
            [-43.5321, 172.6362, 16.0, 15.0], // Christchurch
            [-45.0312, 168.6626, 16.0, 15.0], // Queenstown
            [-45.8788, 170.5028, 16.0, 15.0], // Dunedin
            [-46.0988, 168.9456, 16.0, 15.0], // Gore
            [-46.4132, 168.3538, 16.0, 15.0], // Invercargill
        ])

    static let russia = CalculationMethod(
        id: "russia", name: "Muslims of Russia", shortName: "Russia",
        fajrAngle: 16, ishaAngle: 15, ishaInterval: nil, ramadanIshaInterval: nil, maghribAngle: nil,
        offsets: [:], matchesOfficialTable: false,
        note: W("method.note.russia"),
        highLatitude: .angle)

    static let algeria = CalculationMethod(
        id: "algeria", name: "Algeria", shortName: "Algeria",
        fajrAngle: 18, ishaAngle: 17, ishaInterval: nil, ramadanIshaInterval: nil, maghribAngle: nil,
        offsets: [.maghrib: 3], matchesOfficialTable: false,
        note: W("method.note.algeria"))

    static let tunisia = CalculationMethod(
        id: "tunisia", name: "Tunisia", shortName: "Tunisia",
        fajrAngle: 18, ishaAngle: 18, ishaInterval: nil, ramadanIshaInterval: nil, maghribAngle: nil,
        offsets: [.dhuhr: 7, .maghrib: 2], matchesOfficialTable: false,
        note: W("method.note.tunisia"))

    static let morocco = CalculationMethod(
        id: "morocco", name: "Morocco", shortName: "Morocco",
        fajrAngle: 19, ishaAngle: 17, ishaInterval: nil, ramadanIshaInterval: nil, maghribAngle: nil,
        offsets: [.dhuhr: 5, .maghrib: 2], matchesOfficialTable: false,
        note: W("method.note.morocco"))

    static let jordan = CalculationMethod(
        id: "jordan", name: "Jordan", shortName: "Jordan",
        fajrAngle: 18, ishaAngle: 18, ishaInterval: nil, ramadanIshaInterval: nil, maghribAngle: nil,
        offsets: [:], matchesOfficialTable: false,
        note: W("method.note.jordan"))

    static let icBih = CalculationMethod(
        id: "icbih", name: "Islamic Community · Bosnia and Herzegovina", shortName: "IC BiH",
        fajrAngle: 18, ishaAngle: 16, ishaInterval: nil, ramadanIshaInterval: nil, maghribAngle: nil,
        offsets: [.sunrise: -7.875, .dhuhr: 0.625, .asr: 0.25, .maghrib: 6.25, .isha: 0.375], matchesOfficialTable: false,
        note: W("method.note.icbih"))

    static let kmsh = CalculationMethod(
        id: "kmsh", name: "KMSH · Albania", shortName: "KMSH",
        fajrAngle: 18, ishaAngle: 17, ishaInterval: nil, ramadanIshaInterval: nil, maghribAngle: nil,
        offsets: [.sunrise: -7.75, .dhuhr: 4.75, .asr: 4.125, .maghrib: 7.625, .isha: 1.125], matchesOfficialTable: false,
        note: W("method.note.kmsh"))

    static let qmdb = CalculationMethod(
        id: "qmdb", name: "QMDB · Kazakhstan", shortName: "QMDB",
        fajrAngle: 15, ishaAngle: 15, ishaInterval: nil, ramadanIshaInterval: nil, maghribAngle: nil,
        offsets: [.fajr: -0.5, .sunrise: -3.5, .dhuhr: 2.5, .asr: 2.5, .maghrib: 2.5, .isha: -0.5], matchesOfficialTable: false,
        note: W("method.note.qmdb"),
        highLatitude: .angle,
        northOffsets: [.sunrise: -5.5, .dhuhr: 4.5, .asr: 4.5, .maghrib: 4.5])

    static let muftiyatKg = CalculationMethod(
        id: "muftiyatkg", name: "Muftiyat · Kyrgyzstan", shortName: "Muftiyat",
        fajrAngle: 18, ishaAngle: 16, ishaInterval: nil, ramadanIshaInterval: nil, maghribAngle: nil,
        offsets: [.fajr: -0.125, .sunrise: -1, .asr: 1.5, .maghrib: 6.875, .isha: 0.125], matchesOfficialTable: false,
        note: W("method.note.muftiyatkg"))

    static let all: [CalculationMethod] = [
        .muis, .jakim, .kemenag, .southeastAsia, .mwl, .karachi,
        .ummAlQura, .dubai, .qatar, .kuwait, .turkey, .tehran, .egyptian,
        .isna, .moonsighting, .uoif, .grandeMosqueeParis, .fianz, .russia, .algeria, .tunisia, .morocco, .jordan, .icBih, .kmsh, .qmdb, .muftiyatKg,
    ]

    static func with(id: String) -> CalculationMethod? { all.first { $0.id == id } ?? custom(id: id) }

    // MARK: - My own angles
    // The person's own angles are kept as a method id like "custom-15-15" (Fajr degrees, then Isha degrees).
    static let customAngleChoices: [Double] = stride(from: 10.0, through: 20.0, by: 0.5).map { $0 }

    /// Whole and half degrees only, kept between 10 and 20, so an odd start (Dubai 18.2, Tehran 17.7) still gives a usable id.
    private static func snap(_ d: Double) -> Double { min(20, max(10, (d * 2).rounded() / 2)) }

    static func customID(fajr: Double, isha: Double) -> String { "custom-\(format(snap(fajr)))-\(format(snap(isha)))" }

    /// Fajr and Isha degrees from a custom id, or nil when it is not one or the numbers are out of range.
    static func customAngles(id: String?) -> (fajr: Double, isha: Double)? {
        guard let id, id.hasPrefix("custom-") else { return nil }
        let parts = id.dropFirst("custom-".count).split(separator: "-", omittingEmptySubsequences: false)
        guard parts.count == 2, let f = Double(parts[0]), let i = Double(parts[1]),
              (10.0...20.0).contains(f), (10.0...20.0).contains(i), f * 2 == (f * 2).rounded(), i * 2 == (i * 2).rounded() else { return nil }
        return (f, i)
    }

    private static func custom(id: String) -> CalculationMethod? {
        guard let a = customAngles(id: id) else { return nil }
        return CalculationMethod(
            id: id, name: W("settings.methodCustom"), shortName: W("settings.methodCustom"),
            fajrAngle: a.fajr, ishaAngle: a.isha, ishaInterval: nil, ramadanIshaInterval: nil, maghribAngle: nil,
            offsets: [:], matchesOfficialTable: false,
            note: W("settings.customFoot"),
            highLatitude: .angle)
    }
}
