import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [BlockConveyor()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["network:mempool.space"] }
}
