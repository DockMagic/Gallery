import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [SwellWindow()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["network:geocoding-api.open-meteo.com", "network:marine-api.open-meteo.com", "network:api.open-meteo.com"] }
}
