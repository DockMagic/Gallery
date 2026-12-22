import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [ShelfPeek()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["network:openlibrary.org","network:covers.openlibrary.org","links:openlibrary.org"] }
}
