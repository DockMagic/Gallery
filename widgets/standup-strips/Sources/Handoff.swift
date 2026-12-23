import SwiftUI

// A single translation keeps the outgoing and incoming panels one slot apart.
struct Handoff<Live: View, Cell: View>: View {
    @ObservedObject var store: Store
    let tile: Bool
    let visible: Bool
    let slots: Int
    let gap: CGFloat
    @ViewBuilder let live: () -> Live
    @ViewBuilder let cell: (Page, Int) -> Cell
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var moving = false

    var body: some View {
        let book = store.book
        let ready = visible && (store.status.isEmpty || store.status == "Unsaved")
        let old = ready ? book.previous(forTile: tile) : nil
        let day = ready ? book.page.day : nil
        Group {
            if let old, !reduce {
                GeometryReader { geo in
                    let step = (geo.size.width + gap) / CGFloat(slots)
                    let width = max(0, step - gap)
                    HStack(spacing: gap) {
                        if slots == 2 { cell(old,0).frame(width:width) }
                        cell(old,1).frame(width:width)
                        cell(book.page,1).frame(width:width)
                    }
                    .frame(height:geo.size.height)
                    .offset(x:moving ? -step : 0)
                }
                .clipped()
                .allowsHitTesting(false)
            } else { live() }
        }
        .task(id: day) {
            guard let day, (tile ? book.tileShown : book.popupShown) != day else { return }
            moving = false
            if old != nil && !reduce {
                do {
                    try await Task.sleep(for:.milliseconds(80))
                    withAnimation(.easeInOut(duration:0.7)) { moving = true }
                    try await Task.sleep(for:.milliseconds(710))
                } catch { return }
            }
            guard !Task.isCancelled, store.book.page.day == day else { return }
            store.change { $0.markShown(tile:tile) }
            moving = false
        }
    }
}
