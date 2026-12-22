import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [TonightOnAir()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["network:api.tvmaze.com", "notifications"] }
}
