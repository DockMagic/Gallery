import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [ChoreRota()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { [] }
}
