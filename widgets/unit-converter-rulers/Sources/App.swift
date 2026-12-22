import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [RulerConvert()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { [] }
}
