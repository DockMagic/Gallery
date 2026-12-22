import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [GridLeaf()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["network:api.carbonintensity.org.uk", "notifications"] }
}
