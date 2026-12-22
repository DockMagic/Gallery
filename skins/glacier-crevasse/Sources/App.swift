import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [] }
    var skins: [any DockSkin] { [GlacierCrevasseSkin()] }
    var permissions: [String] { [] }
}
