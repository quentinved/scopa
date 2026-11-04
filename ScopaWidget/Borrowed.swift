import SwiftUI

// What the files borrowed from the app expect to find beside them. The app has its own of
// each, too big to bring across: these are only what the medal and its previews need.

/// The app's table ground, standing in for the medal's previews. Here it is the widget's cloth.
struct TableGround: View {
    var body: some View { WidgetCloth() }
}

extension Collection {
    subscript(safe index: Index) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
