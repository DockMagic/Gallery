import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [AnswerQueue()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["network:api.stackexchange.com", "links:stackoverflow.com"] }
}
