import Foundation
import SwiftUI
import ScopaRewards

/// What each version of the game brought, and what it hands over to say thank you.
///
/// Declared in `Content/releases.json`, which Android reads too. For the next one, add an
/// entry at the top of `releases` with its version as `MARKETING_VERSION` spells it, the pages
/// for "What's new" (String Catalog keys, added to the catalog by hand), and a gift if it has
/// one; the lobby does the rest, once per player.
enum Releases {
    static let all: [Release] = content.releases

    /// What every player is given once, new or old: two of the dearest card packs and two of
    /// the shop's. It stands in for 1.1's own gift, the release that brought it in.
    static let welcome = content.welcome

    private static let content = ContentFile.load("releases", ReleaseContent.decode)

    /// This build's version, as the App Store prints it.
    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
    }

    /// This build's entry, if it has one.
    static var current: Release? { all.first { $0.version == version } }

    /// What a phone writes down once this build's pages are read: the version, stamped with
    /// its pages' titles, so a later build of the same version whose pages were rewritten
    /// (one TestFlight build to the next) shows them again. A stable hash, never `hashValue`,
    /// which changes from one launch to the next.
    static var seenMark: String {
        let titles = current?.notes.map(\.stamp).joined(separator: "\n") ?? ""
        var hash: UInt32 = 2_166_136_261
        for byte in titles.utf8 { hash = (hash ^ UInt32(byte)) &* 16_777_619 }
        return "\(version)#\(String(hash, radix: 36))"
    }

    /// The newest pages there are, for Settings: this build's, or the last that had any.
    static var latestNotes: Release? {
        current.flatMap { $0.notes.isEmpty ? nil : $0 } ?? all.first { !$0.notes.isEmpty }
    }
}

/// One version: what it says about itself, and what it gives.
struct Release: Identifiable {
    let version: String
    /// Handed over on the first launch after updating to it. Nil for a release with nothing
    /// to give beyond the welcome.
    var gift: ReleaseGift?
    var notes: [ReleaseNote]

    var id: String { version }
}

/// A present from the house, paid once per player. Its key names it in the ledger, which
/// is what stops it paying twice, on this device or the player's other one.
struct ReleaseGift: Equatable {
    let key: String
    var denari: Denari = .zero
    /// Left waiting like a level's pack: card packs in the album, the shop's own in the shop.
    var packs: [PackTier] = []

    /// A version's own gift, keyed on the version.
    init(version: String, denari: Denari = .zero, packs: [PackTier] = []) {
        self.init(key: "gift/\(version)", denari: denari, packs: packs)
    }

    init(key: String, denari: Denari = .zero, packs: [PackTier] = []) {
        self.key = key
        self.denari = denari
        self.packs = packs
    }

    /// Several gifts owed at once, shown as one parcel.
    static func together(_ gifts: [ReleaseGift]) -> ReleaseGift {
        ReleaseGift(key: gifts.map(\.key).joined(separator: "+"),
                    denari: gifts.reduce(.zero) { $0 + $1.denari },
                    packs: gifts.flatMap(\.packs))
    }
}

/// One page of "What's new": a drawing, a title, and a sentence or two.
struct ReleaseNote {
    let art: ReleaseNoteArt.Kind
    let title: LocalizedStringKey
    let body: LocalizedStringKey
    /// The title as the file spells it, which `Releases.seenMark` is stamped from.
    var stamp = ""
}

// MARK: - Read from the file

/// `releases.json`, decoded. A release's gift is keyed on its version, so the file leaves
/// the key out; the welcome names its own.
struct ReleaseContent: Decodable {
    let welcome: ReleaseGift
    let releases: [Release]

    static func decode(_ data: Data) throws -> ReleaseContent { try JSONDecoder().decode(Self.self, from: data) }

    private enum Keys: String, CodingKey { case welcome, releases }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: Keys.self)
        let welcome = try values.decode(GiftEntry.self, forKey: .welcome)
        guard let key = welcome.key else { throw DecodingError.dataCorruptedError(forKey: .welcome, in: values,
                                                                                  debugDescription: "the welcome needs its key") }
        self.welcome = ReleaseGift(key: key, denari: Denari(welcome.denari ?? 0), packs: welcome.packs ?? [])
        releases = try values.decode([Release].self, forKey: .releases)
    }

    fileprivate struct GiftEntry: Decodable {
        let key: String?
        let denari: Int?
        let packs: [PackTier]?
    }
}

extension Release: Decodable {
    private enum Keys: String, CodingKey { case version, gift, notes }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: Keys.self)
        let version = try values.decode(String.self, forKey: .version)
        let gift = try values.decodeIfPresent(ReleaseContent.GiftEntry.self, forKey: .gift)
        self.init(version: version,
                  gift: gift.map { ReleaseGift(version: version, denari: Denari($0.denari ?? 0), packs: $0.packs ?? []) },
                  notes: try values.decode([ReleaseNote].self, forKey: .notes))
    }
}

extension ReleaseNote: Decodable {
    private enum Keys: String, CodingKey { case art, title, body }

    /// The words are String Catalog keys, looked up as literal ones are.
    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: Keys.self)
        let title = try values.decode(String.self, forKey: .title)
        self.init(art: try values.decode(ReleaseNoteArt.Kind.self, forKey: .art),
                  title: LocalizedStringKey(title),
                  body: LocalizedStringKey(try values.decode(String.self, forKey: .body)), stamp: title)
    }
}
