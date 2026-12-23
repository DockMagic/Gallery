import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [StampAlbum()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["files.save"] }
}
