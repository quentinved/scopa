import Foundation

// Usage: swift run -c release -Xswiftc -enable-testing golden-gen [output directory]
// The default output is ../scopa-rules/tests/golden, run from Rust/golden-gen; `messages` always
// goes to ../scopa-wire/tests/golden.

if CommandLine.arguments.count > 1 { outDir = URL(fileURLWithPath: CommandLine.arguments[1]) }
try! FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

let only = Set(CommandLine.arguments.dropFirst(2))
func wanted(_ name: String) -> Bool { only.isEmpty || only.contains(name) }

if wanted("random") { write("random", randomFixture()) }
if wanted("decks") { write("decks", deckFixture()) }
if wanted("ranking") { write("ranking", rankingFixture()) }
if wanted("wire") { write("wire", await wireFixture()) }
if wanted("practice") { write("practice", await practiceFixture()) }
if wanted("scatouch") { write("scatouch", await scatouchFixture()) }
if wanted("daily") { write("daily", await dailyFixture()) }
if wanted("positions") { write("positions", positionsFixture()) }
if wanted("games") { write("games", await gamesFixture()) }
if wanted("reviews") { write("reviews", await reviewsFixture()) }
// The socket's messages belong to scopa-wire, whatever directory the rest went to.
if wanted("messages") {
    outDir = URL(fileURLWithPath: "../scopa-wire/tests/golden")
    try! FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
    write("messages", await messagesFixture())
}
