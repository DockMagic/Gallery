import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [DeskPinwheel()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { [] }
}
