import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [FeeMagnifier()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["network:api.frankfurter.dev"] }
}
