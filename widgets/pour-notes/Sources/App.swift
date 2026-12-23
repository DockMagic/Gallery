import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [PourNotes()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { [] }
}
