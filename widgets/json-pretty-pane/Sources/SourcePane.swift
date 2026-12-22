import SwiftUI
import AppKit

final class SourceText: NSTextView {
    var pasteInProgress = false
    var starts = [0]
    var errorLine: Int?
    var gutter: CGFloat = 34
    var jump = 0
    var onInput: ((String, Bool) -> Void)?
    var needsFocus = true
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if let window, needsFocus {
            needsFocus = false
            window.makeFirstResponder(self)
        }
    }
    override func paste(_ sender: Any?) {
        pasteInProgress = true
        defer { pasteInProgress = false }
        super.paste(sender)
    }
    override func didChangeText() {
        super.didChangeText()
        onInput?(string, pasteInProgress)
    }
    func rebuild(_ issue: Issue?) {
        errorLine = issue?.limit == false ? issue?.line : nil
        starts = [0]
        var cr = false
        for (i, unit) in string.utf16.enumerated() {
            if unit == 13 || unit == 10 {
                if cr && unit == 10 { starts[starts.count-1] = i+1 }
                else { starts.append(i+1) }
            }
            cr = unit == 13
        }
        gutter = max(34, CGFloat(String(starts.count).count)*7+13)
        let style = NSMutableParagraphStyle()
        style.minimumLineHeight = 20
        style.firstLineHeadIndent = gutter
        style.headIndent = gutter
        style.lineBreakMode = .byCharWrapping
        let attributes: [NSAttributedString.Key:Any] = [.font:NSFont.monospacedSystemFont(ofSize:13,weight:.medium),.foregroundColor:NSColor.white,.paragraphStyle:style]
        typingAttributes = attributes
        textStorage?.setAttributes(attributes, range:NSRange(location:0,length:string.utf16.count))
        needsDisplay = true
    }
    override func drawBackground(in rect: NSRect) {
        super.drawBackground(in:rect)
        guard let layoutManager, let textContainer else { return }
        let origin = textContainerOrigin
        let range = layoutManager.glyphRange(forBoundingRect:rect.offsetBy(dx:-origin.x,dy:-origin.y), in:textContainer)
        let first = range.location < layoutManager.numberOfGlyphs ? layoutManager.characterIndexForGlyph(at:range.location) : string.utf16.count
        var low = 0, high = starts.count
        while low < high {
            let mid = (low+high)/2
            if starts[mid] < first { low = mid+1 } else { high = mid }
        }
        let length = string.utf16.count
        for n in max(0,low-1)..<starts.count {
            if starts[n] > length { break }
            let lineRect = starts[n] == length ? layoutManager.extraLineFragmentRect :
                layoutManager.lineFragmentRect(forGlyphAt:layoutManager.glyphIndexForCharacter(at:starts[n]),effectiveRange:nil)
            let y = origin.y + lineRect.minY
            if y > rect.maxY { break }
            let error = n+1 == errorLine
            if error {
                NSColor.systemRed.withAlphaComponent(0.22).setFill()
                NSRect(x:0,y:y,width:bounds.width,height:20).fill()
            }
            let label = String(n+1) as NSString
            let attrs: [NSAttributedString.Key:Any] = [.font:NSFont.monospacedSystemFont(ofSize:11,weight:.semibold),
                .foregroundColor:error ? NSColor(Ink.coral) : NSColor(Ink.faint).withAlphaComponent(0.76)]
            label.draw(at:NSPoint(x:gutter-label.size(withAttributes:attrs).width-7,y:y+3),withAttributes:attrs)
        }
    }
}

struct SourcePane: NSViewRepresentable {
    let model: FolderModel
    var jump: Int
    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        let text = SourceText(frame:NSRect(origin:.zero,size:scroll.contentSize))
        text.isRichText = false
        text.drawsBackground = false
        text.isAutomaticQuoteSubstitutionEnabled = false
        text.isAutomaticDashSubstitutionEnabled = false
        text.isAutomaticTextReplacementEnabled = false
        text.isAutomaticSpellingCorrectionEnabled = false
        text.isContinuousSpellCheckingEnabled = false
        text.isAutomaticLinkDetectionEnabled = false
        text.allowsUndo = true
        text.insertionPointColor = .white
        text.textContainerInset = NSSize(width:0,height:9)
        text.autoresizingMask = [.width]
        text.isVerticallyResizable = true
        text.isHorizontallyResizable = false
        text.textContainer?.widthTracksTextView = true
        text.maxSize = NSSize(width:CGFloat.greatestFiniteMagnitude,height:CGFloat.greatestFiniteMagnitude)
        text.setAccessibilityLabel("JSON source")
        text.onInput = { [weak model, weak text] input, paste in
            model?.edit(input,paste:paste)
            text?.rebuild(model?.document.issue)
        }
        scroll.documentView = text
        text.rebuild(nil)
        return scroll
    }
    func updateNSView(_ scroll:NSScrollView, context:Context) {
        guard let text = scroll.documentView as? SourceText else { return }
        if !text.string.utf8.elementsEqual(model.source.utf8) {
            text.string = model.source
            text.undoManager?.removeAllActions(withTarget:text)
            text.rebuild(model.document.issue)
            text.setSelectedRange(NSRange(location:0,length:0))
            text.scrollToBeginningOfDocument(nil)
            if model.source.isEmpty { text.window?.makeFirstResponder(text) }
        }
        if jump != text.jump {
            text.jump = jump
            if let issue = model.document.issue {
                let range = NSRange(location:issue.offset,length:0)
                text.window?.makeFirstResponder(text)
                text.setSelectedRange(range)
                text.scrollRangeToVisible(range)
            }
        }
    }
}
