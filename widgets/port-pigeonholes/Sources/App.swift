import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [PortPigeonholes()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { [] }
}
