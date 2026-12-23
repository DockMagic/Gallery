import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [BreathGauge()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { [] }
}
