import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [PackList()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["notifications"] }
}
