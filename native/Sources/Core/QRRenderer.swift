import AppKit
import CoreImage
import CoreImage.CIFilterBuiltins

public enum QRRenderer {
    private static let context = CIContext()

    public static func image(for content: String) throws -> NSImage {
        let cgImage = try render(content)
        return NSImage(cgImage: cgImage, size: NSSize(width: cgImage.width, height: cgImage.height))
    }

    public static func png(for content: String) throws -> Data {
        let bitmap = NSBitmapImageRep(cgImage: try render(content))
        guard let data = bitmap.representation(using: .png, properties: [:]) else {
            throw CocoaError(.fileWriteUnknown)
        }
        return data
    }

    public static func terminal(for content: String) throws -> String {
        let padded = try modules(content)
        guard let image = context.createCGImage(padded, from: padded.extent) else { throw CocoaError(.coderInvalidValue) }
        let bitmap = NSBitmapImageRep(cgImage: image)
        var output = ""
        for y in 0..<bitmap.pixelsHigh {
            for x in 0..<bitmap.pixelsWide {
                let white = (bitmap.colorAt(x: x, y: y)?.usingColorSpace(.deviceRGB)?.redComponent ?? 1) > 0.5
                output += white ? "\u{001B}[47m  " : "\u{001B}[40m  "
            }
            output += "\u{001B}[0m\n"
        }
        return output
    }

    private static func modules(_ content: String) throws -> CIImage {
        try QRRecord.validateContent(content)
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(content.utf8)
        filter.correctionLevel = "M"
        guard let code = filter.outputImage else { throw CocoaError(.coderInvalidValue) }
        // Four white modules on every side are required for reliable scanning.
        let extent = code.extent.insetBy(dx: -4, dy: -4)
        let white = CIImage(color: CIColor.white).cropped(to: extent)
        return code.composited(over: white)
    }

    private static func render(_ content: String) throws -> CGImage {
        let padded = try modules(content)
        let scale = max(1, ceil(640 / padded.extent.width))
        let scaled = padded.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        guard let image = context.createCGImage(scaled, from: scaled.extent) else {
            throw CocoaError(.coderInvalidValue)
        }
        return image
    }
}
