import Foundation
import Observation

// Every word on the app screens. The text is the shared list in data/app-words,
// packed into the app by tools/build_ios_words.py (AppWordsStore.swift), so the iPhone,
// Android and web apps say the same thing. Prayer names are not here, they
// follow the prayer names setting.

/// The languages the app's own words come in. English, Malay and Indonesian
/// have been read by people who speak them. Arabic, Urdu, Bangla, Turkish and
/// French are machine drafts until a native speaker reads them.
enum AppLang: String, CaseIterable, Codable, Sendable {
    case en, ms, id, ar, ur, bn, tr, fr

    /// The language for the longer content that is only in English, Malay and
    /// Indonesian so far (Ramadan page, hadith cards, alert lines, the guide).
    var content: RamadanContent.Lang {
        switch self {
        case .ms: .ms
        case .id: .id
        default: .en
        }
    }

    /// Arabic and Urdu read right to left, so the screens are mirrored.
    var isRightToLeft: Bool { self == .ar || self == .ur }

    /// Each language in its own words, so it can always be found.
    var label: String {
        switch self {
        case .en: "English"
        case .ms: "Bahasa Melayu"
        case .id: "Bahasa Indonesia"
        case .ar: "العربية"
        case .ur: "اردو"
        case .bn: "বাংলা"
        case .tr: "Türkçe"
        case .fr: "Français"
        }
    }

    /// Day and month names, and digits, for dates in this language. Latin
    /// digits everywhere, so prayer times read the same as the masjid board.
    var locale: Locale {
        switch self {
        case .en: Locale(identifier: "en_GB")
        case .ms: Locale(identifier: "ms_MY")
        case .id: Locale(identifier: "id_ID")
        case .ar: Locale(identifier: "ar@numbers=latn")
        case .ur: Locale(identifier: "ur_PK@numbers=latn")
        case .bn: Locale(identifier: "bn_BD@numbers=latn")
        case .tr: Locale(identifier: "tr_TR")
        case .fr: Locale(identifier: "fr_FR")
        }
    }

    /// The phone's language code (first two letters), if the app has words in it.
    static func from(code: String) -> AppLang? {
        let two = String(code.prefix(2)).lowercased()
        if two == "in" { return .id }
        return AppLang(rawValue: two)
    }
}

enum AppWords {
    /// The line for this key in this language, with its {holes} filled in. A key
    /// with a `_one` line uses it when `n` is exactly 1. A key the language lacks
    /// falls back to English, and an unknown key gives an empty line.
    static func text(_ key: String, _ lang: AppLang, _ args: [String: CustomStringConvertible] = [:]) -> String {
        let words = lines(lang)
        let single = (args["n"].map { "\($0)" } == "1") ? words[key + "_one"] : nil
        var line = single ?? words[key] ?? enLines[key] ?? ""
        for (name, value) in args { line = line.replacingOccurrences(of: "{\(name)}", with: "\(value)") }
        // The app has no ar or ur localization of its own, so iOS reads every line left to right
        // unless told otherwise: "6س 18د" came out as minutes first. A right to left mark at the
        // start makes Arabic and Urdu lines read from the right, numbers and English names included.
        if lang.isRightToLeft && !line.isEmpty { line = "\u{200F}" + line }
        return line
    }

    /// The language of the app's own words (every screen, alert lines, hadith
    /// cards, widgets): the App words choice, or the phone's language (English
    /// when the app has no words in it). Prayer names never decide it.
    static func appLanguage(choice: AppLanguageChoice?, preferred: [String] = Locale.preferredLanguages) -> AppLang {
        choice?.lang ?? deviceLang(preferred)
    }

    /// The language every screen reads from. Set from the App words choice by
    /// AppModel. It is observable, so any view that calls `W(...)` redraws when
    /// the choice changes.
    static var current: AppLang { AppLanguage.shared.lang }

    /// The app language from the phone's language list: the first language the
    /// app has words in, English when there is none.
    static func deviceLang(_ preferred: [String] = Locale.preferredLanguages) -> AppLang {
        for tag in preferred {
            if let lang = AppLang.from(code: tag) { return lang }
        }
        return .en
    }

    /// Day and month names for dates follow the app language.
    static var formatLocale: Locale { AppLanguage.shared.lang.locale }

    static func lines(_ lang: AppLang) -> [String: String] {
        switch lang {
        case .en: enLines
        case .ms: msLines
        case .id: idLines
        case .ar: arLines
        case .ur: urLines
        case .bn: bnLines
        case .tr: trLines
        case .fr: frLines
        }
    }
}

extension AppLang {
    init(_ content: RamadanContent.Lang) {
        switch content {
        case .en: self = .en
        case .ms: self = .ms
        case .id: self = .id
        }
    }
}

/// What the App words setting can be set to. No saved choice means Automatic,
/// the phone's language (English when the app has no words in it).
enum AppLanguageChoice: String, CaseIterable, Codable, Identifiable, Sendable {
    case en, ms, id, ar, ur, bn, tr, fr

    var id: String { rawValue }

    var lang: AppLang { AppLang(rawValue: rawValue) ?? .en }

    /// Each language in its own words, so it can always be found.
    var label: String { lang.label }

    static func code(_ lang: AppLang) -> String { lang.rawValue }

    static func label(_ lang: AppLang) -> String { lang.label }
}

/// The one place every screen asks which language the app words are in.
@Observable
final class AppLanguage {
    static let shared = AppLanguage()
    var lang: AppLang = AppWords.deviceLang()
}

/// One line of the app's words in the app language. A view that calls this
/// redraws when the App words choice changes.
func W(_ key: String, _ args: [String: CustomStringConvertible] = [:]) -> String {
    #if targetEnvironment(macCatalyst)
    return Device.words(AppWords.text(key, AppLanguage.shared.lang, args))
    #else
    return AppWords.text(key, AppLanguage.shared.lang, args)
    #endif
}

/// A line with one {time} hole, cut into the words before and after it, for
/// places where a ticking timer sits between them ("in" 5:00, 5:00 "left").
func Wsplit(_ key: String) -> (String, String) {
    let parts = W(key, ["time": "\u{1}"]).components(separatedBy: "\u{1}")
    return (parts.first ?? "", parts.count > 1 ? parts[1] : "")
}
