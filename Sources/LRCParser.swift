import Foundation

enum LRCParser {
    static func parse(_ lrc: String?) -> [LyricLine] {
        guard let lrc, !lrc.isEmpty else { return [] }
        var lines: [LyricLine] = []

        for rawLine in lrc.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty else { continue }

            let matches = extractTimestamps(from: line)
            guard !matches.timestamps.isEmpty else { continue }

            let text = matches.text.trimmingCharacters(in: .whitespaces)
            guard !text.isEmpty else { continue }

            for time in matches.timestamps {
                lines.append(LyricLine(time: time, text: text))
            }
        }

        return lines.sorted { $0.time < $1.time }
    }

    private static func extractTimestamps(from line: String) -> (timestamps: [TimeInterval], text: String) {
        var timestamps: [TimeInterval] = []
        var cursor = line.startIndex

        while cursor < line.endIndex, line[cursor] == "[" {
            guard let closeIdx = line[cursor...].firstIndex(of: "]") else { break }
            let inner = String(line[line.index(after: cursor)..<closeIdx])
            if let seconds = parseTimestamp(inner) {
                timestamps.append(seconds)
                cursor = line.index(after: closeIdx)
            } else {
                break
            }
        }

        let remaining = String(line[cursor...])
        return (timestamps, remaining)
    }

    private static func parseTimestamp(_ value: String) -> TimeInterval? {
        let parts = value.split(separator: ":")
        guard parts.count == 2,
              let minutes = Double(parts[0]) else { return nil }

        let secPart = parts[1].replacingOccurrences(of: ",", with: ".")
        guard let seconds = Double(secPart) else { return nil }
        return minutes * 60 + seconds
    }
}
