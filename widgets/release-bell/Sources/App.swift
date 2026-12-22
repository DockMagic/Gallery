import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [ReleaseBell()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["network:api.github.com", "links:github.com", "notifications"] }
}
