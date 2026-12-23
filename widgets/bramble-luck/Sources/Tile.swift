import SwiftUI
import DockMagicKit

struct BrambleTile: View {
    let c: TileContext
    @ObservedObject var model: Orchard
    @Environment(\.accessibilityReduceMotion) var reduce
    var table: Table { c.isPreview ? Table.example(c.previewState,c.previewExample) : model.table }
    var w: Double { c.size.width }
    var h: Double { c.size.height }
    var body: some View {
        let state = table
        let g = state.game
        let frame = RoundedRectangle(cornerRadius:min(15,h*0.18))
        ZStack {
            Paper(tint:c.isPressed ? Color(ink:0xdca663) : c.isHovered ? Color(ink:0xffde91) : .paper)
            if c.edge == .bottom { wide(state) }
            else { side(state) }
            frame.strokeBorder(c.isPopupOpen ? Color.mulberry : c.isPressed ? Color.pine : Color.brass,
                               lineWidth:c.isPopupOpen || c.isHovered || c.isPressed ? 2.4 : 1)
            if c.isPopupOpen && h >= 50 { frame.inset(by:3).strokeBorder(Color.brass,lineWidth:0.8) }
        }
        .clipShape(frame)
        .frame(width:w,height:h)
        .foregroundColor(.pine)
        .tileValue(g.empty ? state.caption : "Jar \(g.jar), best \(g.record.map(String.init) ?? "not set"), apron \(g.apron). \(headline(state))")
        .onAppear { model.reduceMotion = reduce }
        .onChange(of:reduce) { _,v in model.reduceMotion = v }
    }

    func headline(_ t:Table) -> String {
        if t.phase != .ready { return t.caption }
        if t.game.ended { return "Final" }
        if t.game.warning { return "1 cloud" }
        if case .rain = t.game.recent { return "Rained" }
        return t.game.empty ? "Bramble Luck" : "Apron \(t.game.apron)"
    }
    // The cloud on the jar keeps the warning visible when only one line fits.
    func pickCaption(_ t: Table) -> String {
        t.game.apron > 0 ? "Apron \(t.game.apron)" : headline(t)
    }
    func pick(_ size:Double) -> some View {
        Text("Pick").font(.custom("Georgia-Bold",size:size))
            .foregroundColor(.paper)
            .frame(maxWidth:.infinity,maxHeight:.infinity)
            .background {
                RoundedRectangle(cornerRadius:6).fill(c.isPressed ? Color.pine : .mulberry)
                RoundedRectangle(cornerRadius:5).inset(by:2).stroke(Color.paper.opacity(0.6),lineWidth:0.7)
            }
            .tileAction("pick",label:"Pick a card")
    }
    func picture(_ t:Table) -> some View {
        ZStack {
            if t.flight != nil {
                if c.isPreview || reduce {
                    Harvest(table:t,time:t.today,miniature:true)
                } else {
                    DMAnimation(c,fps:30) { _ in Harvest(table:t,time:Date(),miniature:true) }
                }
            } else {
                Canvas { ctx,size in
                    let a = Double(size.width), b = Double(size.height)
                    let p = Ink(c:ctx,fine:false)
                    let scale = min(a/(a < 21 ? 155 : 176),b/155)
                    let art = p.at(a/2,b/2,scale)
                    let warning = t.game.warning || headline(t) == "Rained"
                    if a >= 21 {
                        art.at(-78,-62,1.05).sprig()
                        art.at(71,66,0.79,180).sprig()
                    }
                    let glass = art.at(0,-61,a < 21 ? 1.07 : 1)
                    glass.jar(t.game.jar)
                    if warning {
                        art.cloud(40,-38,1.03)
                        if !t.game.warning {
                            for i in 0..<3 {
                                let x = 24+Double(i)*19
                                art.stroke([x,-13,x-5,5],Color(ink:0x344257),6)
                            }
                        }
                    }
                    if a > 25 {
                        art.at(-62,28,1.6).berry(0,0,22,12)
                        art.leaf(-60,16,0.76,-65,true)
                        art.flower(52,27,1.5)
                    }
                }
            }
        }
    }
    func words(_ s:String,_ size:Double,_ main:Bool = false) -> some View {
        Text(s).font(main ? .custom("Georgia-Bold",size:size) : .system(size:size,weight:.bold).width(.condensed))
            .foregroundColor(main ? .mulberry : .pine)
            .lineLimit(1).minimumScaleFactor(min(1,9.5/size))
    }
    func best(_ g:Game) -> String { g.record.map { "Best \($0)" } ?? "No best" }
    func score(_ t:Table, _ size:Double) -> some View {
        let g = t.game
        let title = t.phase == .ready ? "Empty" : t.phase == .failed ? "Can’t" : "Jar"
        return words(g.empty ? title : "Jar \(g.jar)",size,true)
    }
    @ViewBuilder func wide(_ t:Table) -> some View {
        let g = t.game
        let full = c.tier == .full
        let glyph = c.tier == .glyph
        let available = t.playable && !glyph
        let big = w >= 216
        let buttonWidth = full ? w*0.29 : max(28,w*0.28)
        let pad = full ? 6.0 : 4.0
        let pic = full ? w*0.30 : (glyph ? w*0.34 : w*0.236)
        HStack(spacing:full ? 3 : 1) {
            if t.flight != nil {
                picture(t).frame(maxWidth:.infinity).frame(height:h-6)
            } else {
                picture(t).frame(width:pic,height:h-5)
                VStack(spacing:full ? 1 : 0) {
                    if big && t.phase == .ready { words("Bramble Luck",h*0.13) }
                    score(t,full ? h*0.32 : h*0.38)
                    if g.empty {
                        words(t.phase == .ready ? "Jar" : t.phase == .failed ? "load jar" : t.caption,full ? h*0.22 : 10)
                    } else if full {
                        words(best(g),h*0.21)
                        if big && !g.ended { words("Outing \(g.outing) of 7",h*0.15) }
                    } else {
                        if g.ended {
                            words(glyph ? "Final" : "Final · " + t.shortStamp,10)
                        } else {
                            words(t.phase != .ready || g.warning || headline(t) == "Rained" ? headline(t) : best(g),10)
                        }
                    }
                }.frame(maxWidth:.infinity)
            }
            if full {
                VStack(spacing:max(1,h*0.04)) {
                    if available {
                        if h >= 64 && g.warning {
                            words("Apron \(g.apron)",max(10,h*0.15))
                            words(headline(t),max(10,h*0.18))
                        } else if !g.empty {
                            words(pickCaption(t),max(10,h*0.18))
                        }
                        pick(max(11,h*0.21)).frame(height:max(22,h*0.42))
                    } else if !g.empty {
                        words(headline(t),max(10,h*0.2))
                        words(t.shortStamp,max(10,h*0.14))
                    } else {
                        words(t.phase == .failed ? "Open" : "Bramble",max(10,h*0.2))
                        words(t.phase == .failed ? "to retry" : "Luck",max(10,h*0.2))
                    }
                }.frame(width:buttonWidth)
            } else if available {
                pick(10).frame(width:buttonWidth,height:max(21,h*0.66))
            }
        }.padding(.leading,3).padding(.trailing,pad)
    }
    @ViewBuilder func side(_ t:Table) -> some View {
        let g = t.game
        let tiny = w < 60 || h < 46
        let full = c.tier == .full
        if tiny && t.flight != nil {
            picture(t).padding(2)
        } else if tiny && c.tier == .compact && t.playable {
            HStack(spacing:1) {
                if g.empty {
                    picture(t).frame(maxWidth:.infinity)
                } else {
                    VStack(spacing:0) {
                        HStack(spacing:0) {
                            picture(t).frame(width:w*0.205,height:h*0.39)
                            words("Jar",10)
                        }
                        words("\(g.jar)",min(h*0.4,15),true)
                    }.frame(maxWidth:.infinity)
                }
                Text("Pick").font(.system(size:10,weight:.bold).width(.condensed))
                    .foregroundColor(.paper)
                    .frame(width:max(21,w*0.42),height:max(21,h*0.67))
                    .background(RoundedRectangle(cornerRadius:5).fill(Color.mulberry))
                    .tileAction("pick",label:"Pick a card")
            }.padding(.horizontal,2)
        } else if tiny {
            HStack(spacing:0) {
                    picture(t).frame(width:w*0.375,height:h-4)
                    VStack(spacing:-1.5) {
                        if !g.empty {
                            words(g.ended ? "End" : "Jar",10)
                            words("\(g.jar)",min(15,h*0.51),true)
                        } else {
                            words(t.phase == .ready ? "Pick" : t.phase == .failed ? "Retry" : "Wait",10)
                        }
                    }.frame(maxWidth:.infinity)
            }.padding(.horizontal,2)
        } else {
            VStack(spacing:1) {
                if t.flight != nil {
                    picture(t).frame(maxWidth:.infinity,maxHeight:.infinity)
                } else {
                    HStack(spacing:0) {
                        picture(t).frame(width:w*0.43)
                        VStack(spacing:0) {
                            if g.empty {
                                words(t.phase == .ready ? "Empty" : "Berry",11)
                                words("jar",11)
                            } else {
                                words(g.ended ? "Final jar" : "Jar",10)
                                words("\(g.jar)",min(21,h*0.29),true)
                                if full { words(best(g),10) }
                            }
                        }.frame(maxWidth:.infinity)
                    }
                }
                if t.playable {
                    HStack(spacing:2) {
                        if full && !g.empty {
                            words(pickCaption(t),10).frame(maxWidth:.infinity)
                        }
                        pick(11).frame(width:full && !g.empty ? w*0.4 : w*0.7,height:20)
                    }
                } else {
                    words(t.phase == .unsaved ? "Unsaved" : g.ended ? t.stamp : t.caption,10)
                }
            }.padding(4)
        }
    }
}
