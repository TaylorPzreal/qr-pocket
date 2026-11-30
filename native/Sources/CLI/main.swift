import Foundation
import QRPocketCore

do {
    let arguments = Array(CommandLine.arguments.dropFirst())
    let output = try PocketCLI.run(arguments: arguments.isEmpty ? ["--help"] : arguments)
    FileHandle.standardOutput.write(Data(output.utf8))
} catch {
    FileHandle.standardError.write(Data((error.localizedDescription + "\n").utf8))
    exit(1)
}
