import DockMagicKit
import SwiftUI

// A blank set of axes with a technical pencil above the baseline.
struct BlankFigure: View {
    var body: some View {
        Canvas { ctx, size in
            let a = min(size.width,size.height)
            let w = size.width, h = size.height
            let line = max(1.3, a*0.038)
            var axes = Path()
            axes.move(to: CGPoint(x: line*1.6, y: line))
            axes.addLine(to: CGPoint(x: line*1.6, y: h-line*1.6))
            axes.addLine(to: CGPoint(x: w-line, y: h-line*1.6))
            for i in 1...3 {
                let y = (h-line*3)*CGFloat(i)/4 + line
                axes.move(to: CGPoint(x: 0, y: y))
                axes.addLine(to: CGPoint(x: line*1.6, y: y))
            }
            ctx.stroke(axes, with: .color(Ink.black),lineWidth: line)
            ctx.translateBy(x: w*0.54,y: h*0.44)
            ctx.rotate(by: .degrees(39))
            let b = a*0.105
            let shaft = CGRect(x: -b,y: -a*0.38,width: 2*b,height: a*0.59)
            ctx.fill(Path(roundedRect: shaft,cornerRadius: b*0.3),
                     with: .linearGradient(Gradient(colors: [Ink.dark,Ink.light,Ink.teal,Ink.dark]),
                                           startPoint: CGPoint(x: -b,y: 0),endPoint: CGPoint(x: b,y: 0)))
            ctx.fill(Path(CGRect(x: -b, y: -a*0.28,width: 2*b,height: a*0.042)),with: .color(Ink.paper))
            var nib = Path()
            nib.move(to: CGPoint(x: -b,y: a*0.21))
            nib.addLine(to: CGPoint(x: b,y: a*0.21))
            nib.addLine(to: CGPoint(x: 0,y: a*0.43))
            nib.closeSubpath()
            ctx.fill(nib, with: .color(Ink.black))
        }
    }
}

struct SideReadout {
    let mean: String
    let detail: String

    init(mean: String, margin: String?) {
        self.mean = mean
        detail = margin.map { "±" + $0 } ?? "n = 1"
    }
}

struct LabTile: View {
    let c: TileContext
    @ObservedObject private var lab = Lab.shared
    @State private var replay = 0
    private var page: LabPage { LabPage(lab,c.isPreview,c.previewState,c.previewExample) }
    private var w: CGFloat { c.size.width }
    private var h: CGFloat { c.size.height }

    var body: some View {
        let p = page
        let corner = min(18,h*0.19)
        let shape = RoundedRectangle(cornerRadius: corner,style: .continuous)
        ZStack {
            shape.fill(Ink.paper)
            shape.fill(Ink.teal.opacity(c.isPressed ? 0.22 : c.isPopupOpen ? 0.11 : c.isHovered ? 0.06 : 0))
            shape.strokeBorder(c.isHovered || c.isPressed || c.isPopupOpen ? Ink.teal : Ink.black.opacity(0.25),
                               lineWidth: c.isPopupOpen ? 3 : c.isHovered ? 2 : 0.8)
            if let last = p.series.last, !p.unsaved {
                data(last,p.bars).tileValue(description(last,p.bars))
            } else {
                blank(p)
            }
        }
        .frame(width: w,height: h)
        .foregroundStyle(Ink.black)
        .lineLimit(1)
        .task { if !c.isPreview { await lab.load() } }
        .onChange(of: c.isHovered) { _, hovering in if hovering && !c.isPopupOpen { replay += 1 } }
        .onChange(of: c.isPopupOpen) { _, open in if !open { replay += 1 } }
        .onChange(of: c.dockVisible) { _, shown in if shown { replay += 1 } }
    }

    private func description(_ row: Series, _ mode: Bars) -> String {
        let values = Figures.readout(row.stats.mean, margin: row.stats.radius(mode))
        let error = values.margin.map { " ± \($0) \(mode.rawValue)" } ?? ", one replicate"
        return "\(row.group.name), mean \(values.mean)" + error
    }

    private func blank(_ p: LabPage) -> some View {
        let failed = p.state == .failed || p.unsaved
        let title = p.unsaved ? "Not saved" : failed ? "Read error" : p.state == .waiting ? "Loading" : "Replicate Lab"
        let detail = failed ? "Open to retry" : p.state == .waiting ? "Reading groups" : "Add a group"
        return SwiftUI.Group {
            if w < 60 {
                VStack(spacing: 0) {
                    BlankFigure().frame(width: max(11,h-15),height: max(10,h-15))
                    Text(failed ? "Retry" : p.state == .waiting ? "Wait" : "Add")
                        .font(.system(size: 10,weight: .semibold))
                }
            } else if w < h*1.55 {
                VStack(spacing: 2) {
                    BlankFigure().frame(width: h*0.42,height: h*0.42)
                    Text(title).font(.system(size: 10,weight: .bold))
                    Text(detail).font(.system(size: 10)).foregroundStyle(Ink.teal)
                }
            } else {
                HStack(spacing: max(3,h*0.13)) {
                    BlankFigure().frame(width: h*0.68,height: h*0.68)
                    VStack(alignment: .leading,spacing: h > 45 ? 3 : 0) {
                        Text(title).font(.system(size: max(10,h*0.245),weight: .bold,design: .serif))
                        Text(detail).font(.system(size: max(10,h*0.2),weight: .medium)).foregroundStyle(Ink.teal)
                    }
                }.padding(.horizontal,4)
            }
        }.tileValue(title+" · "+detail)
    }

    private func picture(_ row: Series, _ mode: Bars) -> some View {
        Plot(rows: [row], bars: mode,tiny: true,still: c.isPreview || !c.dockVisible)
            .id("\(row.id)-\(row.group.raw)-\(mode.rawValue)-\(replay)")
    }

    private func fitted(_ text: String,_ size: CGFloat,_ condensed: Bool = false) -> some View {
        Text(text).font(.system(size: size,weight: .bold).width(condensed ? .condensed : .standard))
            .monospacedDigit().fixedSize()
    }

    // Keep the full number and 10 pt height if condensed type is still too wide.
    private func narrow(_ text: String, width: CGFloat, size: CGFloat = 10) -> some View {
        fitted(text,size,true).visualEffect { content, proxy in
            content.scaleEffect(x: min(1,width/max(1,proxy.size.width)),y: 1)
        }.frame(width: width)
    }

    private func smallSide(_ row: Series, _ mode: Bars, _ values: SideReadout) -> some View {
        let meanSize: CGFloat = h > 26 ? 13 : 11
        let detailSize: CGFloat = h > 26 ? 11 : 10
        let spacing: CGFloat = h > 26 ? -1 : -2
        let usable = w - 5
        func pair(_ size: CGFloat, _ lower: CGFloat, condensed: Bool, plot: Bool) -> some View {
            HStack(spacing: 1) {
                if plot {
                    picture(row,mode).frame(width: max(10,w*0.29),height: h*0.80)
                }
                VStack(spacing: spacing) {
                    fitted(values.mean,size,condensed)
                    fitted(values.detail,lower,condensed).foregroundStyle(Ink.teal)
                }
            }.fixedSize()
        }
        return ViewThatFits(in: .horizontal) {
            pair(meanSize,detailSize,condensed: false,plot: true)
            pair(meanSize,detailSize,condensed: true,plot: true)
            pair(10,10,condensed: true,plot: true)
            pair(meanSize,detailSize,condensed: false,plot: false)
            pair(meanSize,detailSize,condensed: true,plot: false)
            VStack(spacing: spacing) {
                narrow(values.mean,width: usable)
                narrow(values.detail,width: usable).foregroundStyle(Ink.teal)
            }
        }.frame(width: usable)
    }

    @ViewBuilder private func data(_ row: Series, _ mode: Bars) -> some View {
        let (m,radius) = Figures.readout(row.stats.mean, margin: row.stats.radius(mode))
        let title = row.group.name
        let label = radius == nil ? "Mean" : "Mean ± " + mode.rawValue
        let combined = m + (radius.map { " ± " + $0 } ?? "")
        let tight = m + (radius.map { "±" + $0 } ?? "")
        let errorOnly = radius.map { "±" + $0 + " " + mode.rawValue }
        if w >= h*1.65 {
            let big = h >= 48
            let valueSize = max(12,h*0.30)
            let available = w - 2*max(4,h*0.118) - max(3,h*0.09)
            let graph = big ? h*1.02 : min(h*0.80,max(13,available-CGFloat(tight.count)*4.9))
            let width = available - graph
            HStack(spacing: max(3,h*0.09)) {
                picture(row, mode).frame(width: graph,height: h*0.80)
                VStack(alignment: .leading, spacing: h > 78 ? 3 : 0) {
                    if big {
                        HStack(spacing: 4) {
                            Text(title).font(.system(size: max(10,h*0.208),weight: .bold,design: .serif))
                                .truncationMode(.middle)
                            if h > 88 {
                                Text("· n = \(row.stats.n)").font(.system(size: max(11,h*0.135),weight: .medium))
                                    .foregroundStyle(Ink.secondary).fixedSize()
                            }
                        }
                    } else {
                        HStack(spacing: 3) {
                            Text(title).font(.system(size: 10,weight: .bold).width(.condensed))
                                .truncationMode(.middle)
                            if radius != nil {
                                Text(mode.rawValue).font(.system(size: 10,weight: .semibold).width(.condensed))
                                    .foregroundStyle(Ink.teal).fixedSize()
                            }
                        }
                    }
                    if big && tight.count > 13, let errorOnly {
                        ViewThatFits(in: .horizontal) {
                            fitted(m,valueSize)
                            fitted(m, max(12,h*0.24),true)
                            fitted(m,10,true)
                        }
                        Text(errorOnly).font(.system(size: max(10,h*0.168),weight: .bold).width(.condensed))
                            .foregroundStyle(Ink.teal).minimumScaleFactor(0.92)
                    } else {
                        ViewThatFits(in: .horizontal) {
                            fitted(combined,valueSize)
                            fitted(combined,valueSize,true)
                            fitted(tight,max(11,valueSize*0.91),true)
                            fitted(tight,max(10,valueSize*0.78),true)
                            narrow(tight,width: width,size: max(10,valueSize*0.78))
                        }
                        if big {
                            Text(label).foregroundStyle(Ink.teal).font(.system(size: max(10,h*0.17),weight: .semibold))
                        }
                    }
                }.frame(width: max(1,width),alignment: .leading)
            }
        } else if h >= 44 {
            VStack(spacing: 0) {
                Text(title).font(.system(size: max(10,h*0.162),weight: .semibold,design: .serif))
                    .truncationMode(.middle)
                picture(row,mode).frame(width: w*0.72)
                let split = h >= 64 && tight.count > 13
                ViewThatFits(in: .horizontal) {
                    fitted(split ? m : combined,max(12,h*0.20))
                    fitted(split ? m : tight,max(12,h*0.21),true)
                    fitted(split ? m : tight,11,true)
                    narrow(split ? m : tight,width: w-8)
                }
                if h >= 64 {
                    ViewThatFits(in: .horizontal) {
                        Text(split ? (errorOnly ?? "Mean") : label)
                            .font(.system(size: 10,weight: .semibold).width(.condensed)).fixedSize()
                        narrow(errorOnly ?? label,width: w-8)
                    }.foregroundStyle(Ink.teal)
                }
            }.padding(.horizontal,4).padding(.vertical,3)
        } else {
            smallSide(row,mode,SideReadout(mean: m,margin: radius))
        }
    }
}
