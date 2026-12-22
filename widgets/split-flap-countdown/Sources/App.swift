import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [FlapCountdown()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { [] }
}
