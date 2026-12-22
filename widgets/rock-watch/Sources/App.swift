import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [RockWatch()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["network:ssd-api.jpl.nasa.gov"] }
}
