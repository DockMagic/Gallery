import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [] }
    var skins: [any DockSkin] { [FishscaleGlazeSkin()] }
    var permissions: [String] { [] }
}
