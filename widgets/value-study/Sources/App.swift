import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [ValueSquint()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["files.read", "files.save"] }
}
