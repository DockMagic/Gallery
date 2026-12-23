import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [FinishLine()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { [] }
}
