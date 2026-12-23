import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [VatStamp()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["network:ec.europa.eu","files.save"] }
}
