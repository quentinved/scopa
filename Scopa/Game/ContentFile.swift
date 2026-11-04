import Foundation

/// The JSON files in `Content/`: the game's content written once, read by the iPhone, Android
/// and the server alike. See `Content/README.md`.
enum ContentFile {
    /// One file, decoded once. A file missing or broken is a bug to fix before it ships, so
    /// it stops here, on the first launch that reads it.
    static func load<T>(_ name: String, _ decode: (Data) throws -> T) -> T {
        let url = Bundle.main.url(forResource: name, withExtension: "json")
            ?? Bundle.main.url(forResource: name, withExtension: "json", subdirectory: "Content")
        do {
            guard let url else { throw CocoaError(.fileNoSuchFile) }
            return try decode(Data(contentsOf: url))
        } catch {
            fatalError("Content/\(name).json: \(error)")
        }
    }
}
