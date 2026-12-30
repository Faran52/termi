import Foundation

/// What the paste question says about a text: how many lines it has and which
/// parts deserve a second look. It only points things out: a paste without
/// findings is not proven safe.
struct PasteCheck {
    enum Risk: CaseIterable {
        case deletesFiles
        case erasesDisk
        case administrator
        case runsDownload
        case discardsGitWork
        case hiddenCharacters

        var message: String {
            switch self {
            case .deletesFiles: "It deletes files."
            case .erasesDisk: "It can erase a disk."
            case .administrator: "It runs as administrator."
            case .runsDownload: "It runs a script from the internet."
            case .discardsGitWork: "It can discard Git work."
            case .hiddenCharacters: "It contains hidden characters."
            }
        }
    }

    struct Finding: Equatable {
        let risk: Risk
        let range: Range<String.Index>
    }

    let lineCount: Int
    let findings: [Finding]

    /// Longer lines are data rather than commands. Skipping their command
    /// patterns keeps a huge paste from holding up the question.
    private static let longestCommand = 4096

    init(_ text: String) {
        var lineCount = 0
        var findings: [Finding] = []
        for line in text.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline) {
            if line.contains(where: { !$0.isWhitespace }) { lineCount += 1 }
            findings += Self.hiddenCharacters(in: line)
            guard line.utf8.count <= Self.longestCommand else { continue }
            findings += Self.commands(in: line)
        }
        self.lineCount = lineCount
        self.findings = findings
    }

    var title: String {
        lineCount == 1 ? "Paste 1 line?" : "Paste \(lineCount) lines?"
    }

    /// One sentence for each kind of risk, else what a paste like this can do.
    var message: String {
        let found = Risk.allCases.filter { risk in findings.contains { $0.risk == risk } }
        guard !found.isEmpty else { return "The terminal may run these lines right away." }
        return found.map(\.message).joined(separator: " ")
    }

    /// The words every pattern below needs. Checking for them first is much
    /// faster than running the patterns on each line of a long paste.
    private static let commandWords: [String.UTF8View] = [
        "sudo", "doas", "rm", "mkfs", "diskutil", "dd", "git", "curl", "wget",
    ].map(\.utf8)

    private static func mayHoldCommand(_ line: Substring) -> Bool {
        line.utf8.split(whereSeparator: { !(UInt8(ascii: "a")...UInt8(ascii: "z")).contains($0) })
            .contains { word in commandWords.contains { $0.elementsEqual(word) } }
    }

    private static func commands(in line: Substring) -> [Finding] {
        guard mayHoldCommand(line) else { return [] }

        // A command stands at the start of the line or after a separator or
        // one of the words that run another command.
        let start = #/(?:^|[;&|(`]|\b(?:sudo|doas|xargs|then|do|else|exec|env|time)\s)\s*$/#
        let patterns: [(Risk, Regex<Substring>)] = [
            (.administrator, #/\b(?:sudo|doas)\b/#),
            (.deletesFiles, #/\brm\s+(?:-\S+\s+)*-(?:[a-zA-Z]*[rRf][a-zA-Z]*|-recursive|-force)\b/#),
            (.erasesDisk, #/\b(?:mkfs\S*|diskutil\s+(?:erase|partition|zero|secureErase)\w*|dd\s[^|;&]*\bof=\S+)/#),
            (.discardsGitWork, #/\bgit\s+(?:reset\s[^|;&]*--hard|clean\s+-\w*f\w*|push\s[^|;&]*(?:--force\b|-f\b))/#),
        ]
        var findings: [Finding] = []
        for (risk, pattern) in patterns {
            for match in line.matches(of: pattern)
            where line[..<match.range.lowerBound].firstMatch(of: start) != nil {
                findings.append(Finding(risk: risk, range: match.range))
            }
        }
        let download = #/\b(?:curl|wget)\s[^|;&]*\|\s*(?:sudo\s+)?(?:\S*/)?(?:sh|bash|zsh|python3?|ruby|perl|node)\b/#
        findings += line.matches(of: download).map { Finding(risk: .runsDownload, range: $0.range) }
        return findings
    }

    /// Control, invisible and text-reversing characters, except tabs.
    private static func hiddenCharacters(in line: Substring) -> [Finding] {
        guard line.unicodeScalars.contains(where: isHidden) else { return [] }
        return line.indices.compactMap { index in
            let scalars = line[index].unicodeScalars
            // Emoji are built with joiners, which are not hidden there.
            guard !scalars.contains(where: \.properties.isEmoji) || scalars.count == 1,
                  scalars.contains(where: isHidden) else { return nil }
            return Finding(risk: .hiddenCharacters, range: index..<line.index(after: index))
        }
    }

    private static func isHidden(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x09: false
        case 0x00...0x1F, 0x7F...0x9F: true
        case 0x200B, 0x200E...0x200F, 0x202A...0x202E, 0x2060, 0x2066...0x2069, 0xFEFF: true
        default: false
        }
    }
}
