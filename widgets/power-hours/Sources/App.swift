import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [PowerHours()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["network:api.awattar.de", "network:api.awattar.at", "notifications"] }
}
