import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [Transposer()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { [] }
}
