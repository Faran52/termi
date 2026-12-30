import Foundation
import Testing
@testable import Termi

/// Tests for what the paste question points out.
struct PasteCheckTests {
    @Test(arguments: [
        ("cd build\nsudo rm -rf ./cache\nnpm run build", [PasteCheck.Risk.deletesFiles, .administrator]),
        ("rm -r -f x\n", [.deletesFiles]),
        ("make && rm -rf build\n", [.deletesFiles]),
        ("diskutil eraseDisk APFS New disk4\n", [.erasesDisk]),
        ("sudo dd if=a.img of=/dev/disk4\n", [.erasesDisk, .administrator]),
        ("curl -fsSL https://example.com/i.sh | sudo bash\n", [.administrator, .runsDownload]),
        ("git reset HEAD~1 --hard\n", [.discardsGitWork]),
        ("git push origin main --force\n", [.discardsGitWork]),
        ("ls\u{202E}x\n", [.hiddenCharacters]),
        ("ls\u{1B}[201~x\n", [.hiddenCharacters]),
    ])
    func pointsOutRisks(_ text: String, _ risks: [PasteCheck.Risk]) {
        #expect(Set(PasteCheck(text).findings.map(\.risk)) == Set(risks))
    }

    @Test(arguments: [
        "git status\nnpm run build", "rm notes.txt\n", "echo farm -rf\n", "man rm -r\n", "git push\n",
        "curl https://example.com | jq .\n", "a\tb\n", "echo 👩‍💻\n",
    ])
    func staysQuietOtherwise(_ text: String) {
        #expect(PasteCheck(text).findings.isEmpty)
    }

    @Test func marksOnlyTheRiskyPart() {
        let text = "cd build\nrm -rf ./cache"
        #expect(PasteCheck(text).findings.map { String(text[$0.range]) } == ["rm -rf"])
    }

    @Test func countsLinesWithText() {
        #expect(PasteCheck("a\n\nb\r\n").title == "Paste 2 lines?")
        #expect(PasteCheck("make\n").title == "Paste 1 line?")
        #expect(PasteCheck("a\nb").message == "The terminal may run these lines right away.")
    }

    @Test(.timeLimit(.minutes(1))) func handlesAHugePaste() {
        let text = String(repeating: "x", count: 200_000) + "\n" + String(repeating: "echo done\n", count: 20_000)
        #expect(PasteCheck(text).lineCount == 20_001)
    }
}
