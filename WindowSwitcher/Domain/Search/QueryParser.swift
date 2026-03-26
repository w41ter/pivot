import Foundation

protocol QueryParsing {
    func parse(_ raw: String) -> WindowQuery
}

struct QueryParser: QueryParsing {
    func parse(_ raw: String) -> WindowQuery {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)

        if trimmed.isEmpty {
            return WindowQuery(
                command: .win,
                terms: [],
                app: nil,
                title: nil,
                screen: nil,
                isValid: true,
                raw: raw
            )
        }

        if trimmed == QueryCommand.settings.rawValue {
            return WindowQuery(
                command: .settings,
                terms: [],
                app: nil,
                title: nil,
                screen: nil,
                isValid: true,
                raw: raw
            )
        }

        // MVP usability rule from the design doc:
        // bare input is treated as equivalent to `/win <input>`.
        let commandInput: String
        if trimmed.hasPrefix("/") {
            guard trimmed == QueryCommand.win.rawValue || trimmed.hasPrefix(QueryCommand.win.rawValue + " ") else {
                return WindowQuery(
                    command: .win,
                    terms: [],
                    app: nil,
                    title: nil,
                    screen: nil,
                    isValid: false,
                    raw: raw
                )
            }

            commandInput = String(trimmed.dropFirst(QueryCommand.win.rawValue.count))
        } else {
            commandInput = trimmed
        }

        let tokens = commandInput
            .split(whereSeparator: \.isWhitespace)
            .map(String.init)

        var terms: [String] = []
        var app: String?
        var title: String?
        var screen: String?

        for token in tokens {
            guard let separatorIndex = token.firstIndex(of: ":") else {
                terms.append(token)
                continue
            }

            let key = String(token[..<separatorIndex]).lowercased()
            let valueStart = token.index(after: separatorIndex)
            let value = String(token[valueStart...])

            guard !value.isEmpty else {
                terms.append(token)
                continue
            }

            switch key {
            case "app":
                app = Self.mergeFilterValue(current: app, next: value)
            case "title":
                title = Self.mergeFilterValue(current: title, next: value)
            case "screen":
                screen = Self.mergeFilterValue(current: screen, next: value)
            default:
                terms.append(token)
            }
        }

        return WindowQuery(
            command: .win,
            terms: terms,
            app: app,
            title: title,
            screen: screen,
            isValid: true,
            raw: raw
        )
    }

    private static func mergeFilterValue(current: String?, next: String) -> String {
        guard let current, !current.isEmpty else {
            return next
        }

        return "\(current) \(next)"
    }
}
