import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [BlazonBench()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["files.save"] }
}
