import SwiftUI
import DockMagicKit

struct TransferHaul: DockWidget {
    let id = "transfer-haul", name = "Transfer Haul", symbol = "truck.box.fill"
    var tileWidth:TileWidth {.wide}
    var tileChrome:TileChrome {.fullBleed}
    var handlesGlyphTier:Bool {true}
    var previewStates:[PreviewState] {[.empty,.loading,.failed]}
    var previewExamples:[String] {["On the road","Deadline","Finished"]}
    var popupSizing: PopupSizing {
        let s = CGSize(width:460,height:600)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c: TileContext) -> some View { HaulTile(c:c) }
    func popup(_ c: PopupContext) -> some View { DispatchPanel(c:c) }
}

struct ClockFace<Content:View>:View {
    let plan:Manifest
    let live:Bool
    var popup = false
    @ViewBuilder let content:(Date)->Content
    @State private var lastUpdate = Date.distantPast

    var body:some View {
        let now = max(Date(),lastUpdate)
        let next = live ? plan.nextChange(after:now,popup:popup) : nil
        content(now).task(id:next) {
            // One cancellable wake for the next visible change, independent of motion.
            guard let next else {return}
            do {
                try await Task.sleep(for:.seconds(max(0,next.timeIntervalSinceNow)))
                try Task.checkCancellation()
                lastUpdate = Date()
            } catch { return }
        }
    }
}

extension Manifest {
    func nextChange(after now:Date,popup:Bool)->Date? {
        var changes:[Date] = []
        if popup, deadline != nil {
            if let midnight = Calendar.current.dateInterval(of:.day,for:now)?.end {
                changes.append(midnight)
            }
            if start == nil, let limit = latest(), limit > now {
                let minutes = floor(limit.timeIntervalSince(now)/60)
                if minutes >= 1 { changes.append(limit.addingTimeInterval(-minutes*60+0.01)) }
            }
            for speed:Double? in [100,1000,10000,nil] {
                if let start = latest(speed), start > now {changes.append(start)}
            }
        }
        if let end, end > now {
            let left = ceil(end.timeIntervalSince(now))
            let unit:Double = left >= 31536000 ? 86400 : left >= 86400 ? 3600 : left >= 3600 ? 60 : 1
            let boundary = floor((left + floor(unit/2))/unit)*unit - floor(unit/2)
            changes.append(end.addingTimeInterval(1-boundary))
            if !popup, duration >= 3600, let start {
                let percent = floor(progress(now)*100)
                let next = start.addingTimeInterval((percent+1)*duration/100+0.001)
                if next > now {changes.append(min(end,next))}
            }
            if popup, duration > 300 {
                changes.append(min(end,now.addingTimeInterval(duration/300)))
            }
        }
        return changes.min()
    }
}

struct HaulTile:View {
    let c:TileContext
    @ObservedObject var store = Depot.shared
    var body:some View {
        let p = c.isPreview ? Manifest.example(c.previewState,running:c.previewExample == "On the road",finished:c.previewExample == "Finished") : store.plan
        let loading = c.isPreview ? c.previewState == .loading : store.loading
        let error = c.isPreview ? c.previewState == .failed : store.failed
        let h = c.size.height, w = c.size.width
        let full = c.tier == .full
        ClockFace(plan:p,live:!c.isPreview && c.dockVisible){ now in
            let t = p.end?.timeIntervalSince(now) ?? p.duration
            let hint = loading ? "Wait" : error ? "Retry" : p.size.isEmpty ? "Plan" : "Edit"
            let value = p.duration == 0 ? hint : t <= 0 ? "Done" : Manifest.label(t)
            let short = p.duration == 0 || t <= 0 ? value : Manifest.label(t,short:true)
            let tall = full || h >= 50
            let job = p.size.trimmingCharacters(in:.whitespacesAndNewlines) + " " + p.unit
            let title = p.duration == 0 ? "Transfer" : p.start == nil ? "Estimate · " + job : t <= 0 ? "Complete · 100%" : "Left · " + String(Int(p.progress(now)*100)) + "% done"
            let font = min(h*(tall ? 0.31 : 0.4),w*(full ? 0.213 : 0.32))
            VStack(spacing:0){
                Road(progress:p.progress(now),small:true).frame(height:h*(tall ? 0.42 : 0.50))
                VStack(spacing:0){
                    if tall {
                        ViewThatFits(in:.horizontal) {
                            Text(title).fixedSize()
                            Text(title).fontWidth(.condensed).font(.system(size:10,weight:.medium)).fixedSize()
                            Text(p.start == nil ? "Est. · " + job : title).font(.system(size:10,weight:.medium)).fixedSize()
                            Text(p.start == nil ? job : "Time left").font(.system(size:10,weight:.medium)).fixedSize()
                            Text("Estimate")
                        }.font(.system(size:max(10,h*0.145),weight:.semibold)).foregroundStyle(gold)
                    }
                    HStack(spacing:4){
                        
                        ViewThatFits(in:.horizontal){
                            Text(value).fixedSize()
                            Text(value).font(.system(size:full ? 17 : c.tier == .compact ? 13 : 11,weight:.bold,design:.rounded)).fixedSize()
                            Text(short).font(.system(size:c.tier == .glyph ? 11 : max(13,font*0.86),weight:.bold,design:.rounded)).fixedSize()
                            Text(short).minimumScaleFactor(0.65)
                        }.font(.system(size:max(11,p.duration == 0 ? min(15,font) : font),weight:.bold,design:.rounded)).monospacedDigit()
                    }
                }.frame(maxHeight:.infinity).padding(.horizontal,3)
            }
            .frame(width:w,height:h).foregroundStyle(paper).background(c.isPopupOpen ? paint(0x734324) : ink)
            .clipShape(RoundedRectangle(cornerRadius:h*0.14))
            .overlay(RoundedRectangle(cornerRadius:h*0.14).strokeBorder(c.isHovered ? gold : .clear,lineWidth:2))
            .scaleEffect(c.isPressed ? 0.92 : 1).tileValue(title + ", " + value)
        }
    }
}
