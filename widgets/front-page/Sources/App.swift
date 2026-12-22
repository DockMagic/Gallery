import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [FrontPage()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["network:hacker-news.firebaseio.com", "links:news.ycombinator.com"] }
}
