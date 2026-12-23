import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [WantFreezer()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["notifications"] }
}
