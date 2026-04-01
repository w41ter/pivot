import Foundation

struct AppSearchIndex: Equatable {
    let appName: SearchableTextIndex
    let bundleID: String?
}

protocol AppSearchIndexBuilding {
    func build(for app: AppRecord) -> AppSearchIndex
}

struct AppSearchIndexBuilder: AppSearchIndexBuilding {
    private let phoneticEncoder: any PhoneticEncoding

    init(phoneticEncoder: any PhoneticEncoding = MandarinLatinPhoneticEncoder()) {
        self.phoneticEncoder = phoneticEncoder
    }

    func build(for app: AppRecord) -> AppSearchIndex {
        AppSearchIndex(
            appName: SearchableTextIndex(
                normalized: SearchScorer.normalize(app.appName) ?? "",
                phonetic: phoneticEncoder.encode(app.appName)
            ),
            bundleID: SearchScorer.normalize(app.bundleID)
        )
    }
}