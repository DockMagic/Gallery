import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [WakingSun()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { [] }
}
