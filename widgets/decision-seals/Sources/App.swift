import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [DecisionRegister()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["notifications", "files.save"] }
}
