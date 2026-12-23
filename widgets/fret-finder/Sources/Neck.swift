import SwiftUI

private let nickel: [Color] = [.black.opacity(0.8), .gray, .white, .white, Color(red:0.58,green:0.62,blue:0.66), .black.opacity(0.75)]
private let bronze = Color(red:0.82,green:0.47,blue:0.21)

struct NeckSlice: View {
    var body: some View {
        Canvas { ctx,size in
            let w = size.width
            let h = size.height
            let metal = max(1.5,h*0.13)
            for fraction in [0.32,0.68] {
                let x = w*fraction
                let rect = CGRect(x:x-metal/2,y:0,width:metal,height:h)
                ctx.fill(Path(rect),with:.linearGradient(Gradient(colors:nickel),startPoint:CGPoint(x:rect.minX,y:0),endPoint:CGPoint(x:rect.maxX,y:0)))
            }
            let r = h*0.18
            let dot = Path(ellipseIn:CGRect(x:w/2-r,y:h/2-r,width:r*2,height:r*2))
            ctx.fill(dot,with:.linearGradient(Gradient(colors:[.white,pearl,jade]),startPoint:CGPoint(x:w/2-r,y:h/2-r),endPoint:CGPoint(x:w/2+r,y:h/2+r)))
            let rows = h < 13 ? [0.16,0.84] : [0.09,0.25,0.75,0.92]
            for fraction in rows {
                let gauge = max(0.55,h*(0.025+fraction*0.035))
                let y = fraction*h
                let line = CGRect(x:0,y:y-gauge/2,width:w,height:gauge)
                ctx.fill(Path(line.offsetBy(dx:0,dy:gauge)),with:.color(.black.opacity(0.65)))
                ctx.fill(Path(line),with:.color(fraction < 0.5 ? pearl : gold))
            }
        }.background(rose)
    }
}

struct Rosewood: View {
    let four: Bool
    let occupied: Set<Int>
    var body: some View {
        Canvas { ctx,size in
            for k in 0..<170 {
                let y = Double(k)*1.1
                var p = Path()
                p.move(to:CGPoint(x:0,y:y))
                p.addCurve(to:CGPoint(x:588,y:y+sin(y)*4),
                           control1:CGPoint(x:180,y:y+cos(y/7)*8),
                           control2:CGPoint(x:310,y:y+sin(y/5)*6))
                ctx.stroke(p,with:.color((k%3 == 0 ? gold : .black).opacity(0.08+0.06*cos(y))),lineWidth:0.5+abs(sin(y)))
            }
            for n in [3,5,7,9,12] {
                let x = Double(n)*49 - 24.5
                for y in n == 12 ? (four ? [46.0,138.0] : [61.0,123.0]) : [92.0] {
                    let gap = Int((y * (four ? 4 : 6) / 184).rounded())
                    let lower = gap*12+n-1
                    if occupied.contains(lower) || occupied.contains(lower-12) { continue }
                    let dot = Path(ellipseIn:CGRect(x:x-6,y:y-6,width:12,height:12))
                    ctx.fill(dot,with:.linearGradient(Gradient(colors:[pearl,.white,jade.opacity(0.7),pearl]),startPoint:CGPoint(x:x-5,y:y-5),endPoint:CGPoint(x:x+6,y:y+6)))
                }
            }
            for n in 0...12 {
                let width = n == 0 ? 9.0 : 4.5
                let x = n == 0 ? 0 : Double(n)*49 - (n == 12 ? width : width/2)
                let bar = CGRect(x:x,y:0,width:width,height:184)
                let colors: [Color] = n == 0 ? [.brown,pearl,.white,pearl,pearl,.brown] : nickel
                ctx.fill(Path(bar.offsetBy(dx:2,dy:0)),with:.color(.black.opacity(0.36)))
                ctx.fill(Path(bar),with:.linearGradient(Gradient(colors:colors),startPoint:CGPoint(x:x,y:0),endPoint:CGPoint(x:x+width,y:0)))
            }
        }.background(rose).clipShape(RoundedRectangle(cornerRadius:5))
    }
}

extension Practice {
    var board: some View {
        VStack(spacing:0) {
            HStack(spacing:0) {
                Text("Open").frame(width:56)
                ForEach(1...12,id:\.self) { n in
                    Text(String(n)).frame(width:49).foregroundStyle([3,5,7,9,12].contains(n) ? gold : pearl)
                }
            }.font(.system(size:12,weight:.semibold)).frame(height:24)
            HStack(spacing:0) {
                VStack(spacing:0) {
                    ForEach(instrument.tuning.indices,id:\.self) { row in
                        let p = instrument.tuning[row]
                        let lit = mode == .reference && pattern.includes(p,root:root)
                        HStack(spacing:5) {
                            Text(String(row+1)).foregroundStyle(mode == .find && row == target/12 ? gold : pearl.opacity(0.75))
                            Text(notes[p]).bold().foregroundStyle(lit ? ink : pearl)
                                .frame(width:24,height:24).background(lit ? (p == root ? gold : jade) : Color.clear,in:Circle())
                        }.frame(width:56,height:rowHeight)
                    }
                }
                VStack(spacing:0) {
                    ForEach(instrument.tuning.indices,id:\.self) { row in
                        string(row)
                    }
                }.background(Rosewood(four:instrument.count == 48,occupied:occupied))
            }
        }.frame(width:644,height:208)
    }
    var occupied: Set<Int> {
        if mode == .map { return Set(0..<instrument.count) }
        if mode == .reference {
            return Set((0..<instrument.count).filter { pattern.includes(instrument.pitch($0) ?? 0,root:root) || focus == $0 })
        }
        var marked = Set<Int>()
        if mode == .name || chosen != nil { marked.insert(target) }
        if mode == .find, let chosen { marked.insert(chosen) }
        return marked
    }
    var rowHeight: Double { 184/Double(instrument.tuning.count) }
    func string(_ row:Int) -> some View {
        let lit = mode == .find && row == target/12
        let delta = (focus ?? -12)/12 == row ? vibration : 0
        let wound = instrument == .bass || (instrument == .guitar && row >= 3)
        let gauge = (instrument == .bass ? [1.9,2.5,3.2,4.0] :
                     instrument == .uke ? [1.1,1.4,1.8,1.25] : [0.85,1.1,1.45,2.1,2.75,3.45])[row]
        let wire = Path { path in
            let y = rowHeight/2
            path.move(to:CGPoint(x:0,y:y))
            path.addQuadCurve(to:CGPoint(x:588,y:y),control:CGPoint(x:294,y:y+2*delta))
        }
        return ZStack {
            if lit { wire.stroke(gold.opacity(0.45),lineWidth:gauge+3) }
            wire.stroke(wound ? bronze : .gray,lineWidth:gauge)
                .shadow(color:.black,radius:1,y:1.5)
            if wound {
                wire.stroke(ink.opacity(0.45),style:StrokeStyle(lineWidth:gauge,dash:[0.5,1]))
            }
            wire.stroke(lit ? gold : wound ? pearl : .white,lineWidth:max(0.65,gauge*0.31))
                .offset(y:-gauge*0.18)
            HStack(spacing:0) {
                ForEach(0..<12,id:\.self) { col in
                    let i = row*12+col
                    Button {
                        if mode == .find && chosen == nil { answer(i) }
                        else { animate(i) }
                    } label: {
                        marker(i).frame(width:49,height:rowHeight).contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityLabel("String \(row+1), fret \(col+1)")
                }
            }
        }.frame(width:588,height:rowHeight)
    }
    @ViewBuilder func marker(_ i:Int) -> some View {
        let note = instrument.pitch(i) ?? 0
        ZStack {
            Color.clear
            if mode == .map {
                let r = store.book.record(i)
                let shade = speed ? (r.mean <= 3 ? jade : r.mean <= 6 ? gold : coral) : (r.accuracy >= 0.9 ? jade : r.accuracy >= 0.6 ? gold : coral)
                let value = speed ? String(format:"%.1f",r.mean) : String(r.hits*100/max(1,r.attempts))
                Text(r.attempts == 0 ? "–" : value).font(.system(size:12,weight:.bold)).monospacedDigit()
                    .foregroundStyle(r.attempts == 0 ? pearl : ink).frame(width:38,height:22)
                    .background(r.attempts == 0 ? ink : shade,in:RoundedRectangle(cornerRadius:6))
            } else if mode == .reference && pattern.includes(note,root:root) {
                badge(notes[note],note == root ? gold : jade)
            } else if drill && i == target && (mode == .name || chosen != nil) {
                badge(chosen == nil ? "?" : notes[note],chosen == nil ? gold : jade).scaleEffect(pulse)
            } else if mode == .find && i == chosen {
                badge("×",coral)
            }
            if focus == i && !drill {
                RoundedRectangle(cornerRadius:8).stroke(pearl,lineWidth:2).frame(width:43,height:27)
            }
        }
    }
    func badge(_ text:String,_ color:Color) -> some View {
        Text(text).font(.system(size:14,weight:.bold)).foregroundStyle(ink)
            .frame(width:25,height:25).background(color,in:Circle()).shadow(color:.black.opacity(0.6),radius:2,y:1)
    }
}
