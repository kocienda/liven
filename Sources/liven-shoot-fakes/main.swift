// liven-shoot-fakes: the fakes the shoot's tests launch as processes.
//
//   liven-shoot-fakes subject [--socket <path>] [--anchors <json file>] [--log <file>]
//       a subject that speaks the subject protocol on <path> (default $LIVEN_FAKE_SOCKET) and exits 0 after `quit`;
//       the anchors file is a JSON object of anchor string to [x, y, w, h], and each request is appended to the log
//       file as a JSON line
//   liven-shoot-fakes setup --script <file>
//       a setup program: each JSON line of the script sent on $LIVEN_SHOOT_SOCKET and its answer printed; exits 1 at
//       the first failed answer whose request does not carry "expect_error": true
import Foundation
import LivenShootFakes

func fail(_ message: String, code: Int32 = 2) -> Never {
    FileHandle.standardError.write(Data("liven-shoot-fakes: \(message)\n".utf8))
    exit(code)
}

var arguments = Array(CommandLine.arguments.dropFirst())
guard let mode = arguments.first else {
    fail("usage: liven-shoot-fakes subject [--socket <path>] [--anchors <file>] [--log <file>] | setup --script <file>")
}
arguments.removeFirst()

var options: [String: String] = [:]
while let flag = arguments.first {
    arguments.removeFirst()
    guard flag.hasPrefix("--"), let value = arguments.first else { fail("\(flag) wants a value") }
    arguments.removeFirst()
    options[String(flag.dropFirst(2))] = value
}

switch mode {
case "subject":
    let known: Set<String> = ["socket", "anchors", "log"]
    if let unknown = options.keys.first(where: { !known.contains($0) }) { fail("subject takes no --\(unknown)") }
    guard let socket = options["socket"] ?? ProcessInfo.processInfo.environment["LIVEN_FAKE_SOCKET"] else {
        fail("subject needs --socket or $LIVEN_FAKE_SOCKET")
    }
    var anchors: [String: [Double]] = [:]
    if let file = options["anchors"] {
        guard let data = FileManager.default.contents(atPath: file),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            fail("cannot read the anchors in \(file)", code: 1)
        }
        for (name, value) in object {
            guard let numbers = value as? [NSNumber], numbers.count == 4 else {
                fail("the anchor \(name) in \(file) is not [x, y, w, h]", code: 1)
            }
            anchors[name] = numbers.map(\.doubleValue)
        }
    }
    do {
        let subject = try FakeSubject(path: socket, anchors: anchors, logFile: options["log"])
        subject.waitUntilQuit()
        subject.stop()
    } catch {
        fail("\(error)", code: 1)
    }
case "setup":
    if let unknown = options.keys.first(where: { $0 != "script" }) { fail("setup takes no --\(unknown)") }
    guard let script = options["script"] else { fail("setup needs --script") }
    guard let socket = ProcessInfo.processInfo.environment["LIVEN_SHOOT_SOCKET"] else { fail("setup needs $LIVEN_SHOOT_SOCKET") }
    exit(FakeSetup.run(script: script, socket: socket))
default:
    fail("no mode \(mode); the modes are: subject, setup")
}
