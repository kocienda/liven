// A setup program that plays a script: the tests' stand-in for a project's own staging program.
//
// The script is JSON lines, each a request object without an `id` (`{"method": "anchor", "name": …}`), sent in order on
// the shoot socket. Each answer is printed as one JSON line. The first answer that fails ends the program with exit 1,
// unless its request carries `"expect_error": true`, which is taken off before the request is sent.

import Foundation
import LivenShoot

public enum FakeSetup {
    /// Plays `script` against the shoot socket at `socket`, printing each answer; gives the exit status.
    public static func run(script: String, socket: String, print say: (String) -> Void = { print($0) }) -> Int32 {
        guard let data = FileManager.default.contents(atPath: script), let text = String(data: data, encoding: .utf8) else {
            say(line(["ok": false, "error": "cannot read the script \(script)"]))
            return 1
        }
        let client: WireClient
        do {
            client = try WireClient.connect(path: socket, timeout: 10)
        } catch {
            say(line(["ok": false, "error": "cannot reach \(socket): \(error)"]))
            return 1
        }
        defer { client.close() }
        for raw in text.split(separator: "\n") where !raw.trimmingCharacters(in: .whitespaces).isEmpty {
            guard let object = try? JSONSerialization.jsonObject(with: Data(raw.utf8)) as? [String: Any],
                  let method = object["method"] as? String else {
                say(line(["ok": false, "error": "a script line is not a request: \(raw)"]))
                return 1
            }
            var fields = object
            fields["method"] = nil
            let expectError = fields.removeValue(forKey: "expect_error") as? Bool ?? false
            do {
                let value = try client.call(method, fields, timeout: 60)
                say(line(["ok": true, "value": value]))
            } catch {
                say(line(["ok": false, "error": (error as? WireError)?.message ?? "\(error)"]))
                if !expectError { return 1 }
            }
        }
        return 0
    }

    private static func line(_ object: [String: Any]) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys, .fragmentsAllowed]) else {
            return "{\"ok\":false,\"error\":\"an answer JSON cannot write\"}"
        }
        return String(decoding: data, as: UTF8.self)
    }
}
