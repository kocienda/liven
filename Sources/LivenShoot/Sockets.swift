import Foundation

/// The folder a shoot's two sockets live in: `/tmp/liven-<uid>-<the shoot id's first 8 characters>/`, owner-only, with
/// `subject.sock`, where the subject listens, and `shoot.sock`, where Liven listens for the setup program.
///
/// A unix socket's path is at most 103 bytes on macOS, and the temporary folder under `/var/folders/…` can push one near
/// that, so the folder is short and under `/tmp`. It is removed when the shoot ends, whether or not it succeeded.
public struct ShootSockets: Sendable {
    /// The longest path a unix socket may have on macOS: `sun_path` is 104 bytes with its terminator.
    public static let longestPath = 103

    public let folder: String
    public var subject: String { folder + "/subject.sock" }
    public var shoot: String { folder + "/shoot.sock" }

    /// Makes the folder for the shoot `id`, mode 0700, replacing a stale one of the same name that this user owns.
    public static func make(id: String) throws -> ShootSockets {
        let short = String(id.prefix(8))
        guard !short.isEmpty, short.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "-" }) else {
            throw WireError.socket("a shoot id must start with letters or digits, not \"\(id)\"")
        }
        let sockets = ShootSockets(folder: "/tmp/liven-\(getuid())-\(short)")
        for path in [sockets.subject, sockets.shoot] where path.utf8.count > longestPath {
            throw WireError.socket("the socket path \(path) is longer than \(longestPath) bytes")
        }
        let files = FileManager.default
        if let kind = try? files.attributesOfItem(atPath: sockets.folder)[.type] as? FileAttributeType {
            guard kind == .typeDirectory else { throw WireError.socket("\(sockets.folder) is in the way and is not a folder") }
            try files.removeItem(atPath: sockets.folder)
        }
        do {
            try files.createDirectory(atPath: sockets.folder, withIntermediateDirectories: false,
                                      attributes: [.posixPermissions: 0o700])
        } catch {
            throw WireError.socket("cannot make \(sockets.folder): \(error.localizedDescription)")
        }
        guard chmod(sockets.folder, 0o700) == 0 else { throw WireError.socket("cannot make \(sockets.folder) owner-only") }
        return sockets
    }

    /// Removes the folder and the sockets in it; a folder already gone is not an error.
    public func remove() {
        try? FileManager.default.removeItem(atPath: folder)
    }
}
