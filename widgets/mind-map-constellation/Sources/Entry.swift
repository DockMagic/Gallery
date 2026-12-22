import SwiftUI

// Use the text system's insertion commands so input methods can finish composing first.
final class IdeaTextView: NSTextView {
    var add: (Bool) -> Void = { _ in }
    var change: (String) -> Void = { _ in }
    var lastFocus: UUID?
    override func insertTab(_ sender: Any?) { add(true) }
    override func insertNewline(_ sender: Any?) { add(false) }
    override func insertLineBreak(_ sender: Any?) { add(false) }
    override func didChangeText() {
        super.didChangeText()
        if !hasMarkedText() { change(string) }
    }
}

struct Entry: View {
    let text: String
    let placeholder: String
    let focusID: UUID
    let change: (String) -> Void
    let add: (Bool) -> Void

    var body: some View {
        ZStack(alignment:.leading) {
            if text.isEmpty {
                Text(placeholder).font(.system(size:15,weight:.medium))
                    .foregroundStyle(dim).lineLimit(1).allowsHitTesting(false)
            }
            LineEditor(entry:self)
        }
    }
}

private struct LineEditor: NSViewRepresentable {
    let entry: Entry

    func makeNSView(context: Context) -> NSScrollView {
        let box = NSScrollView()
        box.drawsBackground = false
        box.borderType = .noBorder
        box.hasVerticalScroller = false
        box.hasHorizontalScroller = false
        let field = IdeaTextView(frame:NSRect(x:0,y:0,width:100,height:20))
        field.isRichText = false
        field.importsGraphics = false
        field.font = .systemFont(ofSize:15,weight:.medium)
        field.textColor = .white
        field.insertionPointColor = NSColor(gold)
        field.drawsBackground = false
        field.isHorizontallyResizable = true
        field.isVerticallyResizable = false
        field.maxSize = NSSize(width:100000,height:20)
        field.autoresizingMask = [.width]
        field.textContainer?.widthTracksTextView = false
        field.textContainer?.containerSize = NSSize(width:100000,height:20)
        field.textContainer?.lineFragmentPadding = 0
        field.textContainerInset = .zero
        field.setAccessibilityLabel("Selected idea")
        box.documentView = field
        return box
    }

    func updateNSView(_ box: NSScrollView, context: Context) {
        guard let field = box.documentView as? IdeaTextView else { return }
        field.add = entry.add
        field.change = entry.change
        let needsFocus = field.lastFocus != entry.focusID
        if field.string != entry.text && (needsFocus || !field.hasMarkedText()) {
            field.string = entry.text
            field.scrollRangeToVisible(field.selectedRange())
        }
        if needsFocus {
            field.lastFocus = entry.focusID
            DispatchQueue.main.async { [weak field] in
                guard let field, let window = field.window else { return }
                window.makeFirstResponder(field)
                field.selectAll(nil)
                field.scrollRangeToVisible(NSRange(location:0,length:0))
            }
        }
    }
}
