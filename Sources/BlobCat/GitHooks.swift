import Foundation

/// `pet git install`: makes the current repository tell the pet about commits, merges and pushes.
enum GitHooks {
    private static let marker = "# added by BlobCat"
    private static let hooks = [("post-commit", "commit"), ("post-merge", "merge"), ("pre-push", "push")]

    static func install() -> Int32 {
        guard let folder = hooksFolder() else {
            FileHandle.standardError.write(Data("pet: run this inside a git repository.\n".utf8))
            return 66
        }
        let executable = Bundle.main.executableURL?.resolvingSymlinksInPath().path ?? CommandLine.arguments[0]
        let quoted = "'" + executable.replacingOccurrences(of: "'", with: "'\\''") + "'"
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            for (name, event) in hooks {
                let file = folder.appendingPathComponent(name)
                // Runs in the background and never fails, so git is not slowed or stopped.
                let line = "\(quoted) git \(event) >/dev/null 2>&1 &"
                if let old = try? String(contentsOf: file, encoding: .utf8), !old.contains(marker) {
                    print("\(name): you already have this hook, left unchanged. To add the pet, put this in it:\n  \(line)")
                    continue
                }
                try "#!/bin/sh\n\(marker)\n\(line)\nexit 0\n".write(to: file, atomically: true, encoding: .utf8)
                try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: file.path)
                print("\(name): installed in \(folder.path)")
            }
        } catch {
            FileHandle.standardError.write(Data("pet: \(error.localizedDescription)\n".utf8))
            return 73
        }
        return 0
    }

    private static func hooksFolder() -> URL? {
        let git = Process(), pipe = Pipe()
        git.executableURL = URL(fileURLWithPath: "/usr/bin/git")
        git.arguments = ["rev-parse", "--git-path", "hooks"]
        git.standardOutput = pipe
        git.standardError = FileHandle.nullDevice
        guard (try? git.run()) != nil else { return nil }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        git.waitUntilExit()
        let path = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        return git.terminationStatus == 0 && !path.isEmpty ? URL(fileURLWithPath: path) : nil
    }
}
