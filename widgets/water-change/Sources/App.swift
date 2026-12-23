import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [WaterChange()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["notifications"] }
}
