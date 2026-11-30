import Foundation
import LivenAppCore
import LivenKit
import XCTest

/// The instructions both connections send are composed from the scene's manner: its style folder's, or the fallback's.
/// A Tooled scene's are the instructions sent before the manner was the style's, but for the sentences that named
/// Tooled's looks and for Tooled's manner text, which `Fixtures/instructions/` holds as they were, the manner as
/// `tooled-manner.md`, from before Tooled had one look; a style with a manner of its own speaks for
/// itself; and with no manner, nothing names one.
final class MannerInstructionsTests: XCTestCase {
    let fixtures = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/instructions")
    let reference = "## The three layers\n\nA scene, a style and props.\n\n### Names\n\nEvery thing has a name.\n\n### Clocks: a group's own time\n\nClocks.\n\n### The shapes\n\nThe shapes.\n\n#### Writing by hand\n\nBy hand.\n\n## The app\n\nThe app."
    let scene = URL(fileURLWithPath: "/fixed/project/card.liven"), prop = URL(fileURLWithPath: "/fixed/project/props/lamp.toml")
    let ref = URL(fileURLWithPath: "/fixed/liven.md"), checker = URL(fileURLWithPath: "/fixed/liven"), pictures = URL(fileURLWithPath: "/fixed/pictures", isDirectory: true)
    var scratch: URL!

    override func setUpWithError() throws {
        scratch = FileManager.default.temporaryDirectory.appendingPathComponent("liven-manner-\(UUID().uuidString)", isDirectory: true).resolvingSymlinksInPath()
        try FileManager.default.createDirectory(at: scratch, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: scratch)
    }

    func write(_ text: String, to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
    }

    /// The sentences that were rewritten on purpose, each as it reads now and as the goldens hold it.
    let rewritten = [
        // The app took Director's words: a prop is a cast member and its use a sprite, the canvas the Stage, a beat a
        // marker, Shared the External Cast, and the assistant is told the older words it may still be given.
        (" " + ClaudeCode.olderWords, ""),
        (": a cast member with `height` ", ": a prop with `height` "),
        ("\n\n" + ClaudeCode.olderMemberWords, ""),
        ("that a cast member is drawn ", "that a prop is drawn "),
        ("Write a cast member as they ", "Write a prop as they "),
        ("at a cast member in the ", "at a prop in the "),
        ("gives the member's file's path", "gives the prop file's path"),
        ("Change the cast member to do ", "Change the prop to do "),
        ("it. The cast member may be ", "it. The prop may be "),
        ("it a cast member the engine ", "it a prop the engine "),
        ("else. A cast member is drawn at rest;", "else. A prop is a member of the cast at rest;"),
        ("in the cast member that moves ", "in the prop that moves "),
        ("in the cast member an `id` ", "in the prop an `id` "),
        ("uses the cast member knows each ", "uses the prop knows each "),
        ("Draw the cast member in Tooled, ", "Draw the prop in Tooled, "),
        ("Write the cast member as the ", "Write the prop as the "),
        ("or a cast member with a ", "or a prop with a "),
        ("reads the cast member with the ", "reads the prop with the "),
        ("draw the cast member standing alone ", "draw the prop standing alone "),
        ("Where the cast member has a ", "Where the prop has a "),
        ("cast: the cast members, pictures and ", "cast: the props, pictures and "),
        ("anew. A cast member is put on the Stage as a sprite, a `[[shape]]` entry ", "anew. A prop is used with a `[[shape]]` entry "),
        ("member of the External Cast stands in ", "member of Shared stands in "),
        ("font of the External Cast's draws from ", "font of Shared's draws from "),
        ("member of the Built-In Cast is a cast member Liven carries: ", "member of Built In is a prop Liven carries: "),
        ("give its sprite `label =", "give its use `label ="),
        ("up. A cast member beside the ", "up. A prop beside the "),
        ("member that the Internal, External and Built-In Cast do not", "member that This Scene, Shared and Built In do not"),
        ("apart: the member's file holds", "apart: the prop file holds"),
        ("on the Stage: a move,", "on the canvas: a move,"),
        ("says the Stage shows a", "says the canvas shows a"),
        ("at a marker, check it", "at a beat, check it"),
        ("as the Stage's selection does.", "as the canvas's selection does."),
        ("scene a marker in `[beats]`", "scene a beat in `[beats]`"),
        ("to that marker by name,", "to that beat by name,"),
        ("and a marker that quotes", "and a beat that quotes"),
        ("is a marker cued to", "is a beat cued to"),
        ("idea a marker cued to", "idea a beat cued to"),
        ("to those markers; then run", "to those beats; then run"),
        ("where each marker's word is", "where each beat's word is"),
        ("saying which marker stands on", "saying which beat stands on"),
        ("a shape, sprite or group", "a shape, prop use or group"),
        ("member of the External Cast, call take_member ", "member of Shared, call take_member "),
        ("and the cast member's whole file, which ", "and the whole prop file, which "),
        ("or a marker's name, and", "or a beat's name, and"),
        ("to those markers; then read", "to those beats; then read"),
        ("with, its markers among it,", "with, its beats among it,"),
        ("at the cast member `/fixed/project/props/lamp.toml` in ", "at the prop `/fixed/project/props/lamp.toml` in "),
        ("asks. The cast member may be ", "asks. The prop may be "),
        ("Change the cast member, and any ", "Change the prop, and any "),
        ("everything a cast member can say: ", "everything a prop can say: "),
        ("reference a cast member is drawn ", "reference a prop is drawn "),
        ("what a cast member can say, ", "what a prop can say, "),
        ("`--size` the cast member's own `height`, ", "`--size` the prop's own `height`, "),
        ("pixels the cast member is drawn ", "pixels the prop is drawn "),
        ("beside the cast member.\n\nWhenever ", "beside the prop.\n\nWhenever "),
        ("for a cast member\n\n### ", "for a prop\n\n### "),
        // The cast became five men and five women: the kid became the boy, the person shown whole, the uncle the
        // grandpa and the neighbor the neighbor man, and the girl, the gal, the gent, the grandma and the neighbor
        // woman joined, then the five drawn as neither a man nor a woman: a kid, an adult, a relative, an elder and a
        // neighbor.
        ("a person, `boy`; and an animal", "a person, `kid`; and an animal"),
        ("\n\n## `boy`\n\n", "\n\n## `kid`\n\n"),
        ("The rest are drawn the same way: `adult`, `app-tile`, `archive`, `arrow`, `bar-chart`, `battery`, `bed`, `bell`, `bolt`, `book`, `braces`, `brain`, `branch`, `browser`, `bug`, `building`, `bulb`, `bush`, `bust`, `butterfly`, `button`, `cactus`, `calendar`, `camera`, `card`, `cart`, `chat`, `check`, `chip`, `clapperboard`, `clipboard`, `clock`, `cloud`, `clownfish`, `code`, `coffee`, `coin`, `controller`, `crate`, `cross`, `crow`, `crowd`, `cursor`, `database`, `desk-worker`, `desktop`, `display`, `document`, `dog`, `duck`, `dude`, `earbuds`, `elder`, `envelope`, `eye`, `face`, `fern`, `file-stack`, `fireplace`, `flag`, `flame`, `flamingo`, `flower`, `frog`, `gal`, `gear`, `gent`, `girl`, `globe`, `goggles`, `grandma`, `grandpa`, `grass`, `hammer`, `handset`, `headphones`, `heart`, `horse`, `hourglass`, `house`, `hummingbird`, `key`, `keyboard`, `kid`, `lady`, `lamp`, `laptop`, `leaf`, `line-chart`, `link`, `lock`, `magnifier`, `megaphone`, `memory-stick`, `menu`, `microphone`, `moon`, `mouse`, `mushroom`, `music-note`, `neighbor`, `neighbor-man`, `neighbor-woman`, `notebook`, `notification`, `owl`, `palm`, `paper-plane`, `phone`, `photo`, `pin`, `pine`, `play`, `plug`, `plus`, `pointing-hand`, `potted-plant`, `printer`, `progress`, `puzzle`, `question`, `rabbit`, `relative`, `robot`, `rocket`, `rooster`, `rose`, `router`, `seaweed`, `server`, `shield`, `snake`, `sofa`, `sparkle`, `speaker`, `sprout`, `star`, `stopwatch`, `sun`, `sunflower`, `switch`, `table`, `tablet`, `target`, `terminal`, `text-field`, `thought`, `thread`, `thumbs-up`, `trash`, `tree`, `tulip`, `turtle`, `wallaby`, `wand`, `warning`, `watch`, `waving-hand`, `webcam`, `window`, `wrench`.",
         "The rest are drawn the same way: `arrow`, `check`, `chip`, `clock`, `code`, `cross`, `document`, `dog`, `dude`, `face`, `flamingo`, `heart`, `lady`, `laptop`, `lock`, `neighbor`, `robot`, `rooster`, `uncle`."),
        ("Draw in the scene's manner, the look its style gives everything on screen. This scene is in Tooled, whose rules are given after the reference: follow them, ",
         "Draw in the scene's manner, the look its style gives everything on screen. A scene in `tooled` or `tooled-night` is in Tooled, Liven's drawing manner, whose rules are given after the reference: follow them, "),
        ("each style sets its type in the face its `[type]` names, which `liven style <name>` prints",
         "the `liven` look sets its type in `IBMPlexSans-Bold` and the `tooled` and `tooled-night` looks in `IBMPlexSerif-Bold`"),
        ("Tooled, the drawing manner of the scene's style:", "Tooled, Liven's drawing manner, which the `tooled` and `tooled-night` styles draw in:"),
        ("Tooled, the drawing manner this member is drawn in:", "Tooled, Liven's drawing manner, which every member of the cast is drawn in:"),
        ("prints a style by name, such as `default`.", "prints a style by name, such as `liven`."),
        ("Tooled is in the product as the style folder `tooled/` the engine carries (`docs/liven.md`, \"Style folders\"): its looks `tooled` and `tooled-night`, each the other's `twin`, this text as its `manner.md`, and in its `props/` the manner's first cast, the built-in props (`docs/liven.md`, \"Props\"):",
         "Tooled is in the product. The styles `tooled` and `tooled-night` are built into the engine (`docs/liven.md`, \"A style\"), each the other's `twin`, and the manner's first cast ships as the built-in props (`docs/liven.md`, \"Props\"):"),
        ("A new drawing is written as they are, and the assistant is sent this text for a scene in Tooled and for any scene whose style has no manner of its own.",
         "A new drawing is written as they are, and the product carries this text beside the reference for the assistant."),
        // Tooled has one look, so a member is drawn alone on its one ground; the goldens hold the two it had.
        ("/fixed/pictures/<name>.png`, on its manner's one ground, `--size` the prop's own `height`, and read the PNG.",
         "/fixed/pictures/<name>-day.png` for the day ground and the same with `--style tooled-night` and `<name>-night.png` for the night, `--size` the prop's own `height`, and read both PNGs."),
        ("then draw it standing alone on its manner's ground, look at it, and fix what fails until it passes.",
         "then draw it standing alone on the day and the night ground, look at both, and fix what fails until both pass."),
        ("After every change, draw the prop standing alone on its ground, call draw_prop with `ground` `day`, and look at it before you report; fix what fails, and draw it again.",
         "After every change, draw the prop standing alone on the day ground, call draw_prop with `ground` `day`, and on the night ground, call it again with `ground` `night`, and look at both before you report; fix what fails, and draw both again."),
        ("After every change, draw the prop standing alone on its ground, `/fixed/liven still /fixed/project/props/lamp.toml --style tooled --size <px> --out /fixed/pictures/<name>.png`, and look at it before you report; fix what fails, and draw it again.",
         "After every change, draw the prop standing alone on the day ground, `/fixed/liven still /fixed/project/props/lamp.toml --style tooled --size <px> --out /fixed/pictures/<name>-day.png`, and on the night ground, `/fixed/liven still /fixed/project/props/lamp.toml --style tooled-night --size <px> --out /fixed/pictures/<name>-night.png`, and look at both before you report; fix what fails, and draw both again."),
        ("`/fixed/liven style tooled` prints Tooled's look, its palette's colors among them.",
         "`/fixed/liven style tooled` prints Tooled's day look, its palette's colors among them, and `/fixed/liven style tooled-night` its night look."),
        ("to draw it standing alone, call draw_prop with its name, which draws it on its manner's one ground, and look at it.",
         "to draw it standing alone, call draw_prop with its name and `ground` `day`, then `night`, and look at both."),
        // The baker was renamed the lady, so the members named after the three shown whole name her in her place.
        ("The rest are drawn the same way: `arrow`, `check`, `chip`, `clock`, `code`, `cross`, `document`, `dog`, `dude`, `face`, `flamingo`, `heart`, `lady`, `laptop`,",
         "The rest are drawn the same way: `arrow`, `baker`, `check`, `chip`, `clock`, `code`, `cross`, `document`, `dog`, `dude`, `face`, `flamingo`, `heart`, `laptop`,"),
        // The cast gained the `dude`, so the members named after the three shown whole name it too.
        ("The rest are drawn the same way: `arrow`, `baker`, `check`, `chip`, `clock`, `code`, `cross`, `document`, `dog`, `dude`, `face`,",
         "The rest are drawn the same way: `arrow`, `baker`, `check`, `chip`, `clock`, `code`, `cross`, `document`, `dog`, `face`,"),
        // The assistant was given `liven sheet`, to see members of the cast together, beside `liven still`.
        ("\n\n" + ClaudeCode.sheeting(checker: URL(fileURLWithPath: "/fixed/liven"), pictures: URL(fileURLWithPath: "/fixed/pictures"), styles: ""), ""),
        // Both connections were told what a treatment is, read from a reference, and how each writes its two files.
        ("\n\n" + ClaudeCode.treating(treatment: "write that file and nothing else", script: "write the scene's script"), ""),
        ("\n\n" + ClaudeCode.treating(treatment: "call write_treatment with the whole treatment", script: "call write_script with the scene's script"), ""),
    ]

    /// Today's instructions as the goldens hold them: Tooled's manner text as it was, each member the instructions
    /// carry whole as it was before the cast was rigged (`tooled-<name>.toml` beside the goldens, where the member
    /// has been rigged since), then each rewritten sentence.
    func asBefore(_ text: String) throws -> String {
        let manner = try XCTUnwrap(Manner.of(style: "tooled", styles: nil)).text
        let was = Reference.manner(try golden("tooled-manner.md"))
        var then = text.replacingOccurrences(of: Reference.manner(manner), with: was)
        let tooled = try XCTUnwrap(StyleFolder.carried.first { $0.name == "tooled" })
        for name in ClaudeCode.examples where FileManager.default.fileExists(atPath: fixtures.appendingPathComponent("tooled-\(name).toml").path) {
            let now = try String(contentsOf: try XCTUnwrap(tooled.member(name)), encoding: .utf8)
            let before = try golden("tooled-\(name).toml")
            then = then.replacingOccurrences(of: now.trimmingCharacters(in: .whitespacesAndNewlines), with: before.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        return rewritten.reduce(then) { $0.replacingOccurrences(of: $1.0, with: $1.1) }
    }

    func golden(_ name: String) throws -> String { try String(contentsOf: fixtures.appendingPathComponent(name), encoding: .utf8) }

    func blocks(_ b: [[String: Any]]) -> String { b.compactMap { $0["text"] as? String }.joined(separator: "\n\n<<<block>>>\n\n") }

    func testATooledScenesInstructionsAreTodays() throws {
        let tooled = try XCTUnwrap(Manner.of(style: "tooled", styles: nil))
        XCTAssertEqual(tooled.name, "Tooled")
        let now = [
            "system-prompt.txt": ClaudeCode.systemPrompt(scene: scene, reference: ref, checker: checker, pictures: pictures, text: reference, manner: tooled, own: true),
            "prop-prompt.txt": ClaudeCode.propPrompt(prop: prop, reference: ref, checker: checker, pictures: pictures, text: reference, manner: tooled),
            "api-system.txt": blocks(AnthropicAPI.system(reference: reference, manner: tooled, own: true)),
            "api-prop-system.txt": blocks(AnthropicAPI.propSystem(reference: reference, manner: tooled)),
        ]
        for (name, text) in now {
            XCTAssertNotEqual(text, try golden(name), "\(name): a rewritten sentence is in it")
            XCTAssertEqual(try asBefore(text), try golden(name), name)
        }
        for name in ["system-prompt.txt", "prop-prompt.txt"] {
            XCTAssertTrue(now[name]!.contains(ClaudeCode.sheeting(checker: checker, pictures: pictures, styles: "")), "\(name) tells of `liven sheet`")
        }
    }

    func testNoMannerNamesNoTooled() throws {
        let scene = ClaudeCode.systemPrompt(scene: self.scene, reference: ref, checker: checker, pictures: pictures)
        let prop = ClaudeCode.propPrompt(prop: self.prop, reference: ref, checker: checker, pictures: pictures)
        for (name, text) in [("scene", scene), ("prop", prop)] {
            XCTAssertFalse(text.contains("Tooled"), name)
            XCTAssertFalse(text.contains("--style tooled"), name)
            XCTAssertFalse(text.contains("the drawing manner\n"), name)
        }
        XCTAssertTrue(scene.contains(ClaudeCode.drawing(nil, own: true)))
        XCTAssertTrue(prop.contains(ClaudeCode.propDrawing(nil)))
        XCTAssertTrue(scene.contains("--style tug --size <px>"))
    }

    func testAStyleWithItsOwnMannerSpeaksForItself() throws {
        let styles = scratch.appendingPathComponent("styles", isDirectory: true)
        try write("[ground]\ncolor = \"#f4f1ea\"\n", to: styles.appendingPathComponent("ink/style.toml"))
        try write("name = \"Ink\"\nrules = \"with every line one stroke of the brush\"\nshape = \"a prop of `path` shapes alone\"\n", to: styles.appendingPathComponent("ink/manner.toml"))
        try write("# Ink\n\n## The rules\n\nOne stroke of the brush.\n", to: styles.appendingPathComponent("ink/manner.md"))
        let card = scratch.appendingPathComponent("card.liven")
        try write("size = [960, 540]\n[style]\nname = \"ink\"\n", to: card)
        let resolved = try XCTUnwrap(Manner.resolve(scene: card, styles: styles))
        XCTAssertEqual(resolved.manner.name, "Ink")
        XCTAssertTrue(resolved.own)
        XCTAssertEqual(resolved.manner.day, "ink")
        XCTAssertEqual(resolved.manner.night, "ink", "one look is both grounds")
        XCTAssertFalse(resolved.manner.twoGrounds)
        let told = ClaudeCode.systemPrompt(scene: card, reference: ref, checker: checker, pictures: pictures, text: reference, manner: resolved.manner, own: resolved.own)
        XCTAssertTrue(told.contains("This scene is in Ink, whose rules are given after the reference: follow them, with every line one stroke of the brush."))
        XCTAssertTrue(told.contains("# Ink, the drawing manner\n\n# Ink\n\n## The rules\n\nOne stroke of the brush."))
        XCTAssertTrue(told.contains("write it in the Ink manner"))
        XCTAssertTrue(told.contains("--style ink --size <px> --out /fixed/pictures/<name>.png`, on its manner's one ground"))
        XCTAssertFalse(told.contains("<name>-night.png"))
        XCTAssertFalse(told.contains("tooled"))
        XCTAssertFalse(told.contains("Tooled"))
        let api = blocks(AnthropicAPI.system(reference: reference, manner: resolved.manner, own: resolved.own))
        XCTAssertTrue(api.contains("Ink, the drawing manner of the scene's style:"))
        XCTAssertFalse(api.contains("Tooled"))
        // Ink carries no cast, so a prop drawn in it is told there are no members to write from, not an empty list.
        XCTAssertEqual(ClaudeCode.members(resolved.manner), "# The built-in members\n\nThe Ink style carries no members yet: write a cast member from the reference and Ink's rules alone.")
        let api2 = blocks(AnthropicAPI.propSystem(reference: reference, manner: resolved.manner))
        XCTAssertFalse(api2.contains("whole: ."))
        XCTAssertFalse(api2.contains("the same way: ."))
    }

    /// A manner whose style folder has a day and a night look draws a member alone on both, through both connections.
    func testAMannerWithTwoLooksDrawsAMemberOnBothGrounds() throws {
        let styles = scratch.appendingPathComponent("styles", isDirectory: true)
        try write("twin = \"ink-night\"\n[ground]\ncolor = \"#f4f1ea\"\n", to: styles.appendingPathComponent("ink/style.toml"))
        try write("twin = \"ink\"\n[ground]\ncolor = \"#101010\"\n", to: styles.appendingPathComponent("ink/style-night.toml"))
        try write("name = \"Ink\"\nrules = \"with every line one stroke of the brush\"\nshape = \"a prop of `path` shapes alone\"\n", to: styles.appendingPathComponent("ink/manner.toml"))
        try write("# Ink\n\n## The rules\n\nOne stroke of the brush.\n", to: styles.appendingPathComponent("ink/manner.md"))
        let card = scratch.appendingPathComponent("card.liven")
        try write("size = [960, 540]\n[style]\nname = \"ink\"\n", to: card)
        let manner = try XCTUnwrap(Manner.resolve(scene: card, styles: styles)).manner
        XCTAssertTrue(manner.twoGrounds)
        XCTAssertEqual(manner.day, "ink")
        XCTAssertEqual(manner.night, "ink-night")
        let told = ClaudeCode.systemPrompt(scene: card, reference: ref, checker: checker, pictures: pictures, text: reference, manner: manner, own: true)
        XCTAssertTrue(told.contains("--style ink --size <px> --out /fixed/pictures/<name>-day.png` for the day ground and the same with `--style ink-night` and `<name>-night.png` for the night"))
        XCTAssertTrue(told.contains("draw it standing alone on the day and the night ground, look at both"))
        let prop = ClaudeCode.propPrompt(prop: self.prop, reference: ref, checker: checker, pictures: pictures, text: reference, manner: manner)
        XCTAssertTrue(prop.contains("and on the night ground, `/fixed/liven still /fixed/project/props/lamp.toml --style ink-night --size <px> --out /fixed/pictures/<name>-night.png`"))
        XCTAssertTrue(prop.contains("prints Ink's day look, its palette's colors among them, and `/fixed/liven style ink-night` its night look."))
        XCTAssertTrue(blocks(AnthropicAPI.system(reference: reference, manner: manner, own: true)).contains("call draw_prop with its name and `ground` `day`, then `night`, and look at both."))
        XCTAssertTrue(blocks(AnthropicAPI.propSystem(reference: reference, manner: manner)).contains("call it again with `ground` `night`"))
    }

    /// A scene in `default` is told Default, its own manner (the brief's B05 gives `default` one); the guarantee the
    /// test before this one held, that a style with no manner falls back to the fallback's manner, is held by a
    /// `liven` scene below. Its prop is written from Default's own members.
    func testADefaultSceneIsToldItsOwnManner() throws {
        let card = scratch.appendingPathComponent("card.liven")
        try write("size = [960, 540]\n[style]\nname = \"default\"\n", to: card)
        let resolved = try XCTUnwrap(Manner.resolve(scene: card, styles: nil))
        XCTAssertEqual(resolved.manner.name, "Default")
        XCTAssertTrue(resolved.own)
        let told = ClaudeCode.systemPrompt(scene: card, reference: ref, checker: checker, pictures: pictures, text: reference, manner: resolved.manner, own: resolved.own)
        XCTAssertTrue(told.contains("This scene is in Default, whose rules are given after the reference: follow them, "))
        XCTAssertTrue(told.contains("# Default, the drawing manner\n\n" + Reference.manner(resolved.manner.text)))
        XCTAssertTrue(told.contains("--style default --size <px>"))
        let members = ClaudeCode.members(resolved.manner)
        XCTAssertTrue(members.contains("Three of the built-in members, whole: an object, `folder`; a person, `boy`; and an animal, `cat`."))
        XCTAssertTrue(members.contains("## `folder`\n\n```toml\nabout = \"a folder in the Default manner: "))
        XCTAssertTrue(members.contains("## `boy`\n\n```toml\nabout = \"a standing boy in the Default manner: "))
        XCTAssertTrue(members.contains("## `cat`\n\n```toml\nabout = \"a cat in the Default manner: "))
    }

    /// A scene in `neomod` is told Neomod, its own manner, cut before its known gaps, and checks on its own look.
    func testANeomodSceneIsToldItsOwnManner() throws {
        let card = scratch.appendingPathComponent("card.liven")
        try write("size = [960, 540]\n[style]\nname = \"neomod\"\n", to: card)
        let resolved = try XCTUnwrap(Manner.resolve(scene: card, styles: nil))
        XCTAssertEqual(resolved.manner.name, "Neomod")
        XCTAssertTrue(resolved.own)
        let told = ClaudeCode.systemPrompt(scene: card, reference: ref, checker: checker, pictures: pictures, text: reference, manner: resolved.manner, own: resolved.own)
        XCTAssertTrue(told.contains("This scene is in Neomod, whose rules are given after the reference: follow them, "))
        XCTAssertTrue(told.contains("# Neomod, the drawing manner\n\n" + Reference.manner(resolved.manner.text)))
        XCTAssertTrue(told.contains("--style neomod --size <px>"))
        XCTAssertFalse(Reference.manner(resolved.manner.text).contains("## Known gaps in the engine"))
        // Its prop is written from its own members: the folder, the boy and the cat whole, as Neomod draws them, the rest by name.
        let members = ClaudeCode.members(resolved.manner)
        XCTAssertTrue(members.contains("Three of the built-in members, whole: an object, `folder`; a person, `boy`; and an animal, `cat`."))
        XCTAssertTrue(members.contains("## `folder`\n\n```toml\n# A folder in the neomod manner"))
        XCTAssertTrue(members.contains("## `boy`\n\n```toml\n# The boy in Neomod"))
        XCTAssertTrue(members.contains("## `cat`\n\n```toml\n# The cat in Neomod"))
        XCTAssertTrue(members.contains("`robot`"))
        XCTAssertTrue(members.contains("`dude`"))
    }

    /// A style with no manner of its own is told the fallback's, Default's, whose folder holds the fallback cast.
    func testALivenSceneFallsBackToDefault() throws {
        let card = scratch.appendingPathComponent("card.liven")
        try write("size = [960, 540]\n[style]\nname = \"liven\"\n", to: card)
        let resolved = try XCTUnwrap(Manner.resolve(scene: card, styles: nil))
        XCTAssertEqual(resolved.manner, Manner.fallback)
        XCTAssertEqual(resolved.manner.name, "Default")
        XCTAssertFalse(resolved.own)
        let told = ClaudeCode.systemPrompt(scene: card, reference: ref, checker: checker, pictures: pictures, text: reference, manner: resolved.manner, own: resolved.own)
        XCTAssertTrue(told.contains("The cast falls back to Default, whose rules are given after the reference: a thing drawn in Default follows them, "))
        XCTAssertTrue(told.contains("# Default, the drawing manner\n\n" + Reference.manner(resolved.manner.text)))
        XCTAssertTrue(told.contains("--style default --size <px>"))
        XCTAssertTrue(blocks(AnthropicAPI.system(reference: reference, manner: resolved.manner, own: resolved.own)).contains("Default, the drawing manner the cast falls back to:"))
    }
}
