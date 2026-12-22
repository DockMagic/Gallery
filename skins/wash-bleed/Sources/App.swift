import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [] }
    var skins: [any DockSkin] { [WetWashSkin()] }
    var permissions: [String] { [] }
}
