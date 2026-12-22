import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [HashPrints()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["files.read"] }
}
