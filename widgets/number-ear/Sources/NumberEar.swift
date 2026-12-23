import DockMagicKit
import SwiftUI

struct NumberEar: DockWidget {
    let id = "number-ear"
    let name = "Number Ear"
    let symbol = "ear"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let size = CGSize(width:434,height:554)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Receipt","Mix-ups","Phone numbers","Years","First steps","Add a voice"] }
    func tile(_ c: TileContext) -> some View { NumberEarTile(c:c) }
    func popup(_ c: PopupContext) -> some View { NumberEarPopup(c:c) }
}

extension Screen {
    var stateLabel: String {
        switch condition {
        case .loading: "Opening"
        case .failed: "Read error"
        case .missing: "Add voice"
        case .unsaved: "Save failed"
        case .ready: session == nil ? "Start" : "Listen"
        }
    }
    var bestText: String { record.best.map { "Best " + elapsedText($0) } ?? "No best yet" }
    var shortBest: String { record.best.map(elapsedText) ?? "No best" }
    var hasScore: Bool { condition == .ready && record.played }
    var tileTitle: String {
        if condition == .ready && (record.played || session != nil) { return lesson.short }
        return "Number Ear"
    }
}

struct NumberEarTile: View {
    let c: TileContext
    @ObservedObject private var model = Counter.shared
    var face: Screen { c.isPreview ? .example(c.previewState,c.previewExample) : model.screen }
    var wide: Bool { c.size.width > c.size.height * 1.8 }
    var short: Bool { c.tier == .glyph }
    var full: Bool { c.tier == .full }
    var h: CGFloat { c.size.height }
    var w: CGFloat { c.size.width }
    var streak: String {
        let n = face.record.streak
        if n > 999 && !wide { return "999+" }
        if n > 9999 { return "9999+" }
        return String(n)
    }
    var lastKey: String? {
        guard c.isPopupOpen, face.playable, let digit = face.session?.draft.last?.wholeNumberValue else { return nil }
        return String(digit)
    }
    var main: String {
        if let key = lastKey { return wide && full ? key : "Key " + key }
        if face.hasScore { return !wide && full ? "Streak " + streak : streak }
        if !wide && short {
            switch face.condition {
            case .failed, .unsaved: return "Retry"
            case .loading: return "Wait"
            case .missing: return "Voice"
            default: return face.session == nil ? "Start" : "Play"
            }
        }
        if wide && !face.hasScore { return "" }
        return face.stateLabel
    }
    var body: some View {
        let artW = wide ? min(w*0.49,h*1.42) : w
        let artH = wide || short ? h : (full ? h*0.63 : h*0.71)
        let edge = c.isPressed ? Color.paper : c.isPopupOpen ? Color.brass : c.isHovered ? Color(ink:0x9ce2bc) : Color(ink:0x886234)
        ZStack {
            RoundedRectangle(cornerRadius:h*0.16).fill(enamel(c.isPopupOpen ? [0x226d58,0x0a362b] : [0x153d35,0x081d19]))
            RoundedRectangle(cornerRadius:h*0.16).strokeBorder(edge,lineWidth:c.isPressed ? 3 : c.isPopupOpen ? 2 : 1)
            if wide {
                HStack(spacing:0) {
                    register(artW,artH)
                    VStack(alignment:.leading,spacing:full && face.hasScore ? h*0.035 : 0) {
                        label(face.tileTitle, size:max(10,h*0.2), tint:.brass)
                        if face.hasScore {
                            timeRow
                        } else {
                            label(face.stateLabel, size:h*0.25, tint:.paper)
                            if full { label(subtitle, size:h*0.2,tint:Color(ink:0xcce5d4)) }
                        }
                    }.frame(maxWidth:.infinity,alignment:.leading).padding(.trailing,4)
                }
            } else {
                VStack(spacing:0) {
                    if !short {
                        label(face.tileTitle,size:max(10,h*0.165),tint:.brass)
                            .frame(height:full ? h*0.18 : h*0.29,alignment:.bottom)
                    }
                    register(artW,artH)
                    if full {
                        label(face.hasScore ? face.bestText : subtitle, size:max(10,h*0.16), tint:.paper)
                            .frame(height:h*0.19,alignment:.top)
                    }
                }
            }
        }.frame(width:w,height:h)
        .brightness(c.isPressed ? -0.12 : c.isHovered ? 0.085 : 0)
        .tileValue(face.hasScore ? "\(face.lesson.title), streak \(face.record.streak), \(face.bestText)" : face.stateLabel)
    }
    private var timeRow: some View {
        let hasTime = face.record.best != nil
        return HStack(alignment: .firstTextBaseline, spacing: full ? h*0.05 : 2) {
            if !full && lastKey == nil {
                Image(systemName:"flame.fill")
                    .font(.system(size:max(10,h*0.30),weight:.bold))
                    .foregroundStyle(Color(ink:0xff9653))
                    .accessibilityHidden(true)
            }
            Text(face.shortBest)
                .font(.system(size:hasTime ? h*0.35 : max(10,h*0.25),weight:.bold,design:.rounded))
                .fontWidth(face.shortBest.count > 5 ? .condensed : .standard)
                .monospacedDigit().foregroundStyle(Color.paper)
                .lineLimit(1).minimumScaleFactor(0.72)
            if full && hasTime {
                Text("best").font(.system(size:max(10,h*0.17),weight:.semibold,design:.rounded))
                    .foregroundStyle(Color(ink:0xcce5d4)).fixedSize()
            }
        }.padding(.leading,1)
    }

    // The flag and its caption ride on the same stem inside the glass.
    private func captionedFlag(width:CGFloat,height:CGFloat) -> some View {
        let caption = lastKey == nil ? "streak" : "key"
        let digits = max(1,main.count)
        let plateWidth = width * (digits > 1 ? 0.30 : 0.27)
        let numeralSize = min(height*1.04, plateWidth * (digits > 2 ? 1.92 : 1.45) / CGFloat(digits))
        return HStack(spacing:width*0.025) {
            FlagPlate(title:main,width:plateWidth,height:height,font:numeralSize,compact:digits > 2)
            Text(caption)
                .font(.system(size:max(10,height*0.37),weight:.semibold))
                .fontWidth(width < 90 ? .compressed : .condensed).foregroundStyle(Color.brass)
                .lineLimit(1).minimumScaleFactor(0.9)
                .frame(width:width*0.355)
        }
    }
    var subtitle: String {
        switch face.condition {
        case .loading: "Practice"
        case .failed,.unsaved: "Open to retry"
        case .missing: "Open for help"
        case .ready: "Practice"
        }
    }
    func label(_ text:String,size:CGFloat,tint:Color) -> some View {
        Text(text).font(.system(size:max(10,size),weight:.bold,design:.rounded)).monospacedDigit()
            .fontWidth(!full && text.count > 7 ? .condensed : .standard)
            .foregroundStyle(tint).lineLimit(1).minimumScaleFactor(0.72).padding(.horizontal,wide ? 1 : 4)
    }

    func register(_ width:CGFloat,_ height:CGFloat) -> some View {
        let tiny = height < 40
        let slide = min(5.0, Double(height)*0.18)
        let frontH = max(3.0,Double(height)*0.125)
        let frontY = Double(height)*0.97 - slide*1.1 - frontH
        let lip = min(Double(height)*0.56,frontY-4)
        let plateH = CGFloat(lip) * (tiny ? 0.88 : 0.79)
        let plateW = width * (wide && lastKey == nil ? (main.count > 2 ? 0.70 : 0.50) : (short ? 0.82 : 0.77))
        let captioned = wide && full && (face.hasScore || lastKey != nil)
        let sideStreak = !wide && !full && face.hasScore && lastKey == nil
        let flameSpace = width * (main.count > 2 ? 0.22 : 0.28)
        let stemX = captioned ? -width*0.19 : (sideStreak ? -flameSpace/2 : 0)
        let event = "\(c.isHovered)-\(face.session?.draft ?? "")-\(main)"
        return ZStack(alignment:.topLeading) {
            Canvas { ctx,size in
                let a = Casting(ctx:ctx)
                let w = Double(size.width), h = Double(size.height)
                let rim = [0xffe1a0,0xbf8c4a,0x774125]
                let base = [0x488f78,0x0e463c,0x206152]
                a.line([(w*0.85,h*0.71),(w*0.94,h*0.71),(w*0.94,h*0.36)],0xd9a652,max(1.6,h*0.055))
                a.ball(w*0.94,h*0.33,min(w*0.05,h*0.08),[0xffd395,0xf85124,0x90230d])
                a.box(w*0.06,h*0.035,w*0.82,h*0.59,h*0.09,gold)
                if wide && !tiny {
                    a.box(w*0.2,h*0.012,w*0.54,h*0.13,h*0.065,gold)
                    a.box(w*0.09,h*0.05,w*0.76,h*0.51,h*0.04,base)
                }
                a.box(w*0.075,h*0.06,w*0.79,h*0.53,h*0.065,[0x04140f,0x173329])
                if wide && !tiny {
                    for x in [w*0.06,w*0.812] {
                        a.box(x,h*0.09,w*0.068,h*0.46,1,gold,true)
                        a.box(x+w*0.01,h*0.13,w*0.048,h*0.38,1,[0x0d2823,0x45836d,0x163d31],true)
                        a.ball(x+w*0.034,h*0.09,h*0.049,[0xffefaa,0xc48136,0x54240a])
                    }
                    if !captioned {
                        for x in [w*0.17,w*0.77] {
                            a.ball(x,h*0.30,h*0.026,[0xffe19c,0x9e5d1e])
                        }
                    }
                }
                a.box(w*0.053,lip,w*0.838,frontY-lip+1,h*0.06,base)
                a.box(w*0.04,lip,w*0.86,h*0.05,1,rim)
                let count = tiny ? 6 : 7
                let rows = tiny ? 1 : 2
                let pitch = (frontY - lip - h*0.05) / Double(rows)
                for row in 0..<rows {
                    for k in 0..<count {
                        let step = w*0.76/Double(count)
                        let x = w*0.087+Double(k)*step+Double(row)*step*0.20
                        let y = lip + h*0.05 + (Double(row)+0.10)*pitch
                        let r = pitch*0.71
                        a.box(x-step*0.04,y+r*0.14,step*0.84,r*1.15,r/2,[0x351a0b,0x0c211b])
                        a.box(x-step*0.034,y-r*0.05,step*0.828,r*1.16,r/2,gold)
                        a.box(x,y,step*0.76,r,r/2,k == count-1 ? cherry : ivory)
                    }
                }
                // Fixed feet and dark opening behind the brass drawer front.
                for x in [0.12,0.67] {
                    a.box(w*x,frontY,w*0.15,h*0.96-frontY,1.3,[0x432814,0xb57e38,0x361e10])
                }
                a.box(w*0.055,frontY,w*0.83,slide+frontH*0.6,1,[0x030c09,0x51331c,0x091c16])
                for x in [0.17,0.37,0.57,0.77] {
                    a.box(w*x,frontY,max(1,w*0.018),slide,0.5,[0x19150e,0xb37a41])
                }
            }
            SlidingDrawer(open:face.drawerOpen,travel:slide) {
                Canvas { ctx,size in
                    let a = Casting(ctx:ctx)
                    let w = Double(size.width)
                    a.box(w*0.028,frontY,w*0.89,frontH,frontH*0.25,gold)
                    a.box(w*0.06,frontY+frontH*0.22,w*0.82,frontH*0.56,1,[0x071a14,0x164e44])
                    for x in [w*0.32,w*0.62] {
                        a.ball(x,frontY+frontH*0.5,frontH*0.46,[0xffec98,0xcc883c,0x6b3316])
                    }
                    a.box(w*0.315,frontY+frontH*0.2,w*0.31,frontH*0.6,1,[0xffefab,0xd19a48,0x7c3f12])
                }
            }
            RisingFlag(travel:min(52,max(height*0.5,9)),rebound:min(2,height*0.05),trigger:event) {
                ZStack {
                    Rectangle().fill(enamel(gold,across:true)).frame(width:width*0.07,height:plateH*0.4)
                        .offset(x:stemX, y:plateH*0.49)
                    if wide && !face.hasScore && lastKey == nil {
                        HStack(spacing:width*0.03) {
                            ForEach(0..<3,id:\.self) { i in
                                FlagPlate(title:"",width:width*0.185,height:plateH*0.82,font:12)
                                    .overlay {
                                        if i == 1 {
                                            Image(systemName:"ear").font(.system(size:plateH*0.48,weight:.bold)).foregroundStyle(Color.darkInk)
                                        }
                                    }
                            }
                        }
                    } else if captioned {
                        captionedFlag(width:width,height:plateH)
                    } else if sideStreak {
                        HStack(spacing:0) {
                            FlagPlate(title:main,width:width*0.74-flameSpace,height:plateH,
                                      font:plateH*1.04,compact:main.count > 2)
                            Image(systemName:"flame.fill")
                                .resizable().scaledToFit()
                                .frame(width:flameSpace-width*0.04,height:plateH*0.90)
                                .foregroundStyle(Color(ink:0xff9653))
                                .padding(.leading,width*0.04)
                                .accessibilityHidden(true)
                        }
                    } else {
                        FlagPlate(title:main,width:plateW,height:plateH,font:wide && lastKey == nil ? plateH*1.04 : max(11,plateH*0.88),punch:face.condition == .failed || face.condition == .unsaved,compact:wide ? main.count > 2 : tiny || main.count > 8)
                    }
                }
            }
            .frame(width:width*0.84,height:CGFloat(lip)-height*0.01)
            .clipped().offset(x:width*0.05,y:height*0.01)
        }.frame(width:width,height:height)
    }
}
