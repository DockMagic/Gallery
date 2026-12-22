import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [DownloadOdometer()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["network:api.npmjs.org","network:pypistats.org"] }
}
