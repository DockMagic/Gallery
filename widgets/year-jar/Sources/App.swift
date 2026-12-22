import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [YearMarbles()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { [] }
}
