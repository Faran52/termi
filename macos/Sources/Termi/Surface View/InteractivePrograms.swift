import Foundation

/// Programs that stay open until the user leaves them, known by name.
enum InteractivePrograms {
    private static let names: Set<String> = [
        // Editors
        "vi", "vim", "nvim", "view", "vimdiff", "nano", "pico", "emacs", "hx", "helix", "micro", "kak",
        // Pagers and manuals
        "less", "more", "most", "man", "info", "bat", "glow",
        // Other machines and multiplexers
        "ssh", "mosh", "telnet", "et", "sftp", "tmux", "screen", "zellij",
        // Monitors
        "top", "htop", "btop", "glances", "watch", "k9s",
        // File managers and other full-screen tools
        "mc", "ranger", "nnn", "lf", "yazi", "fzf", "tig", "lazygit", "lazydocker", "gitui",
        // Shells
        "sh", "bash", "zsh", "fish", "nu",
    ]

    /// Prompts for a language or a database when run on their own; given a script or a
    /// query they do work.
    private static let interactiveAlone: Set<String> = [
        "python", "python3", "ipython", "node", "irb", "ghci", "lua", "swift", "bun", "deno",
        "psql", "mysql", "sqlite3", "redis-cli", "mongosh",
    ]

    /// Words that run the command after them.
    private static let wrappers: Set<String> = ["sudo", "doas", "command", "exec", "env", "time", "nocorrect", "noglob"]

    static func contains(commandLine: String) -> Bool {
        var words = commandLine.split(whereSeparator: \.isWhitespace).map(String.init)[...]
        // "FOO=bar sudo -E vim file": skip assignments, wrappers and the wrappers' flags.
        var wrapped = false
        while let word = words.first {
            if wrappers.contains(word) {
                wrapped = true
            } else if !(word.contains("=") || (wrapped && word.hasPrefix("-"))) {
                break
            }
            words.removeFirst()
        }
        guard let program = words.first?.split(separator: "/").last.map(String.init) else { return false }
        let arguments = words.dropFirst()
        if interactiveAlone.contains(program) { return arguments.isEmpty }
        guard names.contains(program) else { return false }
        // A shell given a script or a command does work.
        if ["sh", "bash", "zsh", "fish", "nu"].contains(program) {
            return arguments.allSatisfy { $0.hasPrefix("-") && !$0.hasPrefix("--") && !$0.contains("c") }
        }
        return true
    }
}
