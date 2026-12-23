import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [ToneMarker()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { [] }
}
