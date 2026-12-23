import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [TravelPapers()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["notifications"] }
}
