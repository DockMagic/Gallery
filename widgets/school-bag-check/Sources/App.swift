import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [BagCheck()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["notifications"] }
}
