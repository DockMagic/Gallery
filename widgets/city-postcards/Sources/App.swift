import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [CityPostcards()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["network:geocoding-api.open-meteo.com", "network:api.open-meteo.com", "links:open-meteo.com"] }
}
