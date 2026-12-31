import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [DomainLeases()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["network:rdap.verisign.com", "notifications"] }
}
