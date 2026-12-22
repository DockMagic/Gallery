import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [LiftoffBoard()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["network:ll.thespacedevs.com", "notifications"] }
}
