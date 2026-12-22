import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [OnThisDate()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["network:en.wikipedia.org", "network:upload.wikimedia.org", "links:en.wikipedia.org"] }
}
