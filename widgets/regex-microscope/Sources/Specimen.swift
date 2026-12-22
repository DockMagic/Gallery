import SwiftUI
import AppKit

final class SampleText: NSTextView {
    var markers: [(Int,NSColor)] = []
    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard let layoutManager, let textContainer else { return }
        for (index, tint) in markers {
            let caret = layoutManager.boundingRect(forGlyphRange: layoutManager.glyphRange(
                forCharacterRange: NSRange(location:index,length:0), actualCharacterRange:nil), in:textContainer)
            var rect = caret.offsetBy(dx:textContainerOrigin.x,dy:textContainerOrigin.y)
            if index == string.utf16.count, layoutManager.extraLineFragmentRect.height > 0 {
                rect = layoutManager.extraLineFragmentRect.offsetBy(dx:textContainerOrigin.x,dy:textContainerOrigin.y)
            }
            rect.size = CGSize(width:2,height:max(rect.height,16))
            tint.setFill()
            rect.fill()
        }
    }
}

struct Specimen: NSViewRepresentable {
    @Binding var text: String
    let matches: [[NSRange]]
    let selected: Int
    let jump: Int

    final class Coordinator: NSObject, NSTextViewDelegate {
        var owner: Specimen
        init(_ owner: Specimen) { self.owner = owner }
        func textDidChange(_ notification: Notification) {
            guard let input = notification.object as? SampleText else { return }
            owner.text = input.string
            if input.string != owner.text { input.string = owner.text }
        }
    }
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView()
        let editor = SampleText(frame:.zero)
        editor.isRichText = false
        editor.allowsUndo = true
        editor.isAutomaticQuoteSubstitutionEnabled = false
        editor.isAutomaticDashSubstitutionEnabled = false
        editor.isAutomaticTextReplacementEnabled = false
        editor.isAutomaticSpellingCorrectionEnabled = false
        editor.isContinuousSpellCheckingEnabled = false
        editor.font = .monospacedSystemFont(ofSize:14,weight:.medium)
        editor.textColor = NSColor(Color.frost)
        editor.insertionPointColor = NSColor(Color.mintInk)
        let style = NSMutableParagraphStyle()
        style.lineSpacing = 6
        editor.defaultParagraphStyle = style
        editor.typingAttributes[.paragraphStyle] = style
        editor.textContainerInset = NSSize(width:8,height:9)
        editor.isVerticallyResizable = true
        editor.isHorizontallyResizable = false
        editor.autoresizingMask = [.width]
        editor.textContainer?.widthTracksTextView = true
        editor.textContainer?.containerSize = NSSize(width:0,height:CGFloat.greatestFiniteMagnitude)
        editor.drawsBackground = false
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.documentView = editor
        editor.delegate = context.coordinator
        return scroll
    }
    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let editor = scroll.documentView as? SampleText, let layout = editor.layoutManager else { return }
        let previous = context.coordinator.owner
        context.coordinator.owner = self
        let changed = editor.string != text
        if changed {
            editor.string = text
            editor.setSelectedRange(NSRange(location:0,length:0))
            scroll.contentView.scroll(to:.zero)
            scroll.reflectScrolledClipView(scroll.contentView)
        }
        guard changed || previous.matches != matches || previous.selected != selected || previous.jump != jump else { return }
        let full = NSRange(location:0,length:text.utf16.count)
        for attr in [NSAttributedString.Key.foregroundColor,.backgroundColor,.underlineStyle,.underlineColor] {
            layout.removeTemporaryAttribute(attr,forCharacterRange:full)
        }
        editor.markers = []
        for (index, match) in matches.enumerated() {
            let range = match[0]
            guard NSMaxRange(range) <= full.length else { continue }
            let active = index == selected
            let tint = NSColor(Color.mintInk)
            if range.length == 0 {
                editor.markers.append((range.location, active ? NSColor(Color.goldInk) : tint))
            } else {
                layout.addTemporaryAttributes([.backgroundColor:tint.withAlphaComponent(active ? 0.9 : 0.18),
                                                .foregroundColor:active ? NSColor(Color.well) : tint],forCharacterRange:range)
                if active {
                    for (i,group) in match.enumerated() where i > 0 && group.location != NSNotFound && group.length > 0 {
                        layout.addTemporaryAttributes([.underlineStyle:NSUnderlineStyle.thick.rawValue,
                                                       .underlineColor:NSColor(Color.stains[i % Color.stains.count])],forCharacterRange:group)
                    }
                }
            }
            if active && previous.jump != jump { editor.scrollRangeToVisible(range) }
        }
        editor.needsDisplay = true
    }
}
