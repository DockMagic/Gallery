import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [AntGallery()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { [] }
}
