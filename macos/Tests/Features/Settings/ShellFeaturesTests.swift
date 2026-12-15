import Testing

@testable import Termi

/// Tests for `ShellFeatures`, which switches one entry of `shell-integration-features`.
struct ShellFeaturesTests {
    @Test func readsDefaultsAndEntries() {
        #expect(ShellFeatures.isOn("fzf", in: nil, default: true))
        #expect(ShellFeatures.isOn("fzf", in: "no-cursor,sudo", default: true))
        #expect(!ShellFeatures.isOn("fzf", in: "sudo, no-fzf", default: true))
        #expect(ShellFeatures.isOn("sudo", in: "sudo", default: false))
        #expect(!ShellFeatures.isOn("autosuggestions", in: "false", default: true))
        #expect(ShellFeatures.isOn("sudo", in: "true", default: false))
        // The last entry wins.
        #expect(ShellFeatures.isOn("fzf", in: "no-fzf,fzf", default: true))
    }

    @Test func switchesOneEntryAndKeepsTheRest() {
        #expect(ShellFeatures.setting("fzf", on: false, in: nil, default: true) == "no-fzf")
        #expect(ShellFeatures.setting("fzf", on: false, in: "no-cursor,sudo", default: true)
            == "no-cursor,sudo,no-fzf")
        #expect(ShellFeatures.setting("fzf", on: true, in: "no-cursor,no-fzf", default: true) == "no-cursor")
        #expect(ShellFeatures.setting("autosuggestions", on: true, in: "no-autosuggestions", default: true) == "")
    }

    @Test func spellsOutTrueAndFalse() {
        #expect(ShellFeatures.setting("fzf", on: true, in: "false", default: true)
            == "no-cursor,no-sudo,no-title,no-ssh-env,no-ssh-terminfo,no-path,no-autosuggestions")
        #expect(ShellFeatures.setting("fzf", on: false, in: "true", default: true)
            == "cursor,sudo,title,ssh-env,ssh-terminfo,path,autosuggestions,no-fzf")
    }
}
