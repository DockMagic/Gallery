import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [TaproomCharts()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["network:formulae.brew.sh"] }
}
