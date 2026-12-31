import AppKit
import SwiftUI

/// Works like SwiftUI's popover, which carries a macOS version check that DockMagic refuses in a shared file.
private struct Flyout<Content: View>: NSViewRepresentable {
    @Binding var shown: Bool
    let content: () -> Content

    final class Owner: NSObject, NSPopoverDelegate {
        let popover = NSPopover()
        var closed: () -> Void = {}
        func popoverDidClose(_ notification: Notification) { closed() }
    }

    func makeCoordinator() -> Owner {
        let owner = Owner()
        owner.popover.behavior = .transient
        owner.popover.delegate = owner
        return owner
    }
    func makeNSView(context: Context) -> NSView { NSView() }
    func updateNSView(_ view: NSView, context: Context) {
        let owner = context.coordinator, popover = owner.popover, isShown = $shown
        owner.closed = { if isShown.wrappedValue { isShown.wrappedValue = false } }
        guard shown else {
            if popover.isShown { popover.performClose(nil) }
            return
        }
        let page = AnyView(content().environment(\.self, context.environment))
        if let host = popover.contentViewController as? NSHostingController<AnyView> {
            host.rootView = page
        } else {
            let host = NSHostingController(rootView: page)
            host.sizingOptions = .preferredContentSize
            popover.contentViewController = host
        }
        guard !popover.isShown else { return }
        // Once this update is over: showing a popover lays out the window.
        DispatchQueue.main.async {
            guard isShown.wrappedValue, !popover.isShown, view.window != nil else { return }
            popover.show(relativeTo: view.bounds, of: view, preferredEdge: .maxY)
        }
    }
    static func dismantleNSView(_ view: NSView, coordinator: Owner) { coordinator.popover.close() }
}

extension View {
    func flyout<Content: View>(_ shown: Binding<Bool>, @ViewBuilder content: @escaping () -> Content) -> some View {
        background(Flyout(shown: shown, content: content))
    }
}
