import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [GridTransfer()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["files.read"] }
}
