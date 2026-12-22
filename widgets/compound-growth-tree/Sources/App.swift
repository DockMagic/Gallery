import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [CompoundTree()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { [] }
}
