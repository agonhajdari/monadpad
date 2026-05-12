import Foundation

@MainActor
public final class HaskellSession: ObservableObject {
    @Published private(set) var isRunning = false
    @Published private(set) var lastError: String?

    private var process: Process?
    private var input: Pipe?
    private var output: Pipe?

    public init() {}

    public func restart() {
        stop()
        lastError = nil

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = ["ghci", "-v0", "-ignore-dot-ghci"]
        process.environment = environmentWithHaskellPaths()

        let input = Pipe()
        let output = Pipe()

        process.standardInput = input
        process.standardOutput = output
        process.standardError = output

        do {
            try process.run()
            self.process = process
            self.input = input
            self.output = output
            isRunning = true
        } catch {
            lastError = "Could not start ghci: \(error.localizedDescription)"
            isRunning = false
        }
    }

    public func stop() {
        input?.fileHandleForWriting.closeFile()
        process?.terminate()
        process = nil
        input = nil
        output = nil
        isRunning = false
    }

    public func run(_ source: String) async -> CellOutput {
        if process == nil || process?.isRunning == false {
            restart()
        }

        guard let input, let output else {
            return CellOutput(text: lastError ?? "GHCi is not available.", isError: true)
        }

        let marker = "__MONADPAD_DONE__"
        let command = """
        :{
        \(source)
        :}
        putStrLn "\(marker)"

        """

        do {
            try input.fileHandleForWriting.write(contentsOf: Data(command.utf8))
            let stdout = await readUntilMarker(from: output.fileHandleForReading, marker: marker)
            return CellOutput(text: stdout.isEmpty ? "()" : stdout, isError: looksLikeError(stdout))
        } catch {
            return CellOutput(text: error.localizedDescription, isError: true)
        }
    }

    private func readUntilMarker(from handle: FileHandle, marker: String) async -> String {
        await Task.detached {
            var buffer = Data()

            while true {
                let chunk = handle.availableData
                if chunk.isEmpty {
                    break
                }

                buffer.append(chunk)
                if String(data: buffer, encoding: .utf8)?.contains(marker) == true {
                    break
                }
            }

            let text = String(data: buffer, encoding: .utf8) ?? ""
            return text
                .replacingOccurrences(of: marker, with: "")
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }.value
    }

    private func looksLikeError(_ text: String) -> Bool {
        text.localizedCaseInsensitiveContains("error:")
            || text.localizedCaseInsensitiveContains("exception")
            || text.localizedCaseInsensitiveContains("<interactive>")
    }

    private func environmentWithHaskellPaths() -> [String: String] {
        var environment = ProcessInfo.processInfo.environment
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let extraPaths = [
            "\(home)/.ghcup/bin",
            "/opt/homebrew/bin",
            "/usr/local/bin"
        ]

        let existingPath = environment["PATH"] ?? "/usr/bin:/bin:/usr/sbin:/sbin"
        environment["PATH"] = ([existingPath] + extraPaths).joined(separator: ":")
        return environment
    }
}
