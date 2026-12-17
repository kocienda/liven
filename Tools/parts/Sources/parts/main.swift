import Foundation
import PartsKit

// parts: the commands the parts chain is held by. Run from the checkout's root, through `just parts`.
//
//   parts lists <part>   write the part's traced contours into its maquette, as the lists its points read
//   parts cage <part>    write the maquette's cage, its points and faces, from its grid of rows
//   parts check <part>   is the maquette the shape that was traced? Fails where a contour is unread or strays

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("parts: \(message)\n".utf8))
    exit(1)
}

let arguments = Array(CommandLine.arguments.dropFirst())
guard let command = arguments.first else { fail("usage: parts lists <part>") }

do {
    switch command {
    case "lists":
        guard arguments.count == 2 else { fail("usage: parts lists <part>") }
        let part = arguments[1]
        let folder = "notebooks/\(part)/maquette"
        let specPath = "\(folder)/contours.spec"
        let memberPath = "\(folder)/\(part).toml"
        guard let spec = try? String(contentsOfFile: specPath, encoding: .utf8) else { fail("no \(specPath)") }
        guard let member = try? String(contentsOfFile: memberPath, encoding: .utf8) else { fail("no \(memberPath)") }
        let lists = try ContourLists.lines(spec: spec, specPath: specPath, contoursFolder: "scratch/\(part)/contours")
        let written = try ContourLists.written(member: member, memberPath: memberPath, lists: lists)
        if written != member { try written.write(toFile: memberPath, atomically: true, encoding: .utf8) }
        print("\(memberPath): \(lists.count / 2) lists from \(specPath)")
    case "cage":
        guard arguments.count == 2 else { fail("usage: parts cage <part>") }
        let part = arguments[1]
        let folder = "notebooks/\(part)/maquette"
        let specPath = "\(folder)/cage.spec"
        let memberPath = "\(folder)/\(part).toml"
        guard let spec = try? String(contentsOfFile: specPath, encoding: .utf8) else { fail("no \(specPath)") }
        guard let member = try? String(contentsOfFile: memberPath, encoding: .utf8) else { fail("no \(memberPath)") }
        let grid = try CageGrid(spec: spec, specPath: specPath)
        let written = try ContourLists.written(
            member: member, memberPath: memberPath, lists: grid.lines(), begin: CageGrid.begin, end: CageGrid.end)
        if written != member { try written.write(toFile: memberPath, atomically: true, encoding: .utf8) }
        print("\(memberPath): a cage of \(grid.pointCount) points and \(grid.faceCount) faces from \(specPath)")
    case "check":
        guard arguments.count == 2 else { fail("usage: parts check <part>") }
        let files = PartFiles(part: arguments[1])
        try FileManager.default.createDirectory(atPath: files.scratch, withIntermediateDirectories: true)
        let check = try ContourCheck(part: files.part, files: files)
        let report = check.report()
        report.forEach { print($0) }
        let verdict = "\(check.passed ? "pass" : "fail") \(files.digest())"
        try ([verdict] + report).joined(separator: "\n").write(toFile: files.checkRecord, atomically: true, encoding: .utf8)
        print(check.passed ? "check: pass" : "check: FAIL")
        if !check.passed { exit(1) }
    default:
        fail("no command `\(command)`; there are `lists`, `cage` and `check`")
    }
} catch let error as PartsError {
    fail(error.description)
} catch {
    fail("\(error)")
}
