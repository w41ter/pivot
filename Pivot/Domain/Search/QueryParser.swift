import Foundation

protocol QueryParsing {
    func parse(_ raw: String) -> WindowQuery
}

struct QueryParser: QueryParsing {
    func parse(_ raw: String) -> WindowQuery {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)

        if trimmed.isEmpty {
            return Self.makeQuery(command: .win, raw: raw)
        }

        if trimmed.hasPrefix("/") == false {
            return Self.parseWinQuery(commandInput: trimmed, raw: raw)
        }

        let commandToken = trimmed
            .split(maxSplits: 1, whereSeparator: \.isWhitespace)
            .first
            .map(String.init) ?? trimmed

        switch commandToken.lowercased() {
        case QueryCommand.settings.rawValue:
            return Self.makeQuery(
                command: .settings,
                raw: raw,
                isValid: trimmed == commandToken
            )
        case QueryCommand.runtime.rawValue:
            return Self.makeQuery(
                command: .runtime,
                raw: raw,
                isValid: trimmed == commandToken
            )
        case QueryCommand.win.rawValue:
            let commandInput = String(trimmed.dropFirst(commandToken.count))
            return Self.parseSearchQuery(command: .win, commandInput: commandInput, raw: raw)
        case QueryCommand.app.rawValue:
            let commandInput = String(trimmed.dropFirst(commandToken.count))
            return Self.parseSearchQuery(command: .app, commandInput: commandInput, raw: raw)
        default:
            return Self.makeQuery(
                command: .unknown(commandToken.lowercased()),
                raw: raw,
                isValid: false
            )
        }
    }

    private static func parseWinQuery(commandInput: String, raw: String) -> WindowQuery {
        parseSearchQuery(command: .win, commandInput: commandInput, raw: raw)
    }

    private static func parseSearchQuery(command: QueryCommand, commandInput: String, raw: String) -> WindowQuery {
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

        return makeQuery(
            command: command,
            terms: terms,
            app: app,
            title: title,
            screen: screen,
            raw: raw
        )
    }

    private static func makeQuery(
        command: QueryCommand,
        terms: [String] = [],
        app: String? = nil,
        title: String? = nil,
        screen: String? = nil,
        raw: String,
        isValid: Bool = true
    ) -> WindowQuery {
        WindowQuery(
            command: command,
            terms: terms,
            app: app,
            title: title,
            screen: screen,
            isValid: isValid,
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
