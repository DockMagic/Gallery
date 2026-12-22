import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [FocusTerrarium()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["notifications"] }
}
