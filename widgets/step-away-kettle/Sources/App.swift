import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [TeaSteeper()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["notifications"] }
}
