import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [MeetingMeter()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { [] }
}
