import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [CuriositySpike()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["network:wikimedia.org","links:en.wikipedia.org","links:es.wikipedia.org","links:fr.wikipedia.org","links:de.wikipedia.org"] }
}
