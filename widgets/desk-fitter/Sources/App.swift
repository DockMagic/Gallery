import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [DeskFitter()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { [] }
}
