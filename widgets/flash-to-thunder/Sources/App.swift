import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [FlashCount()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { [] }
}
