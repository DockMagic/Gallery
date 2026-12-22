import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [AuroraOdds()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["network:services.swpc.noaa.gov", "notifications"] }
}
