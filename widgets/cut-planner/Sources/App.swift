import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [CutPlanner()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["files.save"] }
}
