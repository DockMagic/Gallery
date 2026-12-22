import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [VerseWindow()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["network:poetrydb.org"] }
}
