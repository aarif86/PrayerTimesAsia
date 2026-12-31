import Foundation

// The app's whole word list, read from the small files in Resources/Words
// (words-en.json and so on, written by tools/build_ios_words.py) the first time
// a language is asked for. The list used to be Swift code, about 2 MB inside the
// app and again inside the widgets, the watch app and the watch widgets. Now the
// app carries it once, and those three carry only the lines they show
// (ios/ExtensionWords/AppWordsLite.swift).

extension AppWords {
    static let enLines = load(.en)
    static let msLines = load(.ms)
    static let idLines = load(.id)
    static let arLines = load(.ar)
    static let urLines = load(.ur)
    static let bnLines = load(.bn)
    static let trLines = load(.tr)
    static let frLines = load(.fr)

    private static func load(_ lang: AppLang) -> [String: String] {
        guard let url = Bundle.main.url(forResource: "words-\(lang.rawValue)", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let lines = try? JSONDecoder().decode([String: String].self, from: data) else {
            assertionFailure("words-\(lang.rawValue).json is missing from the app")
            return [:]
        }
        return lines
    }
}
