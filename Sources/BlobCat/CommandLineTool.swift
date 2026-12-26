import Foundation
import PetCore

/// `pet notify <code>`. The command and the running app talk over distributed
/// notifications, which never leave this Mac. The app answers every request,
/// so the command can tell when nothing is running.
enum CommandLineTool {
    private static let request = Notification.Name("local.blobcat.notify")
    private static let reply = Notification.Name("local.blobcat.notify.reply")
    private static let replyTimeout: TimeInterval = 2
    /// Only build, git and Claude Code news are accepted from other processes.
    private static let accepted: [PetEvent] = [.buildSucceeded, .buildFailed, .gitCommit, .gitPush, .gitMerge,
                                               .claudeStart, .claudeWaiting, .claudeDone]

    /// Returns an exit status if `arguments` was a command, nil to launch the app.
    static func run(_ arguments: [String]) -> Int32? {
        switch Command.parse(name: CommandLine.arguments[0], arguments: arguments) {
        case .launch:
            return nil
        case .help:
            print(Command.usage)
            return 0
        case .invalid(let reason):
            complain("pet: \(reason)\n\(Command.usage)")
            return 64    // EX_USAGE
        case .notify(let code):
            return deliver(Command.event(forExitCode: code))
        case .git(let event), .claude(let event):
            return deliver(event)
        case .installHooks:
            return GitHooks.install()
        }
    }

    private static func deliver(_ event: PetEvent) -> Int32 {
        if send(event) { return 0 }
        complain("pet: BlobCat did not answer. Is it running?")
        return 69    // EX_UNAVAILABLE
    }

    /// In the running app: receive events sent by the command.
    static func listen(onEvent: @escaping (PetEvent) -> Void) {
        let center = DistributedNotificationCenter.default()
        // The observer lasts as long as the app, so its token is not kept.
        _ = center.addObserver(forName: request, object: nil, queue: .main) { note in
            // The object is "<request id> <event>".
            let parts = (note.object as? String)?.split(separator: " ").map(String.init) ?? []
            guard parts.count == 2, let event = PetEvent(rawValue: parts[1]),
                  accepted.contains(event) else { return }
            center.postNotificationName(reply, object: parts[0], userInfo: nil,
                                        deliverImmediately: true)
            onEvent(event)
        }
    }

    /// True once the app confirms it got the event.
    private static func send(_ event: PetEvent) -> Bool {
        let center = DistributedNotificationCenter.default()
        let id = UUID().uuidString
        var answered = false
        let observer = center.addObserver(forName: reply, object: id, queue: nil) { _ in
            answered = true
        }
        defer { center.removeObserver(observer) }
        // The app is never the active one, so ask for immediate delivery.
        center.postNotificationName(request, object: "\(id) \(event.rawValue)", userInfo: nil,
                                    deliverImmediately: true)
        let deadline = Date(timeIntervalSinceNow: replyTimeout)
        while !answered && Date() < deadline {
            _ = RunLoop.current.run(mode: .default, before: Date(timeIntervalSinceNow: 0.05))
        }
        return answered
    }

    private static func complain(_ text: String) {
        FileHandle.standardError.write(Data((text + "\n").utf8))
    }
}
