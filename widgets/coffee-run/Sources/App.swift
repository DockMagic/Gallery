import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [CoffeeRun()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { [] }
}
