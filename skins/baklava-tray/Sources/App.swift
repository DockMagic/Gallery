import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [] }
    var skins: [any DockSkin] { [SyrupDiamondsSkin()] }
    var permissions: [String] { [] }
}
