import DockMagicKit
import SwiftUI

struct EarLadder: DockWidget {
    let id = "ear-ladder"
    let name = "Ear Ladder"
    let symbol = "music.note"
    var handlesGlyphTier:Bool {true}
    var tileWidth:TileWidth {.extraWide}
    var tileChrome:TileChrome {.fullBleed}
    var popupSizing:PopupSizing {
        let s = CGSize(width:568,height:476)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates:[PreviewState] {[.empty,.loading,.failed]}
    var previewExamples:[String] {["All intervals","Unlocked","Mix-ups"]}
    func tile(_ c:TileContext)->some View { Face(c:c) }
    func popup(_ c:PopupContext)->some View { Room(c:c) }
}
func samplePractice(_ example:String?)->Practice {
    if example == "Unlocked" {return Practice(level:8,round:Round(root:60,gap:7,mode:.up,guess:7),unlocked:1)}
    return Practice(level:example == "All intervals" ? 12:7,window:[true,false,true,true,false,true],misses:["7/5":3,"4/3":1],round:Round(root:60,gap:7,mode:.up,guess:5))
}
func status(_ preview:Bool,_ state:PreviewState?,_ model:String)->String {
    preview ? (state == .failed ? "Read error" : state == .loading ? "Loading":"") : model
}
struct Face:View {
    let c:TileContext
    @ObservedObject var m = Tutor.shared
    var body:some View {
        let s = status(c.isPreview,c.previewState,m.state)
        let n = s.isEmpty ? (c.isPreview ? (c.previewState == .empty ? 3:samplePractice(c.previewExample).level):m.p.level):0
        let h = c.size.height, w = c.size.width
        let tiny = w<42 && h<31 && n>0
        let narrow = w<42 && h<31
        let wide = w>h*1.65 || narrow
        let mini = h<34
        let sideCompact = c.edge != .bottom && c.tier == .compact && !wide
        // Let the compact stair take only the space left by the measured label.
        let stairHeight: CGFloat? = sideCompact ? nil : (tiny ? h-6:wide ? h-4:h-(mini ? 13:h<52 ? 16:23))
        let b = c.isPreview ? nil:m.beam
        let shape = RoundedRectangle(cornerRadius:min(14,h*0.21))
        let label = s.isEmpty ? "\(n) intervals":s
        AnyLayout(wide ? AnyLayout(HStackLayout(spacing:0)):AnyLayout(VStackLayout(spacing:0))) {
            Group {
                if let b {
                    DMAnimation(c,fps:30){_ in Stair(level:n,beam:b,elapsed:Date().timeIntervalSince(b.start),small:c.tier != .full)}
                } else { Stair(level:n,beam:c.previewExample == "All intervals" ? Beam(mode:.together,gap:7):nil,elapsed:0.3,unlocked:c.isPreview ? samplePractice(c.previewExample).unlocked:m.p.unlocked,small:c.tier != .full) }
            }.frame(width:tiny ? 13:narrow ? 14:wide ? min(h,w*0.40):w-4,height:stairHeight)
            VStack(spacing:0) {
                if wide && h>=39 {Text("Ear Ladder").font(.system(size:min(16,h*0.21),weight:.bold,design:.serif)).foregroundStyle(gold)}
                if n>0 {
                    if tiny {
                        Text("\(n)").font(.system(size:n < 10 ? 16:14,weight:.bold))
                    } else if wide && h>=54 {
                        Text("\(n)").font(.system(size:h*0.36,weight:.bold))
                        Text("intervals unlocked").font(.system(size:min(13,h*0.18),weight:.medium))
                    } else {
                        (Text("\(n) ").font(.system(size:h>=52 ? 17:mini ? 11:13,weight:.bold)) + Text(w<60 ? "open":"intervals").font(.system(size:h>=52 && w>76 ? 12:10,weight:.medium)))
                    }
                } else {Text(w<45 ? (s=="Loading" ? "Wait":"Error"):s).font(.system(size:wide && h>50 ? 14:10,weight:.medium))}
            }.frame(maxWidth:.infinity).lineLimit(1).minimumScaleFactor(0.85).padding(.horizontal,narrow ? 0:wide ? 4:1)
                .layoutPriority(sideCompact ? 1:0)
        }
        .padding(.vertical,sideCompact ? 3:0)
        .padding(.horizontal,tiny ? 2.5:0)
        .foregroundStyle(.white).frame(width:w,height:h)
        .background(shape.fill(LinearGradient(colors:[c.isPressed ? .indigo:c.isHovered ? slate:night, c.isPopupOpen ? .indigo:slate],startPoint:.topLeading,endPoint:.bottomTrailing)))
        .overlay(shape.strokeBorder(c.isPopupOpen ? sea:gold.opacity(c.isHovered ? 1:0.55),lineWidth:c.isPressed ? 2:0.8))
        .tileValue(label)
    }
}
struct Jewel:ButtonStyle {
    var on = false
    var tint = sea
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration:Configuration)->some View {
        let shape = RoundedRectangle(cornerRadius:8)
        configuration.label.font(.system(size:13,weight:.semibold))
            .frame(maxWidth:.infinity,minHeight:30)
            .foregroundStyle(on ? night:.white)
            .background(shape.fill(LinearGradient(colors:on ? [tint,tint.opacity(0.75)]:[slate,night],startPoint:.topLeading,endPoint:.bottomTrailing)))
            .overlay(shape.strokeBorder(on ? tint:gold.opacity(0.42)))
            .opacity(configuration.isPressed ? 0.6:enabled || on ? 1:0.65)
            .contentShape(shape)
    }
}
struct Room:View {
    let c:PopupContext
    @ObservedObject var m = Tutor.shared
    @State var mode = Direction.up
    @State var history = false
    var p:Practice {c.isPreview ? (c.previewState == .empty ? Practice():samplePractice(c.previewExample)):m.p}
    var body:some View {
        let s = status(c.isPreview,c.previewState,m.state)
        let b = c.isPreview ? nil:m.beam
        let show = history || c.previewExample == "Mix-ups"
        VStack(spacing:14){
            HStack {
                Image(systemName:"music.note").foregroundStyle(gold)
                Text("Ear Ladder").font(.system(size:26,weight:.bold,design:.serif))
                Spacer()
                if s.isEmpty {
                    Text("\(p.level) intervals unlocked").foregroundStyle(gold)
                    Button(show ? "Practice":"Mix-ups"){history.toggle()}.buttonStyle(Jewel(on:show)).frame(width:84)
                }
            }
            HStack(spacing:20){
                VStack(spacing:12){
                    ZStack {
                        let arch = UnevenRoundedRectangle(topLeadingRadius:102,bottomLeadingRadius:12,bottomTrailingRadius:12,topTrailingRadius:102)
                        arch.fill(RadialGradient(colors:[slate,.indigo.opacity(0.38),night],center:.center,startRadius:10,endRadius:170))
                        arch.strokeBorder(gold.opacity(0.8),lineWidth:2)
                        arch.inset(by:6).stroke(gold.opacity(0.4))
                        Group {
                            if let b {
                                DMAnimation(c,fps:30){_ in Stair(level:p.level,beam:b,elapsed:Date().timeIntervalSince(b.start))}
                            } else { Stair(level:s.isEmpty ? p.level:0,beam:c.previewExample == "All intervals" ? Beam(mode:.up,gap:7):nil,elapsed:0.85,unlocked:p.unlocked) }
                        }.padding(.horizontal,14).padding(.top,38).padding(.bottom,10)
                    }
                    if s.isEmpty {
                        HStack(spacing:5){
                            ForEach(0..<10,id:\.self){i in
                                Image(systemName:i>=p.window.count ? "circle":p.window[i] ? "checkmark.circle.fill":"xmark.circle.fill")
                                    .foregroundStyle(i>=p.window.count ? .white.opacity(0.5):p.window[i] ? sea:.orange)
                            }
                        }
                        Text(p.level==12 ? "All intervals unlocked":"8 of 10 unlocks \(names[order[p.level]].lowercased())").font(.system(size:12)).foregroundStyle(gold)
                    }
                }.frame(width:210)
                VStack(spacing:10){
                    if !s.isEmpty {
                        Text(s).font(.title2)
                        if s != "Loading" {
                            Text(s == "Read error" ? "Your saved practice could not be opened.":"Your progress is still here. Try saving again.")
                            Button("Retry"){if s=="Read error"{m.load()}else{m.save()}}.buttonStyle(Jewel(on:true)).disabled(m.saving)
                        }
                    } else if show {
                        Text("Heard   →   Guessed").font(.headline).foregroundStyle(gold)
                        if p.pairs.isEmpty {Text("No mix-ups yet. Missed intervals will appear here.")}
                        else {
                            ScrollView {
                                ForEach(Array(p.pairs.enumerated()),id:\.offset){ _,a in
                                    HStack {Text(names[a.0]);Image(systemName:"arrow.right");Text(names[a.1]);Spacer();Text("×\(a.2)").foregroundStyle(gold)}
                                        .padding(8).background(slate.opacity(0.6),in:RoundedRectangle(cornerRadius:8))
                                }
                            }
                        }
                    } else {exercise}
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
            }
        }.font(.system(size:13)).foregroundStyle(.white).padding(20)
        .frame(width:c.size.width,height:c.size.height)
        .background(LinearGradient(colors:[slate.opacity(0.85),night,night],startPoint:.topLeading,endPoint:.bottomTrailing))
        .onAppear{mode = p.round?.mode ?? .up}
    }
    var exercise:some View {
        let r = p.round
        let done = r?.guess != nil
        let busy = m.beam != nil || m.saving
        return VStack(spacing:9){
            HStack(spacing:6){
                ForEach(Direction.allCases,id:\.self){d in
                    Button(d.rawValue){mode=d}.buttonStyle(Jewel(on:mode==d,tint:gold))
                }
            }.disabled(busy || (r != nil && !done))
            HStack {
                Button(done ? "Play next":r == nil ? "Play notes":"Replay"){m.play(mode,new:done)}.buttonStyle(Jewel(on:true))
                if done,let r {
                    Button("Answer"){m.play(r.mode)}.buttonStyle(Jewel())
                    if r.guess != r.gap {Button("My guess"){m.play(r.mode,compare:r.guess)}.buttonStyle(Jewel())}
                }
            }.disabled(busy)
            Group {
                if m.silent {Text("Audio unavailable. Try playing again.")}
                else if let n = p.unlocked {Text("Unlocked: \(names[n])").bold()}
                else if let r,let guess = r.guess {
                    Text((guess == r.gap ? "Correct":"Answer") + " · " + names[r.gap] + " · \(r.gap) " + (r.gap == 1 ? "step":"steps"))
                } else {Text(r == nil ? "Play two notes, then name the interval.":"Which interval did you hear?")}
            }.foregroundStyle(gold).frame(height:24)
            ForEach(0..<6,id:\.self){row in
                HStack(spacing:8){
                    ForEach(1...2,id:\.self){col in
                        let i = row*2+col
                        let unlocked = p.available.contains(i)
                        Button {
                            m.p.answer(i)
                            m.save()
                        } label:{
                            HStack(spacing:4){
                                if !unlocked {Image(systemName:"lock.fill").font(.system(size:10))}
                                Text(names[i])
                            }
                        }.buttonStyle(Jewel(on:i == p.unlocked || (done && (i==r?.gap || i==r?.guess)),tint:i == p.unlocked ? gold:i==r?.gap ? sea:.orange))
                        .disabled(!unlocked || done || r == nil || busy || m.silent)
                    }
                }
            }
            Text("One step = one semitone").font(.system(size:12)).foregroundStyle(.white.opacity(0.74))
        }
    }
}
