import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [RateLock()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["network:api.frankfurter.dev"] }
}
