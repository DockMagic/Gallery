import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [Kalends()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { [] }
}
