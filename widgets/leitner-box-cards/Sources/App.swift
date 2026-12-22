import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [RecallBoxes()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["files.save"] }
}
