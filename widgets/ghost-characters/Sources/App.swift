import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [GhostCharacters()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { [] }
}
