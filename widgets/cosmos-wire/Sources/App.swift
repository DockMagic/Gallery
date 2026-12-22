import DockMagicKit
import SwiftUI

@main
struct WidgetsApp: DockMagicApp {
    var widgets: [any DockWidget] { [CosmosWire()] }
    var skins: [any DockSkin] { [] }
    var permissions: [String] { ["network:api.spaceflightnewsapi.net"] + ["arstechnica.com", "europeanspaceflight.com", "science.nasa.gov", "spaceflightnow.com", "spacenews.com", "spacepolicyonline.com", "www.esa.int", "www.nasa.gov", "www.nasaspaceflight.com", "www.spacescout.info"].map { "links:" + $0 } }
}
