import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [RingCounter()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { [] }
}
