// CaptureApprovals.swift — when macOS last asked about Screen Recording for Liven's agent and when it asks again.
//
// The system keeps, for each app that has captured the screen, the time it last showed its "is requesting to bypass
// the system private window picker" alert and the time from which it will show it again, in its approvals record,
// `~/Library/Group Containers/group.com.apple.replayd/ScreenCaptureApprovals.plist`. An app is keyed there by its file
// URL, a directory URL ending `/`, or by its bundle id. The alert is decided when a stream starts (`replayd`'s
// `presentPrivacyAlertIfRequiredForStreamConfig`), never in the middle of one. The record is the system's and not a
// public interface: a record that cannot be read, or holds no entry, is no answer, and nothing is said.

import Foundation

/// The approvals record's entry for one app.
public struct CaptureApproval: Equatable, Sendable {
    /// When the system last showed the app its Screen Recording alert.
    public var lastAlerted: Date
    /// From when it shows the alert again, at the app's first stream after it.
    public var nextAlert: Date
    /// The days between the two, 30 for most apps.
    public var policyDays: Int

    public init(lastAlerted: Date, nextAlert: Date, policyDays: Int) {
        self.lastAlerted = lastAlerted
        self.nextAlert = nextAlert
        self.policyDays = policyDays
    }

    /// The record where it stands on this Mac.
    public static var record: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Group Containers/group.com.apple.replayd/ScreenCaptureApprovals.plist")
    }

    /// The entry for the app at `path` with bundle id `bundleID`, read from the record's file; nil where it cannot be
    /// read or holds none.
    public static func read(app path: String, bundleID: String, from file: URL = record) -> CaptureApproval? {
        guard let data = try? Data(contentsOf: file),
              let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
        else { return nil }
        return entry(in: plist, app: path, bundleID: bundleID)
    }

    /// The entry for the app at `path` with bundle id `bundleID` in the record's values: its file URL first, then its
    /// bundle id.
    public static func entry(in record: [String: Any], app path: String, bundleID: String) -> CaptureApproval? {
        let key = URL(fileURLWithPath: path, isDirectory: true).absoluteString
        guard let entry = (record[key] ?? record[bundleID]) as? [String: Any],
              let last = entry["kScreenCaptureApprovalLastAlerted"] as? Date else { return nil }
        let policy = (entry["kScreenCapturePrivacyHintPolicy"] as? NSNumber)?.doubleValue ?? 30 * 86_400
        let next = entry["kScreenCapturePrivacyHintDate"] as? Date ?? last.addingTimeInterval(policy)
        return CaptureApproval(lastAlerted: last, nextAlert: next, policyDays: Int((policy / 86_400).rounded()))
    }

    /// Whether the alert is due at `now`: the next stream the agent starts may be met by it.
    public func due(at now: Date) -> Bool { now >= nextAlert }

    /// The entry as the report's JSON gives it, its dates as ISO 8601.
    public var raw: [String: Any] {
        let iso = ISO8601DateFormatter()
        return ["lastAlerted": iso.string(from: lastAlerted), "nextAlert": iso.string(from: nextAlert), "policyDays": policyDays]
    }
}
