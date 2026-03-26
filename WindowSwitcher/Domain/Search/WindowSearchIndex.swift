import Foundation

struct SearchableTextIndex: Equatable {
    let normalized: String
    let phonetic: PhoneticRepresentation?

    func matches(_ query: String) -> Bool {
        guard query.isEmpty == false else {
            return false
        }

        if normalized.contains(query) {
            return true
        }

        if phonetic?.full.contains(query) == true {
            return true
        }

        if phonetic?.initials.contains(query) == true {
            return true
        }

        return false
    }
}

struct WindowSearchIndex: Equatable {
    let appName: SearchableTextIndex
    let title: SearchableTextIndex
    let workingDirectory: String?
    let screenName: String?
    let screenIndex: String?

    var searchableTerms: [SearchableTextIndex] {
        [appName, title]
    }
}

protocol WindowSearchIndexBuilding {
    func build(for window: WindowRecord) -> WindowSearchIndex
}

struct WindowSearchIndexBuilder: WindowSearchIndexBuilding {
    private let phoneticEncoder: any PhoneticEncoding

    init(phoneticEncoder: any PhoneticEncoding = MandarinLatinPhoneticEncoder()) {
        self.phoneticEncoder = phoneticEncoder
    }

    func build(for window: WindowRecord) -> WindowSearchIndex {
        WindowSearchIndex(
            appName: textIndex(for: window.appName),
            title: textIndex(for: window.title),
            workingDirectory: SearchScorer.normalize(window.workingDirectory),
            screenName: SearchScorer.normalize(window.screen?.name),
            screenIndex: window.screen.map { String($0.index) }
        )
    }

    private func textIndex(for value: String) -> SearchableTextIndex {
        SearchableTextIndex(
            normalized: SearchScorer.normalize(value) ?? "",
            phonetic: phoneticEncoder.encode(value)
        )
    }
}
