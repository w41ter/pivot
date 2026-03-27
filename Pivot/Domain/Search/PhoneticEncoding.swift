import Foundation

struct PhoneticRepresentation: Equatable {
    let full: String
    let initials: String
}

protocol PhoneticEncoding {
    func encode(_ text: String) -> PhoneticRepresentation?
}

struct MandarinLatinPhoneticEncoder: PhoneticEncoding {
    func encode(_ text: String) -> PhoneticRepresentation? {
        let normalized = SearchScorer.normalize(text)
        guard let normalized, normalized.isEmpty == false else {
            return nil
        }

        let latinSource = text.applyingTransform(.toLatin, reverse: false) ?? text
        let latin = latinSource
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
            .lowercased()

        let syllables = latin.split(whereSeparator: { $0.isWhitespace || $0.isPunctuation })
        let full = syllables.joined()
        let initials = syllables.compactMap(\.first).map(String.init).joined()

        guard full.isEmpty == false || initials.isEmpty == false else {
            return nil
        }

        return PhoneticRepresentation(
            full: full,
            initials: initials
        )
    }
}
