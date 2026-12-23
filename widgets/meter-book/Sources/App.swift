import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [MeterBook()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["notifications"] }
}
