import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [RateScales()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["network:api.frankfurter.dev"] }
}
