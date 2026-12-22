import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [SitTall()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["notifications"] }
}
