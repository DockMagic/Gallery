import SwiftUI
import AppKit

struct PaperEditor: NSViewRepresentable {
    let value: String
    let mark: NSRange?
    let moveCaret: (Int) -> Void
    let edit: (String, Int) -> Void
    final class Coordinator: NSObject, NSTextViewDelegate {
        let moveCaret: (Int) -> Void
        let edit: (String, Int) -> Void
        var updating = false
        var previous: NSRange?
        var origin: CGPoint?
        init(_ editor: PaperEditor) {
            moveCaret = editor.moveCaret
            edit = editor.edit
        }
        func textDidChange(_ event: Notification) {
            guard !updating, let editor = event.object as? NSTextView else { return }
            origin = nil
            edit(editor.string, editor.selectedRange().location)
        }
        func textViewDidChangeSelection(_ event: Notification) {
            guard !updating, let editor = event.object as? NSTextView else { return }
            let selection = editor.selectedRange()
            if selection.location != NSNotFound { moveCaret(selection.location) }
        }
    }
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSTextView.scrollableTextView()
        scroll.drawsBackground = false
        scroll.scrollerStyle = .overlay
        if let view = scroll.documentView as? NSTextView {
            view.isRichText = false
            view.allowsUndo = true
            view.drawsBackground = false
            view.font = NSFont(name:"Georgia", size:16) ?? .systemFont(ofSize:16)
            view.textColor = NSColor(Ink.blue)
            view.insertionPointColor = NSColor(Ink.red)
            view.textContainerInset = NSSize(width: 10,height: 9)
            view.isAutomaticQuoteSubstitutionEnabled = false
            view.isAutomaticDashSubstitutionEnabled = false
            view.isAutomaticTextReplacementEnabled = false
            view.delegate = context.coordinator
        }
        return scroll
    }
    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let view = scroll.documentView as? NSTextView else { return }
        let cache = context.coordinator
        cache.updating = true
        defer { cache.updating = false }
        if view.string != value {
            view.string = value
            view.undoManager?.removeAllActions(withTarget: view)
            cache.previous = nil
            cache.origin = nil
        }
        guard cache.previous != mark, let layout = view.layoutManager else { return }
        let all = NSRange(location:0, length:(value as NSString).length)
        layout.removeTemporaryAttribute(.backgroundColor, forCharacterRange: all)
        cache.previous = mark
        if let mark, NSMaxRange(mark) <= all.length {
            if cache.origin == nil { cache.origin = scroll.contentView.bounds.origin }
            layout.addTemporaryAttribute(.backgroundColor, value: NSColor(Ink.red).withAlphaComponent(0.22), forCharacterRange:mark)
            view.scrollRangeToVisible(mark)
        } else if let origin = cache.origin {
            scroll.contentView.scroll(to:origin)
            scroll.reflectScrolledClipView(scroll.contentView)
            cache.origin = nil
        }
    }
}
