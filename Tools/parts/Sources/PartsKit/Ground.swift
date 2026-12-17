import Foundation

/// The ground the tool stands on, fixed by the tool and never by whoever runs it: the checkout's root from where the
/// binary is, the home folder from the user record, and every child it starts (`liven`, `claude`, git and Close's
/// checks) run by an absolute path with a set environment. A session could once choose the judge by the environment
/// and the working directory: `$LIVEN` named the program that drew the pictures, `CFFIXED_USER_HOME` moved where
/// `claude` was found, the tool read every path from where it was run and Close's checks went through `/bin/sh -c` on
/// the inherited `PATH`, so a folder of stand-ins took a one-line model from Block to `done`.
public enum Ground {
    /// The checkout a binary belongs to: the nearest folder above it, its links followed, that holds
    /// `Tools/parts/Package.swift`, or nil where none does.
    public static func root(ofTool executable: String) -> String? {
        var folder = URL(fileURLWithPath: executable).resolvingSymlinksInPath().deletingLastPathComponent()
        while folder.path != "/" {
            if FileManager.default.fileExists(atPath: folder.appendingPathComponent("Tools/parts/Package.swift").path) {
                return folder.path
            }
            folder = folder.deletingLastPathComponent()
        }
        return nil
    }

    /// The checkout this running tool belongs to, found from its own binary.
    public static var toolRoot: String? {
        Bundle.main.executablePath.flatMap(root(ofTool:))
    }

    /// The folder the tool works in: the checkout's root, which `parts` makes its working directory from its own
    /// binary before anything else, so every path the tool reads is the checkout's. A test stands in a sandbox's.
    public static var here: String { FileManager.default.currentDirectoryPath }

    /// The user's home folder, from the user record and never from `HOME` or `CFFIXED_USER_HOME`.
    public static var home: String {
        guard let record = getpwuid(getuid()), let dir = record.pointee.pw_dir else { return "/var/empty" }
        return String(cString: dir)
    }

    /// The user's name, from the user record.
    static var user: String {
        guard let record = getpwuid(getuid()), let name = record.pointee.pw_name else { return "" }
        return String(cString: name)
    }

    /// The user's temporary folder, from the system and never from `TMPDIR`.
    static var temporary: String {
        var buffer = [CChar](repeating: 0, count: Int(PATH_MAX))
        guard confstr(_CS_DARWIN_USER_TEMP_DIR, &buffer, buffer.count) > 0 else { return "/tmp/" }
        return String(cString: buffer)
    }

    /// The fixed `PATH` a child runs on: the system's folders and the places tools are installed, none of them read
    /// from the environment.
    public static var path: String {
        ["/usr/bin", "/bin", "/usr/sbin", "/sbin", "/opt/homebrew/bin", "/usr/local/bin", "\(home)/.local/bin"].joined(separator: ":")
    }

    /// The whole environment every child is started with, and nothing of the tool's own.
    public static var environment: [String: String] {
        ["HOME": home, "USER": user, "LOGNAME": user, "PATH": path, "TMPDIR": temporary, "LANG": "en_US.UTF-8"]
    }

    /// A process for an executable at an absolute path, run from `folder` (the checkout's root unless said) with the
    /// set environment.
    public static func process(_ executable: String, _ arguments: [String], in folder: String? = nil) -> Process {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        process.currentDirectoryURL = URL(fileURLWithPath: folder ?? here)
        process.environment = environment
        return process
    }
}
