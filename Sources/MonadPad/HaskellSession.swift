import Foundation

@MainActor
final class HaskellSession: ObservableObject {
    @Published private(set) var isRunning = false
    @Published private(set) var lastError: String?

    private var process: Process?
    private var input: Pipe?
    private var output: Pipe?
    private var error: Pipe?

    func restart() {
        stop()
        lastError = nil

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = ["ghci", "-v0", "-ignore-dot-ghci"]

        let input = Pipe()
        let output = Pipe()
        let error = Pipe()

        process.standardInput = input
        process.standardOutput = output
        process.standardError = error

        do {
            try process.run()
            self.process = process
            self.input = input
            self.output = output
            self.error = error
            isRunning = true
        } catch {
            lastError = "Could not start ghci: \(error.localizedDescription)"
            isRunning = false
        }
    }

    func stop() {
        input?.fileHandleForWriting.closeFile()
        process?.terminate()
        process = nil
        input = nil
        output = nil
        error = nil
        isRunning = false
    }

    func run(_ source: String) async -> CellOutput {
        if process == nil || process?.isRunning == false {
            restart()
        }

        guard let input, let output, let error else {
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
            let stderr = availableText(from: error.fileHandleForReading)
            let combined = [stdout, stderr].filter { !$0.isEmpty }.joined(separator: "\n")
            return CellOutput(text: combined.isEmpty ? "()" : combined, isError: !stderr.isEmpty)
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

    private func availableText(from handle: FileHandle) -> String {
        let data = handle.availableData
        guard !data.isEmpty else { return "" }
        return String(data: data, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    }
}
