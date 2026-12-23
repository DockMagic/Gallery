import SwiftUI
import AppKit

// Keep straight quotes, repeated hyphens and whitespace exactly as entered.
struct ValueEditor: NSViewRepresentable {
    let model: GhostModel
    let value: String
    let ink: Color
    let size: CGFloat

    func makeCoordinator() -> Coordinator { Coordinator(model) }
    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSTextView.scrollableTextView()
        scroll.drawsBackground = false
        scroll.hasHorizontalScroller = false
        scroll.autohidesScrollers = true
        if let view = scroll.documentView as? NSTextView {
            view.drawsBackground = false
            view.isRichText = false
            view.importsGraphics = false
            view.allowsUndo = true
            view.isAutomaticQuoteSubstitutionEnabled = false
            view.isAutomaticDashSubstitutionEnabled = false
            view.isAutomaticTextReplacementEnabled = false
            view.isAutomaticSpellingCorrectionEnabled = false
            view.isContinuousSpellCheckingEnabled = false
            view.isAutomaticLinkDetectionEnabled = false
            view.isAutomaticDataDetectionEnabled = false
            view.smartInsertDeleteEnabled = false
            view.textContainerInset = NSSize(width: 7, height: 10)
            view.setAccessibilityLabel("Original text")
            view.delegate = context.coordinator
            DispatchQueue.main.async { [weak view] in
                if let view { view.window?.makeFirstResponder(view) }
            }
        }
        return scroll
    }
    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let view = scroll.documentView as? NSTextView else { return }
        let font = NSFont.monospacedSystemFont(ofSize: size, weight: .regular)
        if view.font != font { view.font = font }
        if view.textColor != NSColor(ink) { view.textColor = NSColor(ink) }
        if !view.string.utf8.elementsEqual(value.utf8) {
            // A cleared draft must not retain undo ranges into the old value.
            context.coordinator.history.removeAllActions()
            view.string = value
            view.setSelectedRange(NSRange(location: 0, length: 0))
            view.scrollRangeToVisible(view.selectedRange())
        }
    }
    @MainActor final class Coordinator: NSObject, NSTextViewDelegate {
        let model: GhostModel
        let history = UndoManager()
        init(_ model: GhostModel) { self.model = model }
        func undoManager(for view: NSTextView) -> UndoManager? { history }

        func textView(_ textView: NSTextView, shouldChangeTextIn range: NSRange,
                      replacementString: String?) -> Bool {
            guard let addition = replacementString else { return true }
            let old = textView.string as NSString
            guard (0...old.length).contains(range.location),
                  (0...(old.length - range.location)).contains(range.length) else { return false }
            if addition.utf8.count > Blacklight.limit ||
                old.replacingCharacters(in: range, with: addition).utf8.count > Blacklight.limit {
                model.tooLong = true
                return false
            }
            return true
        }
        func textDidChange(_ notification: Notification) {
            guard let view = notification.object as? NSTextView else { return }
            model.change(view.string)
            if view.string.utf8.count > Blacklight.limit {
                history.removeAllActions()
                view.string = model.draft.text
            }
        }
    }
}
