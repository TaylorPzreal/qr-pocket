import AppKit
import CoreImage
import XCTest
@testable import QRPocketCore

final class CoreTests: XCTestCase {
    func testDecodeURIComponentPreservesUnicodePlusAndDecodesExactlyOnce() throws {
        XCTAssertEqual(try URIComponent.decode("https%3a%2f%2fexample.com%2F%E4%BD%A0%E5%A5%BD%3Fq%3Da+b"), "https://example.com/你好?q=a+b")
        XCTAssertEqual(try URIComponent.decode("你好 😀 + %2520 %00"), "你好 😀 + %20 \0")
        XCTAssertEqual(try URIComponent.decode(""), "")
        let original = " :/?&=+#% 你好 😀 e\u{301}"
        XCTAssertEqual(try URIComponent.decode(URIComponent.encode(original)), original)
    }

    func testDecodeURIComponentRejectsMalformedEscapesAndInvalidUTF8() {
        for input in ["%", "%2", "%GG", "ok%20bad%", "%80", "%C0%AF", "%E4%BD", "%ED%A0%80", "%F4%90%80%80"] {
            XCTAssertThrowsError(try URIComponent.decode(input), input)
        }
    }

    func testLegacyLibrarySurvivesCLIEditAndRestartWithoutLosingRecords() throws {
        let url = temporaryStoreURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        // Original v1 schema, before groups and the CLI existed.
        let legacy = Data("""
        {"version":1,"records":[
          {"id":"00000000-0000-0000-0000-000000000001","name":"旧链接","content":"  https://example.com/你好?x=%20  ","notes":"旧备注","createdAt":100,"updatedAt":200},
          {"id":"00000000-0000-0000-0000-000000000002","name":"另一条","content":"😀 原始内容","notes":"","createdAt":101,"updatedAt":201}
        ]}
        """.utf8)
        try legacy.write(to: url)
        let before = try LibraryStore(url: url).records
        _ = try PocketCLI.run(arguments: ["--library", url.path, "list"])
        XCTAssertEqual(try Data(contentsOf: url), legacy, "Read-only commands must not migrate or rewrite the library")
        _ = try PocketCLI.run(arguments: ["--library", url.path, "edit", before[0].id.uuidString, "--group", "工作"])
        let restarted = try LibraryStore(url: url)
        XCTAssertEqual(restarted.records.count, 2)
        let edited = try XCTUnwrap(restarted.records.first { $0.id == before[0].id })
        XCTAssertEqual(edited.name, before[0].name)
        XCTAssertEqual(edited.content, before[0].content)
        XCTAssertEqual(edited.notes, before[0].notes)
        XCTAssertEqual(edited.createdAt, before[0].createdAt)
        XCTAssertEqual(edited.group, "工作")
        XCTAssertEqual(restarted.records.first { $0.id == before[1].id }, before[1])

        struct LegacyRecord: Decodable {
            let id: UUID
            let name: String
            let content: String
            let notes: String
            let createdAt: Date
            let updatedAt: Date
        }
        struct LegacyDocument: Decodable {
            let version: Int
            let records: [LegacyRecord]
        }
        let compatible = try JSONDecoder().decode(LegacyDocument.self, from: Data(contentsOf: url))
        XCTAssertEqual(compatible.version, 1)
        XCTAssertEqual(compatible.records.map(\.id), restarted.records.map(\.id))
        XCTAssertEqual(compatible.records.map(\.content), before.map(\.content))
    }

    func testCLIFutureVersionIsRejectedWithoutChangingBytes() throws {
        let url = temporaryStoreURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let bytes = Data("{\"version\":2,\"records\":[]}".utf8)
        try bytes.write(to: url)
        XCTAssertThrowsError(try PocketCLI.run(arguments: ["--library", url.path, "add", "--name", "new", "--content", "x"]))
        XCTAssertEqual(try Data(contentsOf: url), bytes)
    }
    func testGroupsSurviveEditingDuplicationAndLegacyDecoding() throws {
        let url = temporaryStoreURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let store = try LibraryStore(url: url)
        let record = try store.save(name: "链接", content: "原文", group: " 工作 ")
        XCTAssertEqual(record.group, "工作")
        XCTAssertEqual(store.search("工作"), [record])
        XCTAssertEqual(QRDraft(duplicating: record).group, "工作")
        var draft = QRDraft(record: record)
        draft.group = "个人"
        XCTAssertTrue(draft.hasChanges(from: record))
        XCTAssertEqual(try LibraryStore(url: url).records.first?.group, "工作")
        let data = try JSONEncoder().encode(record)
        var legacy = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        legacy.removeValue(forKey: "group")
        let decoded = try JSONDecoder().decode(QRRecord.self, from: JSONSerialization.data(withJSONObject: legacy))
        XCTAssertEqual(decoded.group, "")
    }

    func testStaleWriterCannotOverwriteAnotherInstance() throws {
        let url = temporaryStoreURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let first = try LibraryStore(url: url)
        let stale = try LibraryStore(url: url)
        let record = try first.save(name: "new", content: "external")
        XCTAssertThrowsError(try stale.save(name: "stale", content: "overwrite"))
        XCTAssertTrue(stale.records.isEmpty)
        XCTAssertEqual(try LibraryStore(url: url).records, [record])
    }

    func testTerminalQRCodeDecodesAndKeepsWhiteQuietZone() throws {
        let content = "https://example.com/你好?emoji=😀"
        let terminal = try QRRenderer.terminal(for: content)
        let rows = terminal.split(separator: "\n").map { row in
            row.components(separatedBy: "\u{001B}[").dropFirst().compactMap { part -> Bool? in
                if part.hasPrefix("47m") { return true }
                if part.hasPrefix("40m") { return false }
                return nil
            }
        }
        let side = try XCTUnwrap(rows.first?.count)
        XCTAssertEqual(rows.count, side)
        XCTAssertTrue(rows.prefix(4).allSatisfy { $0.allSatisfy { $0 } })
        let scale = 8
        let bitmap = try XCTUnwrap(NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: side * scale,
            pixelsHigh: side * scale, bitsPerSample: 8, samplesPerPixel: 3, hasAlpha: false,
            isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0))
        let pixels = try XCTUnwrap(bitmap.bitmapData)
        for (y, row) in rows.enumerated() {
            for (x, white) in row.enumerated() {
                for dy in 0..<scale { for dx in 0..<scale {
                    let offset = (y * scale + dy) * bitmap.bytesPerRow + (x * scale + dx) * 3
                    for channel in 0..<3 { pixels[offset + channel] = white ? 255 : 0 }
                } }
            }
        }
        let image = CIImage(cgImage: try XCTUnwrap(bitmap.cgImage))
        let detector = try XCTUnwrap(CIDetector(ofType: CIDetectorTypeQRCode, context: CIContext(), options: [CIDetectorAccuracy: CIDetectorAccuracyHigh]))
        XCTAssertEqual(detector.features(in: image).compactMap { ($0 as? CIQRCodeFeature)?.messageString }, [content])
    }

    func testCLIManagesRecordsAndPreservesExactContent() throws {
        let url = temporaryStoreURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        func run(_ args: [String]) throws -> String {
            try PocketCLI.run(arguments: ["--library", url.path] + args)
        }
        let json = try run(["add", "--name", "链接", "--content", " https://example.com/你好 \n", "--group", "工作"])
        let record = try JSONDecoder().decode(QRRecord.self, from: Data(json.utf8))
        XCTAssertEqual(try run(["get", record.id.uuidString]), record.content)
        _ = try run(["edit", record.id.uuidString, "--notes", "备注", "--group", "个人"])
        XCTAssertEqual(try LibraryStore(url: url).records.first?.content, record.content)
        XCTAssertTrue(try run(["groups"]).contains("个人"))
        XCTAssertEqual(try JSONDecoder().decode([QRRecord].self, from: Data(run(["list", "--group", "工作"]).utf8)), [])
        XCTAssertTrue(try run(["get", record.id.uuidString, "--terminal"]).contains("\u{001B}["))
        let png = url.deletingLastPathComponent().appendingPathComponent("code.png")
        _ = try run(["get", record.id.uuidString, "--png", png.path])
        XCTAssertNotNil(NSBitmapImageRep(data: try Data(contentsOf: png)))
        let before = try Data(contentsOf: url)
        XCTAssertThrowsError(try run(["get", record.id.uuidString, "--png", url.path]))
        XCTAssertEqual(try Data(contentsOf: url), before)
        XCTAssertThrowsError(try run(["edit", record.id.uuidString, "--unknown", "x"]))
        XCTAssertThrowsError(try run(["add", "--name", "missing content"]))
        XCTAssertThrowsError(try run(["get", "not-a-uuid"]))
        _ = try run(["delete", record.id.uuidString])
        XCTAssertEqual(try JSONDecoder().decode([QRRecord].self, from: Data(run(["list"]).utf8)), [])
    }
    func testEncodingMatchesJavaScriptComponents() {
        let fixtures = [
            ("", ""),
            ("AZaz09-_.!~*'()", "AZaz09-_.!~*'()"),
            ("https://example.com/a b?q=你好&x=1#片段", "https%3A%2F%2Fexample.com%2Fa%20b%3Fq%3D%E4%BD%A0%E5%A5%BD%26x%3D1%23%E7%89%87%E6%AE%B5"),
            ("😀 +%/?:@&=,$#[]", "%F0%9F%98%80%20%2B%25%2F%3F%3A%40%26%3D%2C%24%23%5B%5D"),
            ("%20\n\t", "%2520%0A%09")
        ]
        for (input, expected) in fixtures {
            XCTAssertEqual(URIComponent.encode(input), expected)
        }
    }

    func testValidationPreservesExactContentButRequiresANameAndContent() throws {
        let record = try QRRecord(name: "  工作台  ", content: "  https://example.com/你好 \n", notes: "备注\n第二行")
        XCTAssertEqual(record.name, "工作台")
        XCTAssertEqual(record.content, "  https://example.com/你好 \n")
        XCTAssertEqual(record.notes, "备注\n第二行")
        XCTAssertThrowsError(try QRRecord(name: " \n", content: "x"))
        XCTAssertThrowsError(try QRRecord(name: "x", content: " \n"))
        XCTAssertThrowsError(try QRRecord(name: "x", content: String(repeating: "你", count: 667)))
        XCTAssertNoThrow(try QRRecord(name: "x", content: String(repeating: "a", count: 2_000)))
    }

    func testCRUDPersistsAcrossReloadsAndSearchesAllFields() throws {
        let url = temporaryStoreURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let store = try LibraryStore(url: url)
        let original = try store.save(name: "开发环境", content: "https://EXAMPLE.com", notes: "支付联调")
        XCTAssertEqual(store.search("支付").map(\.id), [original.id])
        XCTAssertEqual(store.search("example").map(\.id), [original.id])
        XCTAssertEqual(store.search("开发").map(\.id), [original.id])
        let edited = try store.save(id: original.id, name: "生产环境", content: "updated", notes: "上线")
        XCTAssertEqual(edited.createdAt, original.createdAt)
        XCTAssertGreaterThanOrEqual(edited.updatedAt, original.updatedAt)
        XCTAssertEqual(store.records.count, 1)
        let loaded = try LibraryStore(url: url)
        XCTAssertEqual(loaded.records, [edited])
        try loaded.delete(id: original.id)
        XCTAssertTrue(try LibraryStore(url: url).records.isEmpty)
    }

    func testNoArbitraryLibraryCountLimitAndDuplicateContentsAllowed() throws {
        let url = temporaryStoreURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let records = try (0..<1_050).map { try QRRecord(name: "记录 \($0)", content: "same") }
        let repository = LibraryRepository(url: url)
        try repository.write(records)
        XCTAssertEqual(try LibraryStore(url: url).records.count, 1_050)
    }

    func testCorruptAndUnsupportedStoresAreNotOverwritten() throws {
        let url = temporaryStoreURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        for text in ["not-json", "{\"version\":99,\"records\":[]}", "{\"version\":1,\"records\":[{}]}"] {
            let bytes = Data(text.utf8)
            try bytes.write(to: url)
            XCTAssertThrowsError(try LibraryStore(url: url))
            XCTAssertEqual(try Data(contentsOf: url), bytes)
        }
    }

    func testFailedWritesDoNotMutateMemory() throws {
        let url = temporaryStoreURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let store = try LibraryStore(url: url)
        let record = try store.save(name: "keep", content: "value")
        // A directory at the file path makes atomic file replacement fail reliably.
        try FileManager.default.removeItem(at: url)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        XCTAssertThrowsError(try store.save(id: record.id, name: "changed", content: "changed"))
        XCTAssertEqual(store.records, [record])
        XCTAssertThrowsError(try store.delete(id: record.id))
        XCTAssertEqual(store.records, [record])
    }

    func testMissingUpdateCannotSilentlyCreateANewRecord() throws {
        let url = temporaryStoreURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let store = try LibraryStore(url: url)
        XCTAssertThrowsError(try store.save(id: UUID(), name: "missing", content: "x"))
        XCTAssertTrue(store.records.isEmpty)
    }

    func testDraftTracksUnsavedChangesAndDuplicateIsANewRecord() throws {
        let record = try QRRecord(name: "工作", content: "https://example.com", notes: "备注")
        var draft = QRDraft(record: record)
        XCTAssertFalse(draft.hasChanges(from: record))
        draft.notes = "修改了备注"
        XCTAssertTrue(draft.hasChanges(from: record))
        XCTAssertFalse(QRDraft().hasChanges(from: nil))
        let duplicate = QRDraft(duplicating: record)
        XCTAssertNil(duplicate.id)
        XCTAssertEqual(duplicate.name, "工作 副本")
        XCTAssertEqual(duplicate.content, record.content)
        XCTAssertEqual(duplicate.notes, record.notes)
        XCTAssertTrue(duplicate.hasChanges(from: nil))
    }

    func testMaximumLengthQRCanStillBeRendered() throws {
        XCTAssertNoThrow(try QRRenderer.png(for: String(repeating: "x", count: 2_000)))
        XCTAssertNoThrow(try QRRenderer.png(for: String(repeating: "你", count: 666)))
    }

    func testGeneratedPNGDecodesToExactUnicodeContentAndHasQuietZone() throws {
        let content = "https://example.com/?q=你好&emoji=😀"
        let data = try QRRenderer.png(for: content)
        XCTAssertEqual(Array(data.prefix(8)), [137, 80, 78, 71, 13, 10, 26, 10])
        let image = try XCTUnwrap(CIImage(data: data))
        let detector = try XCTUnwrap(CIDetector(ofType: CIDetectorTypeQRCode, context: CIContext(), options: [CIDetectorAccuracy: CIDetectorAccuracyHigh]))
        let decoded = detector.features(in: image).compactMap { ($0 as? CIQRCodeFeature)?.messageString }
        XCTAssertEqual(decoded, [content])
        let bitmap = try XCTUnwrap(NSBitmapImageRep(data: data))
        XCTAssertGreaterThanOrEqual(bitmap.pixelsWide, 480)
        let corner = try XCTUnwrap(bitmap.colorAt(x: 0, y: 0)?.usingColorSpace(.deviceRGB))
        XCTAssertGreaterThan(corner.redComponent, 0.99)
        XCTAssertGreaterThan(corner.greenComponent, 0.99)
        XCTAssertGreaterThan(corner.blueComponent, 0.99)
        XCTAssertThrowsError(try QRRenderer.png(for: ""))
        XCTAssertThrowsError(try QRRenderer.png(for: String(repeating: "x", count: 2_001)))
    }

    private func temporaryStoreURL() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).appendingPathComponent("library.json")
    }
}
