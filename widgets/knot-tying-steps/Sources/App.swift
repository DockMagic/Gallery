import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [KnotBench()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { [] }
}
