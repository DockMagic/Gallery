import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [ParcelWeight()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["network:registry.npmjs.org"] }
}
