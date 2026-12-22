import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [OrbitSling()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { [] }
}
