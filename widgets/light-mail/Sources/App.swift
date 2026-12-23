import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [LightMail()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { [] }
}
