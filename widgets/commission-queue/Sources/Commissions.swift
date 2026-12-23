import DockMagicKit
import SwiftUI

struct Commissions: DockWidget {
    let id = "commissions"
    let name = "Commissions"
    let symbol = "paintpalette"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let size = CGSize(width:712,height:610)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Overdue","Month","Edit","Busy shelf","Paid next","Finished balance"] }
    func tile(_ c: TileContext) -> some View {
        TileRoot(c:c)
    }
    func popup(_ c: PopupContext) -> some View {
        PopupRoot(c:c)
    }
}

struct BalanceCoin: View {
    let diameter: Double
    var body: some View {
        Circle()
            .fill(LinearGradient(colors:[Color(0xffedaa),Color.brass,Color(0xda882c)],startPoint:.topLeading,endPoint:.bottomTrailing))
            .overlay(Circle().strokeBorder(Color(0x96531e),lineWidth:0.8))
            .overlay {
                if diameter >= 11 {
                    Text("$").font(.system(size:max(10,diameter*0.73),weight:.heavy,design:.serif))
                        .foregroundStyle(Color(0x562d14)).fixedSize()
                } else {
                    Circle().inset(by:1.8).strokeBorder(Color(0x99561a),lineWidth:0.8)
                }
            }
            .frame(width:diameter,height:diameter)
            .accessibilityLabel("Unpaid balance on the rack")
    }
}

struct TileArt: View, Animatable {
    var hasDebt: Bool
    var job: Job?
    var travel: Double
    var animatableData: Double {
        get { travel }
        set { travel=newValue }
    }
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let rail = min(7,max(2,h*0.115))
            let base = h-rail*1.45
            let y = base*(0.51+0.49*travel)
            let x = w*(0.34+0.16*travel)
            ZStack(alignment:.topLeading) {
                Rail().frame(width:w-2,height:rail).position(x:w/2,y:base+rail/2)
                if travel < 0.99 {
                    Rail().frame(width:w*0.63,height:rail).position(x:w*0.34,y:base*0.51+rail/2)
                        .opacity(1-travel)
                }
                if let job {
                    let sz = job.paintingSize(w*0.94,base-1)
                    let scale = (0.49+0.51*travel) * (h < 30 ? 1/job.format.1 : 1)
                    let ph = sz.height*scale
                    Portrait(variant:job.variant,progress:job.stage.fill*travel)
                        .frame(width:sz.width*scale,height:ph)
                        .position(x:x,y:y-ph/2)
                } else {
                    Brushes().frame(width:w*0.9,height:max(1,y-1)).position(x:x,y:y/2)
                }
                if hasDebt {
                    let d = min(18,max(11,h*0.27))
                    BalanceCoin(diameter:d).position(x:w-d/2-1,y:base-d/2)
                }
            }
        }
    }
}

struct CommissionsTile: View {
    let c:TileContext
    @ObservedObject var model:Studio
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var travel = 1.0
    @State private var event = UUID()
    var job:Job? { model.book.next }
    var hasDebt:Bool { model.book.owedLabel != nil }
    var days:Int { job?.due.distance(from:model.today) ?? 0 }
    var message:String {
        switch model.phase {
        case .loading: return "Loading"
        case .failed: return "Read error"
        case .ready: return model.book.idleLabel
        }
    }
    var voice:String {
        guard let job else { return message }
        let money = model.book.owedLabel.map { ", \($0) across all jobs" } ?? ""
        return "\(job.client), \(job.due.countdown(model.today))" + money
    }
    func slide() {
        guard !reduce, !c.isPreview, c.dockVisible else { return }
        event = UUID()
        let token = event
        travel = 0
        Task { @MainActor in
            try? await Task.sleep(for:.milliseconds(22))
            guard event == token else { return }
            withAnimation(.easeInOut(duration:0.5)) { travel = 1 }
        }
    }
    @ViewBuilder func count(_ font:Double) -> some View {
        let n = abs(days)
        let short = days == 0 ? "Today" : "\(n) day\(n == 1 ? "" : "s")" + (days < 0 ? " late" : "")
        let tiny = days == 0 ? "Today" : days < 0 ? "\(n)d late" : n >= 365 ? "\(n/365) yr" : n >= 70 ? "\(n/7) wk" : short
        let final = days < 0 ? "Late" : days == 0 ? "Today" : "\(n)d"
        ViewThatFits(in:.horizontal) {
            Text(job?.due.countdown(model.today) ?? "").fixedSize()
            Text(job?.due.countdown(model.today) ?? "").font(.system(size:max(10,font*0.85),weight:.bold,design:.rounded)).fixedSize()
            Text(short).fixedSize()
            Text(short).font(.system(size:max(10,font*0.78),weight:.bold,design:.rounded)).fixedSize()
            Text(tiny).font(.system(size:10,weight:.bold)).fontWidth(.condensed).fixedSize()
            Text(tiny).font(.system(size:10,weight:.bold)).fontWidth(.compressed).tracking(-0.35).fixedSize()
            Text(final).font(.system(size:10,weight:.bold)).fontWidth(.compressed)
        }.font(.system(size:font,weight:.bold,design:.rounded)).monospacedDigit()
            .foregroundStyle(days <= 3 ? Color(0xffca89) : Color.linen)
    }
    func owedAmount(_ font:Double, amountOnly:Bool = false) -> some View {
        let sum = Amount.text(model.book.unpaid)
        let label = amountOnly ? sum : message
        return ViewThatFits(in:.horizontal) {
            Text(label).fixedSize()
            Text(label).fontWidth(.condensed).fixedSize()
            Text(label).font(.system(size:max(10,font*0.82),weight:.bold)).fontWidth(.condensed).fixedSize()
            Text(label).font(.system(size:10,weight:.bold)).fontWidth(.compressed).fixedSize()
            Text(sum).font(.system(size:10,weight:.bold)).fontWidth(.compressed).fixedSize()
            Text(Amount.shortTotal(model.book.unpaid)).font(.system(size:10,weight:.bold)).fontWidth(.compressed)
        }.font(.system(size:font,weight:.bold,design:.rounded)).foregroundStyle(Color.brass)
    }
    @ViewBuilder func face(_ w:Double,_ h:Double) -> some View {
        let wide = w > h*1.7
        let small = h < 37
        let art = TileArt(hasDebt:hasDebt,job:job,travel:reduce ? 1 : travel)
        if wide {
            let picture = min(h*1.01,w*0.36)
            HStack(spacing:h*0.06) {
                art.frame(width:picture,height:h-max(6,h*0.13))
                VStack(alignment:.leading,spacing:h>52 ? 1 : 0) {
                    if let job {
                        HStack(spacing:3) {
                            if days <= 3 && h >= 40 && h < 85 && job.client.count < 9 { Image(systemName:"exclamationmark.triangle.fill").foregroundStyle(Color.brass) }
                            ClientName(job.client).font(.system(size:max(10,h*0.225),weight:.semibold,design:.serif))
                            if h >= 58 && job.client.count <= 6 { Text("· \(job.stage.name)").font(.system(size:max(10,h*0.16))) }
                        }
                        count(max(11,h*0.315))
                        if h >= 58 {
                            let owed = hasDebt ? Amount.text(model.book.unpaid)+" total owed" : "No balance"
                            ViewThatFits(in:.horizontal) {
                                Text("\(job.due.short)  ·  \(owed)").fixedSize()
                                Text("\(job.due.short)  ·  \(owed)").fontWidth(.condensed).fixedSize()
                                Text(owed).fixedSize()
                                Text(model.book.owedLabel ?? "No balance").fixedSize()
                                Text("\(job.due.short) · Balance due")
                            }.font(.system(size:max(10,h*0.149),weight:.medium))
                        }
                    } else {
                        if h >= 46 { Text("Commissions").font(.system(size:max(10,h*0.21),weight:.bold,design:.serif)) }
                        if hasDebt {
                            owedAmount(max(11,h*0.29))
                        } else {
                            Text(message).font(.system(size:max(11,min(16,h*0.27)),weight:.semibold)).foregroundStyle(Color.brass)
                        }
                    }
                }.frame(maxWidth:.infinity,alignment:.leading)
            }.padding(.leading,max(4,h*0.085)).padding(.trailing,max(4,h*0.065))
        } else if let job {
            if h >= 47 {
                VStack(spacing:0) {
                    art.frame(width:min(w-8,h*0.84),height:h*0.46)
                    ClientName(job.client).font(.system(size:max(10,h*0.18),weight:.bold,design:.serif))
                    count(max(13,h*0.235))
                }.padding(.horizontal,4)
            } else {
                VStack(spacing:0) {
                    ClientName(job.client)
                        .font(.system(size:max(10,h*0.34),weight:.bold,design:.rounded))
                        .frame(maxWidth:.infinity)
                    HStack(spacing:h < 28 ? 0.5 : 1) {
                        count(max(11,h*0.39))
                        if hasDebt { BalanceCoin(diameter:h < 28 ? 7.5 : 11) }
                    }
                }.padding(.horizontal,h < 28 ? 1.25 : 2.5)
            }
        } else if hasDebt {
            VStack(spacing:0) {
                if h >= 47 {
                    art.frame(width:min(w-8,h*0.84),height:h*0.49)
                } else {
                    HStack(spacing:1) {
                        BalanceCoin(diameter:h < 28 ? 9 : 11)
                        Text("Owed").font(.system(size:10,weight:.bold)).fontWidth(.compressed)
                    }
                }
                owedAmount(max(11,h*0.235), amountOnly:h < 47)
            }.padding(.horizontal,h < 28 ? 1.5 : 3)
        } else {
            VStack(spacing:0) {
                art.frame(width:min(w-4,h*0.84),height:h*0.54)
                Text(small ? (model.phase == .failed ? "Error" : model.phase == .loading ? "Wait" : model.book.jobs.isEmpty ? "Add" : "Done") : message)
                    .font(.system(size:max(10,min(14,h*0.22)),weight:.semibold)).minimumScaleFactor(0.92)
            }.padding(.horizontal,3)
        }
    }
    var body: some View {
        let w=c.size.width, h=c.size.height
        let shape = RoundedRectangle(cornerRadius:min(w,h)*0.17)
        ZStack {
            StudioWall().clipShape(shape)
            if job != nil && days <= 0 { shape.fill(Color(0x842c1b).opacity(0.91)) }
            shape.fill(.white.opacity(c.isPressed ? 0.22 : c.isHovered ? 0.11 : 0))
            face(w,h)
            shape.strokeBorder(c.isPopupOpen ? Color.brass : c.isHovered ? Color.linen : Color.brass.opacity(0.44),lineWidth:c.isPopupOpen ? 2 : 1)
        }.frame(width:w,height:h).foregroundStyle(Color.linen).lineLimit(1)
            .scaleEffect(c.isPressed ? 0.96 : 1)
            .tileValue(voice)
            .onChange(of:c.isHovered) { _,over in if over && !c.isPopupOpen { slide() } }
            .onChange(of:c.isPopupOpen) { _,open in if !open { slide() } }
            .onChange(of:job) { _,_ in slide() }
            .onChange(of:model.today) { _,_ in slide() }
            .onChange(of:c.dockVisible) { _,visible in if visible { model.refresh() } }
    }
}

struct TileRoot: View {
    let c: TileContext
    var body: some View {
        CommissionsTile(c:c,model:c.isPreview ? Studio(state:c.previewState,example:c.previewExample) : Studio.shared)
    }
}
struct PopupRoot: View {
    let c: PopupContext
    var body: some View {
        CommissionsPopup(model:c.isPreview ? Studio(state:c.previewState,example:c.previewExample) : Studio.shared)
    }
}
