import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [CandleFocus()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { [] }
}
