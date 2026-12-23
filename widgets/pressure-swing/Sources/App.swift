import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [PressureSwing()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["network:geocoding-api.open-meteo.com","network:api.open-meteo.com"] }
}
