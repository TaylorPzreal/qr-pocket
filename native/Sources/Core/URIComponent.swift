import Foundation

public enum URIComponent {
    public enum DecodeError: LocalizedError {
        case malformedInput

        public var errorDescription: String? {
            "无法解码：请检查 % 后是否为两位十六进制数，以及编码内容是否为有效的 UTF-8。"
        }
    }

    public static func decode(_ input: String) throws -> String {
        guard let decoded = input.removingPercentEncoding else { throw DecodeError.malformedInput }
        return decoded
    }

    public static func encode(_ input: String) -> String {
        let allowed = Set("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.!~*'()".utf8)
        let hex = Array("0123456789ABCDEF".utf8)
        var result = [UInt8]()
        result.reserveCapacity(input.utf8.count)
        for byte in input.utf8 {
            if allowed.contains(byte) {
                result.append(byte)
            } else {
                result.append(37)
                result.append(hex[Int(byte >> 4)])
                result.append(hex[Int(byte & 15)])
            }
        }
        return String(decoding: result, as: UTF8.self)
    }
}
