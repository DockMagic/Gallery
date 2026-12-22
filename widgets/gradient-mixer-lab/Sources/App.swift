import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [GradientPour()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["files.save"] }
}
