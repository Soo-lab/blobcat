/// What a command line asks for. Pure parsing, so it can be tested without AppKit.
public enum Command: Equatable {
    /// Start the desktop pet.
    case launch
    case notify(exitCode: Int)
    case git(PetEvent)
    case installHooks
    case claude(PetEvent)
    case help
    /// Bad usage, with a sentence saying what was wrong.
    case invalid(String)

    public static let usage = """
        usage: pet notify <exit code>
               pet git install            (in a repository: react to commits and pushes)
               pet git commit|merge|push
               pet claude start|waiting|done
               pet help

        Tell the running BlobCat how a command went, for example:
          make; pet notify $?
        Exit code 0 celebrates, anything else sulks.
        """

    /// `name` is argv[0]; `arguments` is everything after it.
    public static func parse(name: String, arguments: [String]) -> Command {
        let isPet = name.split(separator: "/").last == "pet"
        guard let first = arguments.first else { return isPet ? .help : .launch }
        // macOS and Xcode tools may add these when they start an app.
        if !isPet && ["-psn_", "-NS", "-Apple"].contains(where: { first.hasPrefix($0) }) {
            return .launch
        }
        switch first {
        case "help", "-h", "--help":
            return .help
        case "notify":
            guard arguments.count == 2 else {
                return .invalid("notify takes exactly one exit code")
            }
            guard let code = Int(arguments[1]), (0...255).contains(code) else {
                return .invalid("'\(arguments[1])' is not an exit code (0 to 255)")
            }
            return .notify(exitCode: code)
        case "git":
            switch arguments.count == 2 ? arguments[1] : "" {
            case "install": return .installHooks
            case "commit": return .git(.gitCommit)
            case "merge": return .git(.gitMerge)
            case "push": return .git(.gitPush)
            default: return .invalid("git takes install, commit, merge or push")
            }
        case "claude":
            switch arguments.count == 2 ? arguments[1] : "" {
            case "start": return .claude(.claudeStart)
            case "waiting": return .claude(.claudeWaiting)
            case "done": return .claude(.claudeDone)
            default: return .invalid("claude takes start, waiting or done")
            }
        default:
            return .invalid("unknown command '\(first)'")
        }
    }

    /// The event a finished build sends to the pet.
    public static func event(forExitCode code: Int) -> PetEvent {
        code == 0 ? .buildSucceeded : .buildFailed
    }
}
