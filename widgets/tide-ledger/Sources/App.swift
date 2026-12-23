import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [TideLedger()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["network:api.tidesandcurrents.noaa.gov"] }
}
