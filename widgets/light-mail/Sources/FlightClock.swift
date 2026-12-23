import SwiftUI
import DockMagicKit

extension Letter {
    var arrival: Date { sent.addingTimeInterval(delay) }
    var answer: Date { sent.addingTimeInterval(delay * 2) }

    func returning(_ now: Date) -> Bool { now >= arrival && now < answer }

    func legLeft(_ now: Date) -> Double {
        left(now, reply: returning(now))
    }

    // Earth stays at the left edge on both legs.
    func position(_ now: Date) -> Double {
        guard delay > 0 else { return 0 }
        return now < arrival ? 1 - left(now)/delay : min(1,left(now,reply:true)/delay)
    }

    func nextChange(after now: Date) -> Date? {
        if now < arrival { return arrival }
        if now < answer { return answer }
        return nil
    }
}

// A single cancellable wake-up changes the view at arrival or reply.
// Animation frames alone cannot remove their own parent when the flight ends.
struct AtDeadline<Content: View>: View {
    let next: (Date) -> Date?
    @ViewBuilder let content: (Date) -> Content
    @State private var revision = 0

    var body: some View {
        let _ = revision
        let now = Date()
        let deadline = next(now)
        content(now).task(id: deadline) {
            guard let deadline else { return }
            do {
                try await Task.sleep(for: .seconds(max(0, deadline.timeIntervalSinceNow)))
                try Task.checkCancellation()
                revision &+= 1
            } catch { return }
        }
    }
}

// Reduced motion pauses DMAnimation. Only wake for the displayed clock in that case.
func clockDeadline(_ end: Date?, now: Date, reduced: Bool) -> Date? {
    guard let end, end > now else { return nil }
    guard reduced else { return end }
    let remaining = end.timeIntervalSince(now)
    let step = remaining <= 3 ? 0.1 : 1.0
    return min(end, now.addingTimeInterval(step))
}
