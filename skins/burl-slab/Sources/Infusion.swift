import SwiftUI
import DockMagicKit

struct Infusion: View {
    let c: SkinContext
    let pool: Pool
    let pressed: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()
    @State private var touch: Date?
    @State private var fast = true

    var body: some View {
        let ink = Ink(pool:pool)
        if reduceMotion || c.isPreview || !c.dockVisible {
            Canvas { g,_ in
                ink.paint(&g,time: c.isPreview ? 1.21 : 2.4,pulse:nil,held:pressed)
            }
        } else {
            DMAnimation(c,fps:fast ? 30 : 10) { _ in
                let now = Date()
                let time = now.timeIntervalSince(start)
                let pulse = touch.map { now.timeIntervalSince($0) }
                Canvas { g,_ in
                    ink.paint(&g,time:time,pulse:pulse,held:pressed)
                }
            }
            .onChange(of:pressed,initial:true) { _, down in
                if down { touch = Date() }
            }
            .task(id:touch) {
                fast=true
                let delay = max(1.6+start.timeIntervalSinceNow, touch.map { 0.4+$0.timeIntervalSinceNow } ?? 0)
                if delay>0 {
                    do { try await Task.sleep(for:.seconds(delay)) } catch { return }
                }
                fast=false
            }
        }
    }
}
