import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [PopSheet()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { [] }
}
