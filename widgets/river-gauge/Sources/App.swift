import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [RiverGauge()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["network:geocoding-api.open-meteo.com","network:flood-api.open-meteo.com"] }
}
