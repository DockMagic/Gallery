import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [QuakeDrum()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["network:earthquake.usgs.gov","links:earthquake.usgs.gov"] }
}
