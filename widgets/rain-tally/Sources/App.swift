import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [RainTally()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { [] }
}
