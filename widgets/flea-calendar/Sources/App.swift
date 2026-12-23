import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [FleaCalendar()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["notifications"] }
}
