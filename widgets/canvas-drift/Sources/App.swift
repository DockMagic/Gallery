import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [CanvasDrift()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["network:upload.wikimedia.org","network:api.artic.edu","network:www.artic.edu"] }
}
