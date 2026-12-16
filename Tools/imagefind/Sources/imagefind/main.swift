import Foundation
import ImageFindKit

let usage = """
usage: imagefind "<query>" --out <dir> [options]
       imagefind --pages <url>... --out <dir> [options]

Finds reference photographs across the open web and fetches them into <dir>, numbered, with manifest.md,
manifest.json and contact.png. For looking and measuring only: keep them in scratch/ and delete them when done.

  --out <dir>            where to write (required)
  --count <n>            images wanted (20)
  --min <px>             least pixels on the short side (600)
  --per-domain <n>       most images from one site (3)
  --exclude <domain>     a domain never to use, beside the built-in list (repeatable)
  --exclude-file <file>  domains never to use, one a line
  --pages <url>...       read these pages for their images (with or without a query)
  --web-pages <n>        web-search result pages read for images (10)
  --per-page <n>         most candidates taken from one page (8)
  --sources <a,b,...>    sources to ask: \(Search.sourceNames.joined(separator: ", "))
                         (all but \(Search.optIn.map(\.0).joined(separator: " and ")), which give mostly junk)
  --timeout <s>          seconds before a request is given up (8)
  --replace              write over a run already in <dir>
  --json                 print the manifest as JSON

Keys, all optional, from the environment or the nearest .secrets file (NAME=value a line) from here up:
KAGI_API_KEY, one paid request a run; BRAVE_SEARCH_API_KEY; GOOGLE_CSE_KEY with GOOGLE_CSE_ID.
Never used: \(Blocklist.builtIn.joined(separator: ", ")).
"""

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("imagefind: \(message)\n".utf8))
    exit(2)
}

var args = Array(CommandLine.arguments.dropFirst())
var query: String?
var out: String?
var options = (count: 20, min: 600, perDomain: 3, webPages: 10, perPage: 8, timeout: 8.0)
var exclude: [String] = []
var pages: [URL] = []
var sources: Set<String>?
var replace = false
var json = false

func value(_ flag: String) -> String {
    guard !args.isEmpty else { fail("\(flag) needs a value") }
    return args.removeFirst()
}
func number(_ flag: String) -> Int {
    guard let n = Int(value(flag)), n > 0 else { fail("\(flag) needs a positive whole number") }
    return n
}

while !args.isEmpty {
    let a = args.removeFirst()
    switch a {
    case "-h", "--help": print(usage); exit(0)
    case "--out": out = value(a)
    case "--count": options.count = number(a)
    case "--min": options.min = number(a)
    case "--per-domain": options.perDomain = number(a)
    case "--web-pages": options.webPages = number(a)
    case "--per-page": options.perPage = number(a)
    case "--timeout": options.timeout = Double(number(a))
    case "--exclude": exclude.append(value(a))
    case "--exclude-file":
        do { exclude += try Blocklist.read(file: URL(fileURLWithPath: value(a))) } catch { fail("cannot read the exclude file: \(error.localizedDescription)") }
    case "--sources":
        let names = Set(value(a).split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) })
        if let bad = names.first(where: { !Search.sourceNames.contains($0) }) { fail("no source named \(bad)") }
        sources = names
    case "--pages":
        while let next = args.first, !next.hasPrefix("--") {
            args.removeFirst()
            guard let u = URL(string: next), u.scheme == "https" || u.scheme == "http" else { fail("not a web address: \(next)") }
            pages.append(u)
        }
    case "--replace": replace = true
    case "--json": json = true
    default:
        if a.hasPrefix("--") { fail("unknown flag \(a)\n\n\(usage)") }
        guard query == nil else { fail("one query only; quote it") }
        query = a
    }
}

guard let out else { fail("--out is required\n\n\(usage)") }
guard query != nil || !pages.isEmpty else { fail("give a query or --pages\n\n\(usage)") }

var o = Search.Options(query: query, out: URL(fileURLWithPath: out))
o.pages = pages
o.count = options.count
o.policy = Policy(minShortSide: options.min, perDomain: options.perDomain)
o.exclude = exclude
o.webPages = options.webPages
o.perPage = options.perPage
o.sources = sources
o.timeout = options.timeout
o.replace = replace

let outcome: Search.Outcome
do {
    let here = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    outcome = try await Search(options: o, environment: Secrets.environment(ProcessInfo.processInfo.environment, from: here)).run()
} catch {
    fail("\(error)")
}
let m = outcome.manifest

func report() -> String {
    var s = "sources:\n"
    let width = m.sources.map(\.name.count).max() ?? 0
    for r in m.sources {
        s += "  " + r.name.padding(toLength: width, withPad: " ", startingAt: 0) + "  " + String(format: "%4d", r.candidates) + "  " + r.note + "\n"
    }
    s += "tally: " + m.tally.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", ") + "\n"
    if !m.droppedHosts.isEmpty {
        s += "hosts dropped: " + m.droppedHosts.sorted { $0.key < $1.key }.map { "\($0.key) (\($0.value))" }.joined(separator: ", ") + "\n"
    }
    s += "kept \(m.images.count) of \(o.count) from \(m.domains) domains into \(outcome.folder.path): manifest.md, manifest.json"
    s += m.images.isEmpty ? "\n" : ", contact.png\n"
    return s
}

if json {
    FileHandle.standardOutput.write((try? m.json()) ?? Data())
    print()
    FileHandle.standardError.write(Data(report().utf8))
} else {
    for e in m.images { print("\(e.file)  \(e.width)×\(e.height)  \(e.domain)  \(e.image)") }
    print(report(), terminator: "")
}
exit(m.images.isEmpty ? 1 : 0)
