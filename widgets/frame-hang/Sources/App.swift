import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [FrameHang()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { [] }
}
