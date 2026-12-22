import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [IslandForecast()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["network:api.open-meteo.com", "network:geocoding-api.open-meteo.com"] }
}
