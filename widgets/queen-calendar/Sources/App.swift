import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [QueenCalendar()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { [] }
}
