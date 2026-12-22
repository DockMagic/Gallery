import AppKit
import CoreText

extension Book {
    func report(_ date: Date) -> String {
        let week = Dates.week(date)
        var lines = ["Binder Planner   /   \(Dates.label(week[0],"MMM d, yyyy")) – \(Dates.label(week[6],"MMM d, yyyy"))"]
        for day in week {
            let page = self[day]
            lines += ["",Dates.label(day,"EEEE, MMMM d")]
            if page.empty { lines.append("No entries") }
            for (i,item) in page.priorities.enumerated() where !item.text.clean.isEmpty {
                lines.append("[\(item.done ? "x" : " ")] Priority \(i+1)   \(item.text)")
            }
            for item in page.events.sorted(by: { $0.hour < $1.hour }) where !item.text.clean.isEmpty {
                lines.append("[\(item.done ? "x" : " ")] \(Dates.time(item.hour))   \(item.text)")
            }
            if !page.notes.clean.isEmpty { lines.append("Notes   " + page.notes) }
        }
        return lines.joined(separator: "\n")
    }
    func pdf(_ date: Date) throws -> Data {
        let data = NSMutableData()
        var rect = CGRect(x:0,y:0,width:612,height:792)
        guard let sink = CGDataConsumer(data:data), let context = CGContext(consumer:sink,mediaBox:&rect,nil) else { throw CocoaError(.fileWriteUnknown) }
        let report = report(date)
        let style = NSMutableParagraphStyle()
        style.paragraphSpacing = 4
        style.lineSpacing = 2
        let copy = NSMutableAttributedString(string:report,attributes:[.font:NSFont(name:"Georgia",size:12) ?? NSFont.systemFont(ofSize:12),.paragraphStyle:style])
        var pos = 0
        let headings = Set(Dates.week(date).map { Dates.label($0,"EEEE, MMMM d") })
        for line in report.components(separatedBy:"\n") {
            let length = (line as NSString).length
            if pos == 0 || headings.contains(line) {
                let size: CGFloat = pos == 0 ? 20 : 16
                copy.addAttributes([.font:NSFont(name:"Georgia-Bold",size:size) ?? NSFont.boldSystemFont(ofSize:size),.foregroundColor:NSColor(srgbRed:0.54,green:0.19,blue:0.09,alpha:1)],range:NSRange(location:pos,length:length))
            }
            pos += length+1
        }
        let setter = CTFramesetterCreateWithAttributedString(copy)
        let path = CGPath(rect:rect.insetBy(dx:48,dy:46),transform:nil)
        var offset = 0
        while offset < copy.length {
            let frame = CTFramesetterCreateFrame(setter,CFRangeMake(offset,0),path,nil)
            let count = CTFrameGetVisibleStringRange(frame).length
            guard count > 0 else { throw CocoaError(.fileWriteUnknown) }
            context.beginPDFPage(nil)
            context.textMatrix = .identity
            CTFrameDraw(frame,context)
            context.endPDFPage()
            offset += count
        }
        context.closePDF()
        return data as Data
    }
}
