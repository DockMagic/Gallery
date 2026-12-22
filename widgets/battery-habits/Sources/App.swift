import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [ChargeDiary()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["system.metrics"] }
}
