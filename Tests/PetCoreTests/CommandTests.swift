import PetCore

func commandTests() {
    func parse(_ arguments: [String], as name: String = "/usr/local/bin/pet") -> Command {
        Command.parse(name: name, arguments: arguments)
    }
    func isInvalid(_ command: Command) -> Bool {
        if case .invalid = command { return true }
        return false
    }
    let app = "/Applications/BlobCat.app/Contents/MacOS/BlobCat"

    check(parse(["notify", "0"]) == .notify(exitCode: 0), "notify success")
    check(parse(["notify", "2"]) == .notify(exitCode: 2), "notify failure")
    check(parse(["notify", "255"], as: app) == .notify(exitCode: 255), "app binary takes commands")
    check(isInvalid(parse(["notify"])), "missing code")
    check(isInvalid(parse(["notify", "0", "1"])), "extra argument")
    check(isInvalid(parse(["notify", "ok"])), "non numeric code")
    check(isInvalid(parse(["notify", "-1"])), "negative code")
    check(isInvalid(parse(["notify", "256"])), "code too large")
    check(isInvalid(parse(["dance"])), "unknown command")
    check(isInvalid(parse(["--dance"], as: app)), "unknown option to app")

    check(parse(["git", "commit"]) == .git(.gitCommit), "git commit")
    check(parse(["git", "push"], as: app) == .git(.gitPush), "hooks call the app binary")
    check(parse(["git", "install"]) == .installHooks, "install hooks")
    check(parse(["claude", "done"]) == .claude(.claudeDone), "claude done")
    check(isInvalid(parse(["claude"])), "bad claude usage")
    check(isInvalid(parse(["git"])) && isInvalid(parse(["git", "rebase"])), "bad git usage")
    check(parse([]) == .help, "bare pet shows help")
    check(parse([], as: "pet") == .help, "bare pet found on PATH")
    check(parse(["--help"], as: app) == .help, "help flag")
    check(parse([], as: app) == .launch, "app launches")
    check(parse(["-psn_0_12345"], as: app) == .launch, "Finder argument")
    check(parse(["-NSDocumentRevisionsDebugMode", "YES"], as: app) == .launch, "AppKit argument")
    check(parse(["-AppleLanguages", "(en)"], as: app) == .launch, "language argument")

    check(Command.event(forExitCode: 0) == .buildSucceeded, "zero celebrates")
    check(Command.event(forExitCode: 1) == .buildFailed, "non-zero sulks")
}
