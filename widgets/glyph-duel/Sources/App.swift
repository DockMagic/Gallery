import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [SigilDuel()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { [] }
}
