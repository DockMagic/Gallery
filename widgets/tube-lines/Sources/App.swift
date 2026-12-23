import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [TubeLines()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["network:api.tfl.gov.uk"] }
}
