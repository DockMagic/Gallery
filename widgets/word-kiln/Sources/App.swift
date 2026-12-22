import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [LetterKiln()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { [] }
}
