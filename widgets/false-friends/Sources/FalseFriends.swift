import DockMagicKit
import SwiftUI

struct FalseFriends:DockWidget {
    let id = "false-friends"
    let name = "False Friends"
    let symbol = "theatermasks.fill"
    var tileWidth:TileWidth { .extraWide }
    var tileChrome:TileChrome { .fullBleed }
    var handlesGlyphTier:Bool { true }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["Revealed"] }
    var popupSizing:PopupSizing {
        let s = CGSize(width:374,height:410)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c:TileContext)->some View { StageTile(c:c) }
    func popup(_ c:PopupContext)->some View { StagePopup(c:c) }
}
private let gold = Color(red:1,green:0.79,blue:0.43)
private let ivory = Color(red:1,green:0.94,blue:0.81)
private let wine = Color(red:0.23,green:0.035,blue:0.103)
private let rose = Color(red:1,green:0.43,blue:0.4)
private let velvet = LinearGradient(colors:[Color(red:0.49,green:0.07,blue:0.16),wine,Color(red:0.14,green:0.032,blue:0.09)],startPoint:.topLeading,endPoint:.bottomTrailing)

private struct Masks:View {
    var body:some View {
        Canvas { ctx,s in
            let r = min(s.width/100,s.height/74)
            ctx.translateBy(x:s.width/2,y:s.height/2)
            ctx.scaleBy(x:r,y:r)
            for happy in [false,true] {
                var g = ctx
                g.translateBy(x:happy ? -17:18,y:happy ? 4 : -5)
                g.rotate(by:.degrees(happy ? -16:17))
                var face = Path()
                face.move(to:.init(x:-25,y:-27))
                face.addQuadCurve(to:.init(x:25,y:-27),control:.init(x:0,y:-17))
                face.addCurve(to:.init(x:0,y:30),control1:.init(x:27,y:8),control2:.init(x:14,y:27))
                face.addCurve(to:.init(x:-25,y:-27),control1:.init(x:-14,y:27),control2:.init(x:-27,y:8))
                g.stroke(face,with:.color(wine),lineWidth:4)
                g.fill(face,with:.linearGradient(Gradient(colors:happy ? [ivory,gold]:[rose,.red]),startPoint:.init(x:-10,y:-22),endPoint:.init(x:10,y:28)))
                for x in [-11.0,11.0] {
                    var eye = g
                    eye.translateBy(x:x,y:-6)
                    eye.rotate(by:.degrees(x * (happy ? -1.6:1.6)))
                    eye.fill(Path(ellipseIn:CGRect(x:-7,y:-3.8,width:14,height:7.6)),with:.color(wine))
                }
                var mouth = Path()
                let y:CGFloat = happy ? 5:17
                mouth.move(to:.init(x:-14,y:y))
                mouth.addQuadCurve(to:.init(x:14,y:y),control:.init(x:0,y:happy ? 32 : -8))
                mouth.addQuadCurve(to:.init(x:-14,y:y),control:.init(x:0,y:happy ? 13 : 10))
                g.fill(mouth,with:.color(wine))
            }
        }.aspectRatio(100/74,contentMode:.fit).accessibilityHidden(true)
    }
}
private struct StageTile:View {
    let c:TileContext
    @ObservedObject var study = Study.shared
    var body:some View {
        let (j,p,d) = study.show(c.isPreview,c.previewState,c.previewExample)
        let word = j.today(d)
        let title = p == .loading ? "Loading" : p == .failed ? "Retry" : p == .unsaved ? "Unsaved" : word?.term ?? "Start"
        let h = c.size.height
        let side = c.edge != .bottom
        let tiny = c.tier == .glyph
        let full = c.tier == .full
        let stacked = side && full
        let long = title.count > 7
        let narrow = side && !full && (long || (tiny && title.count > 5))
        let size: CGFloat = min(36,h*(stacked ? 0.28:0.42))
        let font = Font.system(size:size,weight:.bold,design:long ? .default:.serif)
        let label = VStack(spacing:0){
            Text(title).font(font)
                .fontWidth(long ? Font.Width.condensed : Font.Width.standard)
                .minimumScaleFactor(0.42).lineLimit(1)
            if !tiny && !narrow {
                if let w = word,p == .ready {
                    Text(w.trap).strikethrough(true,color:rose).foregroundStyle(ivory)
                        .font(.system(size:max(11,min(19,h*0.19)),weight:.medium)).fontWidth(w.trap.count > 8 ? .condensed:.standard).minimumScaleFactor(0.65)
                } else if full {
                    Text("False Friends").font(.system(size:stacked ? 10:13,weight:.medium)).foregroundStyle(gold)
                }
            }
        }.frame(maxWidth:.infinity)
        let face = ZStack {
            velvet
            if stacked {
                VStack(spacing:0){ Masks().frame(height:h*0.30); label }.padding(.horizontal,5)
            } else if narrow {
                narrowTitle(title).padding(.horizontal,4)
            } else if tiny && side {
                label.padding(.horizontal,3)
            } else {
                HStack(spacing:1){
                    if !side && !tiny && (full || !long) { Masks().frame(width:min(c.size.width*0.36,h*1.15)) }
                    label
                }.padding(.horizontal,side ? 4:7)
            }
        }
        face.foregroundStyle(ivory).frame(width:c.size.width,height:h)
        .overlay(Color.white.opacity(c.isHovered ? 0.12:0))
        .clipShape(RoundedRectangle(cornerRadius:h*0.19))
        .overlay(RoundedRectangle(cornerRadius:h*0.19).strokeBorder(gold.opacity(c.isPopupOpen ? 1:0.55),lineWidth:c.isPopupOpen ? 2:0.8))
        .scaleEffect(c.isPressed ? 0.92:1)
        .tileValue(title + (word.map { ", not " + $0.trap } ?? ""))
        .onAppear { if !c.isPreview {study.refresh()} }
    }

    private func narrowTitle(_ title:String) -> some View {
        ViewThatFits {
            ForEach([13,12,11,10],id:\.self) { size in
                Text(title).font(.system(size:CGFloat(size),weight:.bold))
                    .fontWidth(.condensed).lineLimit(1).fixedSize()
            }
            if title == "embarazada" {
                Text("emba-\nrazada").font(.system(size:11,weight:.bold))
                    .fontWidth(.condensed).lineLimit(2).multilineTextAlignment(.center).fixedSize()
            }
            Masks().frame(height:c.size.height * 0.8)
        }
    }
}

private struct Turn:AnimatableModifier {
    var angle:Double
    let back:Bool
    var animatableData:Double {
        get { angle }
        set { angle = newValue }
    }
    func body(content:Content)->some View {
        content.opacity((angle >= 90) == back ? 1:0)
            .rotation3DEffect(.degrees(angle - (back ? 180:0)),axis:(0,1,0),perspective:0.45)
    }
}

private struct StagePopup:View {
    let c:PopupContext
    @ObservedObject var study = Study.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    func select(_ lang:String){
        study.journal.language = lang
        study.refresh()
        study.save()
    }
    var body:some View {
        let (j,p,d) = study.show(c.isPreview,c.previewState,c.previewExample)
        VStack(spacing:14){
            HStack {
                Masks().frame(width:48)
                Text("False Friends").font(.system(size:23,weight:.bold,design:.serif))
                Spacer()
                if let lang = j.language {
                    Menu(lang){
                        ForEach(Word.languages,id:\.self){ l in Button(l){ select(l) } }
                    }.frame(width:104).disabled(p != .ready)
                }
            }.frame(height:38)
            if p == .ready,let w = j.today(d) {
                let answer = j.records?[w.term]?.answer
                let angle:Double = answer == nil ? 0:180
                ZStack {
                    front(w,d).modifier(Turn(angle:angle,back:false)).allowsHitTesting(answer == nil)
                    reverse(w,answer,j).modifier(Turn(angle:angle,back:true)).allowsHitTesting(answer != nil)
                }.id(w.term + String(d))
                .animation(reduce ? nil:.easeInOut(duration:0.46),value:answer)
            } else if p == .ready {
                VStack(spacing:10) {
                    Masks().frame(height:68)
                    Text("Choose a language").font(.title2.bold())
                    Text("One deceptive word a day.").foregroundStyle(gold)
                    ForEach(Word.languages,id:\.self){ l in
                        option(l){select(l)}
                    }
                }.frame(maxHeight:.infinity)
            } else {
                Spacer()
                Masks().frame(height:82)
                if p == .loading {
                    Text("Opening your word cards…")
                } else {
                    Text(p == .failed ? "Couldn’t open your cards." : "Changes haven’t been saved.")
                    Button("Try again"){ if p == .failed { study.load() } else { study.save() } }
                }
                Spacer()
            }
        }.padding(16).frame(width:c.size.width,height:c.size.height)
        .foregroundStyle(ivory).background(velvet)
        .onAppear { if !c.isPreview { study.refresh() } }
    }
    func option(_ title:String,action:@escaping ()->Void)->some View {
        Button(action:action){
            HStack {
                Text(title).font(.system(size:15,weight:.semibold))
                Spacer()
                Image(systemName:"chevron.right").font(.caption.bold())
            }.padding(.horizontal,14).frame(height:38).foregroundStyle(ivory)
            .background(wine,in:RoundedRectangle(cornerRadius:9))
            .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(gold.opacity(0.45)))
        }.buttonStyle(.plain)
    }
    func front(_ w:Word,_ day:Int)->some View {
        VStack(spacing:9){
            Text("✦   WORD OF THE DAY   ✦").font(.caption.bold()).tracking(1.6)
            Text(w.term).font(.system(size:37,weight:.bold,design:.serif)).lineLimit(1).minimumScaleFactor(0.7)
            Text(w.trap).strikethrough(true,color:.red).font(.title3)
            Spacer()
            Text("What does it mean?").font(.headline)
            ForEach(w.choices,id:\.self){ choice in
                option(choice){
                    study.refresh()
                    guard study.day == day,study.phase == .ready else {return}
                    study.journal.guess(w,choice,day)
                    study.save()
                }
            }
        }.card()
    }
    func reverse(_ w:Word,_ answer:String?,_ j:Journal)->some View {
        VStack(spacing:9) {
            Text(answer == w.truth ? "✓  Correct" : "“\(answer ?? "")” · Review in two days").font(.callout.bold())
            Text(w.term).font(.system(size:29,weight:.bold,design:.serif))
            Text(w.truth).font(.title2.bold()).foregroundStyle(wine)
            Divider().overlay(wine.opacity(0.35))
            Text(w.example).font(.system(size:17,weight:.semibold,design:.serif))
            Text(w.translation).font(.callout)
            Spacer()
            HStack {
                Text("Your sentence").bold()
                Spacer()
                Text("\(j.notes?[w.term]?.count ?? 0)/240")
            }.font(.caption)
            TextField("",text:Binding(get:{study.journal.notes?[w.term] ?? ""},set:{ value in
                study.journal.notes?[w.term] = Journal.limit(value)
                study.save()
            }),prompt:Text("Write an example…"),axis:.vertical)
            .environment(\.colorScheme,.light).foregroundColor(wine).tint(wine).lineLimit(3...3).textFieldStyle(.plain).padding(9).background(.white.opacity(0.75),in:RoundedRectangle(cornerRadius:8))
        }.card()
    }
}
private extension View {
    func card()->some View {
        padding(17).frame(maxWidth:.infinity,maxHeight:.infinity)
            .foregroundStyle(wine).background(ivory,in:RoundedRectangle(cornerRadius:15))
            .overlay(RoundedRectangle(cornerRadius:11).inset(by:5).strokeBorder(wine.opacity(0.35)))
    }
}
