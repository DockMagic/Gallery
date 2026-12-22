import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [SnippetDrawers()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { [] }
}
