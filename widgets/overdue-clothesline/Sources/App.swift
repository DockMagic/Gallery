import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [OverdueClothesline()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["notifications"] }
}
