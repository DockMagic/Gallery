import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [SwitchboardRush()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { [] }
}
