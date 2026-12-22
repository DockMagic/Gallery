import DockMagicKit
import SwiftUI

struct TidePoolTap: DockWidget {
    let id="tide-pool-tap"
    let name="Tide Pool Tap"
    let symbol="water.waves"
    var handlesGlyphTier:Bool { true }
    var tileWidth:TileWidth { .wide }
    var tileChrome:TileChrome { .fullBleed }
    var popupSizing:PopupSizing {
        let s=CGSize(width:424,height:416)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates:[PreviewState] { [.empty,.loading] }
    var previewExamples:[String] { ["Playing","Wave","Finished"] }
    func tile(_ c:TileContext)->some View { PoolTile(c:c) }
    func popup(_ c:PopupContext)->some View { PoolPopup(c:c) }
}
let ink=poolColor(0x522e29)
let sand=poolColor(0xffe5b3)
func rounded(_ size:Double)->Font { .system(size:size,weight:.heavy,design:.rounded) }

struct PoolTile:View {
    let c:TileContext
    @ObservedObject var record=PoolModel.shared.record
    var body:some View {
        let w=c.size.width,h=c.size.height
        let best=c.isPreview ? (c.previewState == .empty || c.previewState == .loading ? 0:24):record.value
        let label=h>=37 && w>=53
        let art=min(w*(w<42 ? 0.45:0.52),h*1.2)
        HStack(spacing:0){
            Canvas { g,size in
                g.translateBy(x:size.width/2,y:size.height/2+art*0.125)
                g.scaleBy(x:art/104,y:art/104)
                var clay=Clay(g:g)
                clay.g.translateBy(x:0,y:c.isHovered ? -15:-11)
                clay.crab()
                Clay(g:g).rock(0)
            }.frame(width:art)
            VStack(spacing:-2){
                if label { Text("Best").font(rounded(max(10,min(w*0.112,h*0.24)))) }
                Text(String(best)).font(rounded(max(11,min(w*0.246,h*(label ? 0.44:0.53))))).monospacedDigit()
            }.foregroundStyle(ink).frame(maxWidth:.infinity)
        }
        .padding(.horizontal,3)
        .frame(width:w,height:h)
        .background(RoundedRectangle(cornerRadius:h*0.27).inset(by:1).fill(c.isPopupOpen ? poolColor(0x92e5cc):c.isHovered ? poolColor(0xfff2ce):sand))
        .scaleEffect(c.isPressed ? 0.9:1)
        .tileValue("Best score \(best)")
    }
}

struct Board:View {
    let r:Round
    let reduced:Bool
    let tap:(Int)->Void
    func point(_ i:Int)->CGPoint {
        CGPoint(x:72+116*(i%3)+(i/3==1 ? 16:0),y:67+86*(i/3))
    }
    var body:some View {
        ZStack(alignment:.topLeading){
            Canvas { g,_ in
                Clay(g:g).pool(r.elapsed)
                for i in 0..<9 {
                    let p=point(i)
                    var a=Clay(g:g)
                    a.g.translateBy(x:p.x,y:p.y)
                    a.shadow()
                    let k=r.kind(i)
                    if let hit=r.hits[i] {
                        let dt=r.elapsed-hit
                        if dt<0.38 {
                            let text=Text(k>0 ? "+1":"−1").font(rounded(22)).foregroundColor(k>0 ? .white:poolColor(0x541938))
                            let y = -30.0 - (reduced ? 0:dt*23)
                            a.g.fill(Path(roundedRect:CGRect(x:-23,y:y-14,width:46,height:28),cornerRadius:13),with:.color(k>0 ? poolColor(0x0f685f):sand))
                            a.g.draw(text,at:CGPoint(x:0,y:y))
                        }
                    } else if k != 0 {
                        let rise=r.active && !reduced ? min(1,r.age/0.17,(r.span-r.age)/0.17):1
                        let wiggle=r.active && !reduced ? sin(r.age*18)*0.21*exp(-r.age*3):0
                        var b=a
                        b.g.clip(to:Path(CGRect(x:-54,y:-61,width:108,height:62)))
                        b.g.translateBy(x:0,y:44-55*rise)
                        b.g.rotate(by:.radians(wiggle))
                        b.g.scaleBy(x:0.65+0.35*rise,y:1)
                        if k>0 { b.crab() } else { b.urchin() }
                    }
                    a.rock(i+i/3)
                }
                if r.active && r.wave { Clay(g:g).foam(reduced ? 0.5:(r.cycle-5.2)/0.8) }
            }
            forEachTarget
        }.frame(width:392,height:282)
        .clipShape(RoundedRectangle(cornerRadius:25))
        .overlay(RoundedRectangle(cornerRadius:25).strokeBorder(poolColor(0x744521).opacity(0.18),lineWidth:3))
    }
    var forEachTarget:some View {
        ForEach(0..<9,id:\.self){ i in
            if r.active && r.kind(i) != 0 && r.hits[i]==nil {
                Button { tap(i) } label:{
                    Color.clear.frame(width:104,height:72).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityLabel(r.kind(i)>0 ? "Crab":"Sea urchin")
                .position(x:point(i).x,y:point(i).y-19)
            }
        }
    }
}

struct PoolPopup:View {
    let c:PopupContext
    @ObservedObject var model=PoolModel.shared
    @Environment(\.accessibilityReduceMotion) var reduced
    @State var last:Date?
    var sample:Round {
        if !c.isPreview {return model.round}
        var r=Round(best:c.previewState == .empty || c.previewState == .loading ? 0:24)
        if let example=c.previewExample {
            r.started=true
            r.layouts=Array(repeating:[0,7,5],count:20)
            r.elapsed=example=="Wave" ? 11.6:example=="Playing" ? 14.1:30
            if example=="Playing" {r.hits[7]=14.0}
            r.score=example=="Finished" ? 21:12
        }
        return r
    }
    func tick(){
        let now=Date()
        defer {last=now}
        guard let last,model.round.active else{return}
        let old=Int(model.round.elapsed)
        model.round.advance(now.timeIntervalSince(last))
        if !model.round.active {model.round.finishIfNeeded()}
        if old != Int(model.round.elapsed) {model.save()}
    }
    var body:some View {
        let r=sample
        let loading=c.isPreview ? c.previewState == .loading:!model.ready
        let failed = !c.isPreview && model.error
        VStack(spacing:10){
            HStack(spacing:6){
                if r.active {
                    Text("Score \(r.score)").font(rounded(23))
                    Spacer()
                    Image(systemName:"timer")
                    Text("\(Int(ceil(30-r.elapsed)))s").font(rounded(20))
                } else {
                    Text("Tide Pool Tap").font(rounded(24))
                }
                Spacer()
                Image(systemName:"trophy.fill").foregroundStyle(poolColor(0xb4631e))
                Text("Best \(r.best)").font(rounded(16))
            }.frame(width:380,height:34)
            Board(r:r,reduced:reduced){ i in
                let index=model.round.index
                tick()
                if model.round.active && index==model.round.index {
                    model.round.tap(i)
                    model.save()
                }
            }
            HStack(spacing:8){
                VStack(alignment:.leading,spacing:2){
                    Text(r.started && !r.active ? "Time’s up!  Score \(r.score)": "Tap crabs • Avoid urchins").font(rounded(16))
                    Text(failed ? "Couldn’t save or load score":r.active && r.wave ? "Wave! Watch the rocks": "Crab +1    Urchin −1    •    30 seconds").font(.system(size:13,weight:.semibold,design:.rounded))
                }
                Spacer()
                if !r.active {
                    Button {
                        if failed && loading {model.load()}
                        else { last=Date();model.round.start();model.save() }
                    } label:{
                        Text(loading ? (failed ? "Retry":"Loading"):r.started ? "Play again":"Start")
                            .font(rounded(17)).foregroundStyle(.white)
                            .frame(width:116,height:42)
                            .background(Capsule().fill(poolColor(0xc44228).gradient).shadow(color:poolColor(0x873421),radius:0,y:3))
                    }.buttonStyle(.plain).disabled(loading && !failed)
                }
            }.frame(width:380,height:48)
        }.monospacedDigit().foregroundStyle(ink)
        .frame(width:424,height:416).background(sand)
        .background {
            if r.active && !c.isPreview {
                if reduced {
                    TimelineView(.periodic(from:.now,by:1)){ context in
                        Color.clear.onChange(of:context.date){_,_ in tick()}
                    }
                } else {
                    DMAnimation(c,fps:20){ seconds in
                        Color.clear.onChange(of:seconds){_,_ in tick()}
                    }
                }
            }
        }.onAppear { last=Date() }
        .onDisappear { if !c.isPreview && model.round.active {model.save()};last=nil }
    }
}
