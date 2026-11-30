import Foundation

public enum PocketCLI {
    public static let help = """
    QR Pocket - macOS menu bar QR code manager

    qrcli without arguments shows this help. Open QR Pocket.app for the menu bar app.
    Usage: qrcli [--library PATH] COMMAND [OPTIONS]

      add --name NAME --content TEXT [--notes TEXT] [--group NAME]
      edit UUID [--name NAME] [--content TEXT] [--notes TEXT] [--group NAME]
      list [--group NAME] [--query TEXT]   Output records as JSON
      get UUID                           Output exact original content (no newline)
      get UUID --json                    Output all record fields
      get UUID --terminal                Print a black/white QR code with ANSI colors
      get UUID --png PATH                Export a PNG file
      delete UUID                        Permanently delete a record
      groups                             Output group names as JSON
      --help                             Show this help

    An empty --group "" selects ungrouped records. add/edit output record JSON.
    No hosted image URL is created: get returns the saved link/text, not a new URL.
    --library must precede the command; defaults to the app's local library.json.
    """

    private struct UsageError: LocalizedError {
        let message: String
        var errorDescription: String? { message + "\nUse --help for usage." }
    }

    public static func run(arguments: [String]) throws -> String {
        if arguments == ["--help"] || arguments == ["-h"] { return help + "\n" }
        var args = arguments
        var url = LibraryRepository.defaultURL
        if args.first == "--library" {
            guard args.count >= 3 else { throw UsageError(message: "--library requires a path and command.") }
            url = URL(fileURLWithPath: NSString(string: args[1]).expandingTildeInPath)
            args.removeFirst(2)
        }
        guard !args.isEmpty else { throw UsageError(message: "Missing command.") }
        let command = args.removeFirst()
        let allowed: Set<String>
        switch command {
        case "add", "edit": allowed = ["--name", "--content", "--notes", "--group"]
        case "get": allowed = ["--json", "--terminal", "--png"]
        case "list": allowed = ["--group", "--query"]
        case "delete", "groups": allowed = []
        default: throw UsageError(message: "Unknown command: \(command)")
        }
        var id: UUID?
        if ["edit", "get", "delete"].contains(command) {
            guard let first = args.first, let parsed = UUID(uuidString: first) else {
                throw UsageError(message: "\(command) requires a full record UUID.")
            }
            id = parsed
            args.removeFirst()
        }
        var options: [String: String] = [:]
        while !args.isEmpty {
            let key = args.removeFirst()
            guard allowed.contains(key), options[key] == nil else {
                throw UsageError(message: "Unknown or repeated option: \(key)")
            }
            if key == "--json" || key == "--terminal" { options[key] = ""; continue }
            guard !args.isEmpty else { throw UsageError(message: "\(key) requires a value.") }
            options[key] = args.removeFirst()
        }
        if command == "add", options["--name"] == nil || options["--content"] == nil {
            throw UsageError(message: "add requires --name and --content.")
        }
        if command == "edit", options.isEmpty { throw UsageError(message: "edit requires at least one field.") }
        if command == "get", options.count > 1 { throw UsageError(message: "Choose only one of --json, --terminal, --png.") }

        let store = try LibraryStore(url: url)
        let existing = store.records.first { $0.id == id }
        if id != nil, existing == nil { throw LibraryError.missingRecord }
        switch command {
        case "add", "edit":
            let record = try store.save(id: id, name: options["--name"] ?? existing?.name ?? "",
                                        content: options["--content"] ?? existing?.content ?? "",
                                        notes: options["--notes"] ?? existing?.notes ?? "",
                                        group: options["--group"] ?? existing?.group ?? "")
            return try json(record)
        case "get":
            guard let record = existing else { throw LibraryError.missingRecord }
            if options["--json"] != nil { return try json(record) }
            if options["--terminal"] != nil { return try QRRenderer.terminal(for: record.content) }
            if let path = options["--png"] {
                let destination = URL(fileURLWithPath: NSString(string: path).expandingTildeInPath).standardizedFileURL
                let resolved = destination.resolvingSymlinksInPath()
                let library = url.standardizedFileURL.resolvingSymlinksInPath()
                guard resolved != library, resolved.path != library.path + ".lock" else {
                    throw UsageError(message: "PNG destination cannot overwrite the library or its lock.")
                }
                try QRRenderer.png(for: record.content).write(to: destination, options: .atomic)
                return destination.path + "\n"
            }
            return record.content
        case "list":
            return try json(store.search(options["--query"] ?? "").filter {
                options["--group"] == nil || $0.group == options["--group"]!
            })
        case "groups": return try json(Set(store.records.map(\.group)).sorted())
        case "delete":
            guard let id else { throw LibraryError.missingRecord }
            try store.delete(id: id)
            return "Deleted \(id.uuidString)\n"
        default: throw UsageError(message: "Unknown command.")
        }
    }

    private static func json<T: Encodable>(_ value: T) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .prettyPrinted, .withoutEscapingSlashes]
        return String(decoding: try encoder.encode(value), as: UTF8.self)
    }
}
