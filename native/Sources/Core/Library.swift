import Foundation
import Darwin

public enum LibraryError: LocalizedError {
    case missingName, missingContent, contentTooLong, missingRecord, invalidStore, externalChange

    public var errorDescription: String? {
        switch self {
        case .missingName: return "请填写二维码名称。"
        case .missingContent: return "请填写需要生成二维码的内容。"
        case .contentTooLong: return "二维码内容不能超过 2,000 个 UTF-8 字节，请缩短内容后重试。"
        case .missingRecord: return "该二维码已不存在，请重新选择。"
        case .invalidStore: return "数据文件损坏或版本不兼容。原文件未被修改，请备份后检查 library.json。"
        case .externalChange: return "二维码库已被其他窗口或 CLI 修改。本次操作未写入，草稿已保留。请先复制未保存的内容，再退出并重新打开应用以读取最新记录；已保存的二维码不会被清空。"
        }
    }
}

public struct QRRecord: Codable, Equatable, Identifiable {
    public let id: UUID
    public let name: String
    public let content: String
    public let notes: String
    public let group: String
    public let createdAt: Date
    public let updatedAt: Date

    public init(id: UUID = UUID(), name: String, content: String, notes: String = "", group: String = "", createdAt: Date = Date(), updatedAt: Date = Date()) throws {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty else { throw LibraryError.missingName }
        try Self.validateContent(content)
        self.id = id
        self.name = cleanName
        self.content = content
        self.notes = notes
        self.group = group.trimmingCharacters(in: .whitespacesAndNewlines)
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    private enum CodingKeys: String, CodingKey { case id, name, content, notes, group, createdAt, updatedAt }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(id: values.decode(UUID.self, forKey: .id),
                      name: values.decode(String.self, forKey: .name),
                      content: values.decode(String.self, forKey: .content),
                      notes: values.decode(String.self, forKey: .notes),
                      group: values.decodeIfPresent(String.self, forKey: .group) ?? "",
                      createdAt: values.decode(Date.self, forKey: .createdAt),
                      updatedAt: values.decode(Date.self, forKey: .updatedAt))
    }

    public static func validateContent(_ content: String) throws {
        guard !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw LibraryError.missingContent }
        guard content.utf8.count <= 2_000 else { throw LibraryError.contentTooLong }
    }
}

public struct LibraryRepository {
    public let url: URL

    private struct Document: Codable {
        let version: Int
        let records: [QRRecord]
    }

    public init(url: URL) { self.url = url }

    public static var defaultURL: URL {
        if let path = ProcessInfo.processInfo.environment["QR_POCKET_LIBRARY"], !path.isEmpty {
            return URL(fileURLWithPath: NSString(string: path).expandingTildeInPath)
        }
        return FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("QR Pocket", isDirectory: true)
            .appendingPathComponent("library.json")
    }

    public func read() throws -> [QRRecord] {
        guard FileManager.default.fileExists(atPath: url.path) else { return [] }
        let data = try Data(contentsOf: url)
        do {
            let document = try JSONDecoder().decode(Document.self, from: data)
            guard document.version == 1,
                  Set(document.records.map(\.id)).count == document.records.count else { throw LibraryError.invalidStore }
            for record in document.records {
                _ = try QRRecord(name: record.name, content: record.content)
            }
            return document.records
        } catch {
            throw LibraryError.invalidStore
        }
    }

    public func write(_ records: [QRRecord]) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(Document(version: 1, records: records))
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url, options: [.atomic, .completeFileProtectionUnlessOpen])
    }

    fileprivate func currentData() throws -> Data? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        return try Data(contentsOf: url)
    }

    fileprivate func withExclusiveAccess<T>(_ action: () throws -> T) throws -> T {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        // Lock a stable sibling: atomic JSON replacement changes the data file's inode.
        let fd = open(url.path + ".lock", O_CREAT | O_RDWR, S_IRUSR | S_IWUSR)
        guard fd >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        defer { close(fd) }
        guard flock(fd, LOCK_EX) == 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        defer { flock(fd, LOCK_UN) }
        return try action()
    }
}

public final class LibraryStore {
    public private(set) var records: [QRRecord]
    private let repository: LibraryRepository
    private var snapshot: Data?

    public init(url: URL = LibraryRepository.defaultURL) throws {
        let repository = LibraryRepository(url: url)
        self.repository = repository
        let loaded = try repository.withExclusiveAccess { (try repository.read(), try repository.currentData()) }
        records = loaded.0
        snapshot = loaded.1
    }

    @discardableResult
    public func save(id: UUID? = nil, name: String, content: String, notes: String = "", group: String = "") throws -> QRRecord {
        let existing = records.first { $0.id == id }
        if id != nil && existing == nil { throw LibraryError.missingRecord }
        let record = try QRRecord(id: existing?.id ?? UUID(), name: name, content: content, notes: notes, group: group, createdAt: existing?.createdAt ?? Date())
        var next = records.filter { $0.id != record.id }
        next.insert(record, at: 0)
        try commit(next)
        return record
    }

    public func delete(id: UUID) throws {
        guard records.contains(where: { $0.id == id }) else { throw LibraryError.missingRecord }
        let next = records.filter { $0.id != id }
        try commit(next)
    }

    private func commit(_ next: [QRRecord]) throws {
        try repository.withExclusiveAccess {
            guard try repository.currentData() == snapshot else { throw LibraryError.externalChange }
            try repository.write(next)
            snapshot = try repository.currentData()
            records = next
        }
    }

    public func search(_ query: String) -> [QRRecord] {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return records }
        return records.filter { record in
            [record.name, record.content, record.notes, record.group].contains { $0.localizedStandardContains(query) }
        }
    }
}
