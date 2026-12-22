import SwiftUI
import AppKit
import DockMagicKit

// Keep typing and navigation in one responder, even when the grid scrolls.
private final class SearchEditor: NSTextView {
    var search: CabinetSearch?
    override func didChangeText() {
        super.didChangeText()
        search?.query = string.components(separatedBy: .newlines).joined(separator: " ")
    }
    override func keyDown(with event: NSEvent) {
        if !hasMarkedText(), event.modifierFlags.intersection([.command,.option,.control,.shift]).isEmpty {
            switch event.keyCode {
            case 123: search?.move(-1, 0)
            case 124: search?.move(1, 0)
            case 125: search?.move(0, 1)
            case 126: search?.move(0, -1)
            case 36, 76: if !event.isARepeat { search?.submit() }
            case 53: DM.closePopup()
            default: super.keyDown(with: event)
            }
        } else { super.keyDown(with: event) }
    }
}

struct CabinetSearch: NSViewRepresentable {
    @Binding var query: String
    var active: Bool
    var move: (Int,Int) -> Void
    var submit: () -> Void
    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.drawsBackground = false
        let editor = SearchEditor(frame: NSRect(x: 0, y: 0, width: 100, height: 22))
        editor.drawsBackground = false
        editor.isRichText = false
        editor.font = .systemFont(ofSize: 14)
        editor.textColor = .white
        editor.insertionPointColor = .white
        editor.isAutomaticQuoteSubstitutionEnabled = false
        editor.isAutomaticDashSubstitutionEnabled = false
        editor.isAutomaticTextReplacementEnabled = false
        editor.isAutomaticSpellingCorrectionEnabled = false
        editor.isHorizontallyResizable = true
        editor.isVerticallyResizable = false
        editor.maxSize = NSSize(width: 100000, height: 22)
        editor.autoresizingMask = [.width]
        editor.textContainer?.widthTracksTextView = false
        editor.textContainer?.containerSize = NSSize(width: 100000, height: 22)
        editor.textContainerInset = NSSize(width: 0, height: 2)
        editor.setAccessibilityLabel("Search drawers")
        scroll.documentView = editor
        return scroll
    }
    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let editor = scroll.documentView as? SearchEditor else { return }
        let needsFocus = active && editor.search?.active != true
        editor.search = self
        if editor.string != query && !editor.hasMarkedText() {
            editor.string = query
            editor.setSelectedRange(NSRange(location: editor.string.utf16.count, length: 0))
            editor.scrollRangeToVisible(editor.selectedRange())
        }
        if needsFocus {
            DispatchQueue.main.async { [weak editor] in
                if let editor { editor.window?.makeFirstResponder(editor) }
            }
        }
    }
}
