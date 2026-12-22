import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [MoodBarometer()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["network:api.alternative.me"] }
}
