import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [SkyTraffic()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["network:opensky-network.org", "network:geocoding-api.open-meteo.com"] }
}
