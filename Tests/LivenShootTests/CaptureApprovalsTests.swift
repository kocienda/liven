// The approvals record's entry for Liven's agent, and the line `liven grants` says of it.

import Foundation
import LivenShoot
import XCTest

final class CaptureApprovalsTests: XCTestCase {
    private let agentPath = "/Users/someone/Library/Application Support/Liven/Agent/LivenAgent.app"
    private let alerted = Date(timeIntervalSince1970: 1_796_750_000)

    private func entry(hint: Date? = nil, policy: Double? = 2_592_000) -> [String: Any] {
        var entry: [String: Any] = ["kScreenCaptureApprovalLastAlerted": alerted,
                                    "kScreenCaptureApprovalLastUsed": alerted,
                                    "kScreenCaptureAlertableUsageCount": 10]
        if let hint { entry["kScreenCapturePrivacyHintDate"] = hint }
        if let policy { entry["kScreenCapturePrivacyHintPolicy"] = policy }
        return entry
    }

    func testTheAgentIsFoundByItsFileURLAndThenItsBundleID() {
        let next = alerted.addingTimeInterval(2_592_000)
        let key = "file:///Users/someone/Library/Application%20Support/Liven/Agent/LivenAgent.app/"
        let byURL = CaptureApproval.entry(in: [key: entry(hint: next), "other.app": entry()], app: agentPath,
                                          bundleID: LivenAgent.bundleID)
        XCTAssertEqual(byURL, CaptureApproval(lastAlerted: alerted, nextAlert: next, policyDays: 30))
        let byID = CaptureApproval.entry(in: [LivenAgent.bundleID: entry(policy: 7_776_000)], app: agentPath,
                                         bundleID: LivenAgent.bundleID)
        XCTAssertEqual(byID?.policyDays, 90)
        XCTAssertEqual(byID?.nextAlert, alerted.addingTimeInterval(7_776_000))
        XCTAssertNil(CaptureApproval.entry(in: ["other.app": entry()], app: agentPath, bundleID: LivenAgent.bundleID))
        XCTAssertNil(CaptureApproval.entry(in: [LivenAgent.bundleID: ["kScreenCaptureApprovalLastUsed": alerted]],
                                           app: agentPath, bundleID: LivenAgent.bundleID))
    }

    func testARecordThatCannotBeReadIsNoAnswer() throws {
        let missing = FileManager.default.temporaryDirectory.appendingPathComponent("no-approvals-\(UUID().uuidString).plist")
        XCTAssertNil(CaptureApproval.read(app: agentPath, bundleID: LivenAgent.bundleID, from: missing))
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("approvals-\(UUID().uuidString).plist")
        defer { try? FileManager.default.removeItem(at: file) }
        let data = try PropertyListSerialization.data(fromPropertyList: [LivenAgent.bundleID: entry()], format: .binary, options: 0)
        try data.write(to: file)
        XCTAssertEqual(CaptureApproval.read(app: agentPath, bundleID: LivenAgent.bundleID, from: file)?.lastAlerted, alerted)
    }

    func testTheReportSaysWhenTheAlertComesAgainOrThatItIsDue() {
        let hello = AgentHello(agent: LivenAgent.bundleID, path: agentPath, pid: 12, responsible: LivenAgent.bundleID)
        let approval = CaptureApproval(lastAlerted: alerted, nextAlert: alerted.addingTimeInterval(2_592_000), policyDays: 30)
        let grants = AgentGrants(screenRecording: true, accessibility: true)
        let day = DateFormatter()
        day.dateFormat = "yyyy-MM-dd"
        let before = GrantsReport.text(grants, hello: hello, approval: approval, now: alerted.addingTimeInterval(86_400))
        XCTAssertTrue(before.contains("macOS last asked on \(day.string(from: alerted)) and asks again from "
            + "\(day.string(from: approval.nextAlert)), at the agent's first recording after it (every 30 days)."))
        let after = GrantsReport.text(grants, hello: hello, approval: approval, now: approval.nextAlert)
        XCTAssertTrue(after.contains("asks again at the agent's next recording"))
        XCTAssertFalse(GrantsReport.text(grants, hello: hello).contains("macOS last asked"))
    }
}
