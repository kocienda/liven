// liven grants — what Liven's agent holds of the permissions macOS asks of a recorder, and a way to ask for the rest.
//
//     liven grants                  Screen Recording and Accessibility as the agent holds them
//     liven grants --request        ask macOS for each one the agent lacks and open its pane of System Settings
//     liven grants --open <grant>   open the pane of System Settings for screen-recording or accessibility
//     liven grants --json           the report as one JSON object
//     liven grants --install        install this Liven.app's agent where it runs and register it, and say where
//
// The command never asks for a grant itself: macOS would charge the request to the terminal or app that ran it. It
// installs the agent its own Liven.app carries where agents run, outside any app, opens it there through
// LaunchServices, and asks the agent (`LivenShoot`'s `Agent.swift`).

import AppKit
import Foundation
import LivenShoot

let grantsUsage = """
usage: liven grants [--request | --open screen-recording|accessibility | --install] [--json]
"""

/// The agent the Liven.app this command sits in carries, if it sits in one.
func carriedAgent() -> URL? {
    let executable = URL(fileURLWithPath: CommandLine.arguments[0]).standardizedFileURL
    let own = Bundle.main.executableURL ?? executable
    guard let bundled = LivenAgent.bundled(beside: own),
          FileManager.default.fileExists(atPath: bundled.appendingPathComponent("Contents/Info.plist").path) else { return nil }
    return bundled
}

/// The agent installed from this Liven.app where it carries one, then reached through LaunchServices; on failure,
/// `liven: <verb>: <reason>` and exit 1.
func reachedAgent(_ verb: String) -> AgentClient {
    if let carried = carriedAgent() {
        do { try LivenAgent.install(from: carried) } catch { fail("\(verb): \(error)") }
    } else if !FileManager.default.fileExists(atPath: LivenAgent.installed.path) {
        fail("\(verb): no Liven agent was found: run the liven inside a built Liven.app, or build one with ./build")
    }
    do {
        return try AgentClient.reach()
    } catch {
        fail("\(verb): \(error)")
    }
}

/// The `grants` verb: never returns.
func runGrants(_ args: [String]) -> Never {
    var request = false
    var install = false
    var open: AgentGrants.Grant?
    var json = false
    var i = 0
    while i < args.count {
        switch args[i] {
        case "--request": request = true
        case "--install": install = true
        case "--json": json = true
        case "--open":
            guard i + 1 < args.count, let grant = AgentGrants.Grant(rawValue: args[i + 1]) else { fail(grantsUsage, code: 2) }
            open = grant
            i += 1
        default: fail(grantsUsage, code: 2)
        }
        i += 1
    }
    if [request, open != nil, install].filter({ $0 }).count > 1 { fail(grantsUsage, code: 2) }

    if let open {
        NSWorkspace.shared.open(open.settings)
        exit(0)
    }
    let carried = carriedAgent()
    if let carried {
        do {
            try LivenAgent.install(from: carried)
        } catch {
            fail("grants: \(error)")
        }
    } else if install || !FileManager.default.fileExists(atPath: LivenAgent.installed.path) {
        fail("grants: no Liven agent was found: run the liven inside a built Liven.app, or build one with ./build")
    }
    if install {
        print(LivenAgent.installed.path)
        exit(0)
    }
    let client: AgentClient
    do {
        client = try AgentClient.reach()
    } catch {
        fail("grants: \(error)")
    }
    defer { client.close() }
    var grants: AgentGrants
    do {
        grants = try client.grants()
        if request {
            for grant in grants.missing {
                grants = try client.request(grant)
                NSWorkspace.shared.open(grant.settings)
            }
        }
    } catch {
        fail("grants: \(error)")
    }
    // When macOS last showed the agent its Screen Recording alert and shows it again, where its record says.
    let approval = CaptureApproval.read(app: client.hello.path, bundleID: client.hello.agent)
    if json {
        var object = grants.raw
        object["agent"] = client.hello.raw
        object["ownsItsGrants"] = client.hello.ownsItsGrants
        if let approval { object["screenRecordingAlert"] = approval.raw }
        let data = (try? JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys])) ?? Data()
        print(String(decoding: data, as: UTF8.self))
    } else {
        print(GrantsReport.text(grants, hello: client.hello, approval: approval))
    }
    exit(0)
}
