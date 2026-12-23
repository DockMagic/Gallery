import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [PorchChime()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { [] }
}
