import SwiftUI
import DockMagicKit

struct ScorePad: DockWidget {
    let id = "score-pad"
    let name = "Score Pad"
    let symbol = "pencil.and.list.clipboard"
    var tileWidth:TileWidth { .extraWide }
    var tileChrome:TileChrome { .fullBleed }
    var handlesGlyphTier:Bool { true }
    var previewExamples:[String] { ["Setup","Finished","Records","Round"] }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var popupSizing:PopupSizing {
        let s = CGSize(width:548,height:520)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c:TileContext)->some View { PadTile(c:c,store:c.isPreview ? Ledger(preview:c.previewState,example:c.previewExample):.shared) }
    func popup(_ c:PopupContext)->some View { PadPopup(store:c.isPreview ? Ledger(preview:c.previewState,example:c.previewExample):.shared) }
}
struct LeaderName:View {
    let name:String
    let size:CGFloat
    var body:some View {
        ViewThatFits(in:.horizontal) {
            Text(name).fixedSize()
            Text(name).font(.system(size:size,weight:.bold).width(.compressed)).fixedSize()
            Text(String(name.prefix(1)) + ".").fixedSize()
        }.font(.system(size:size,weight:.bold,design:.rounded))
    }
}
struct PadTile:View {
    let c:TileContext
    @ObservedObject var store:Ledger
    var body:some View {
        let w = c.size.width, h = c.size.height
        let wide = w > h*1.8
        let full = wide ? h >= 51 : h >= 57
        let tiny = h < 37
        let m = store.state.isEmpty ? store.book.current:nil
        let ids = m?.leaders ?? []
        let who = ids.count > 1 ? "Tie" : ids.first.map{m?.players[$0] ?? ""} ?? ""
        let label = store.state.isEmpty ? (m?.title ?? "Score Pad") : store.state
        let gap = m?.gap ?? 0
        let lead = ids.count > 1 ? "Shared" : "by \(shortPoints(gap))"
        let token = "\(who) \(m?.totals ?? [])"
        let size:CGFloat = min(28,max(11,h*0.29))
        let length = min(h*0.84,74)
        ZStack {
            Baize()
            let smallSide = !wide && h < 40 && !who.isEmpty
            Sheet(miniature:smallSide).padding(.horizontal,smallSide ? 1:wide ? 5:2)
                .padding(.top,smallSide ? 0:2).padding(.bottom,smallSide ? 1:4)
            if smallSide {
                VStack(spacing:0) {
                    Written(token:token,ring:true,start:store.fresh) {
                        LeaderName(name:who,size:h < 27 ? 10:12)
                            .padding(.horizontal,4).frame(width:w-4,height:h*0.56)
                    }
                    Text(ids.count > 1 ? "Tied" : "+"+shortPoints(gap))
                        .font(.system(size:10,weight:.bold,design:.rounded)).fontWidth(.condensed)
                        .frame(width:w-6,height:h*0.39)
                }
            } else if !wide && h < 40 {
                Text(store.state.isEmpty ? (m == nil ? "Pad":"Play") : (store.state == "Opening" ? "Wait":"Oops"))
                    .font(.system(size:11,weight:.bold)).offset(y:2)
            } else if wide && !full && !who.isEmpty {
                HStack(spacing:1) {
                    Written(token:token,ring:true,start:store.fresh) {
                        LeaderName(name:who,size:max(11,h*0.33))
                            .padding(.horizontal,5).frame(maxWidth:.infinity).frame(height:h*0.67)
                    }
                    if ids.count == 1 {
                        Text(lead).font(.system(size:10,weight:.bold,design:.rounded)).fontWidth(.condensed)
                            .frame(width:w*0.26)
                    }
                }.padding(.leading,10).padding(.trailing,length*0.46+2).padding(.top,2)
            } else if full && wide && w < 210 && !who.isEmpty {
                HStack(spacing:3) {
                    VStack(spacing:2) {
                        Text(label).font(.system(size:11,weight:.bold))
                        Tally(count:m?.rows.count ?? 0,available:w*0.32)
                    }.frame(width:w*0.32)
                    VStack(spacing:0) {
                        Written(token:token,ring:true,start:store.fresh) {
                            Text(who).font(.system(size:16,weight:.bold,design:.rounded))
                              .padding(.horizontal,6).frame(maxWidth:.infinity).frame(height:h*0.52)
                        }
                        Text(lead).font(.system(size:11,weight:.bold))
                    }
                }.padding(.leading,12).padding(.trailing,length*0.48+2).padding(.top,4)
            } else if full && wide {
                HStack(spacing:3) {
                    VStack(spacing:1) {
                        Text(label).font(.system(size:min(18,h*0.2),weight:.bold))
                        if let m, !ids.isEmpty { Tally(count:m.rows.count,available:w*0.32) }
                        else if store.state.isEmpty { Text(m == nil ? "Start game":"In play").font(.system(size:11)) }
                    }.frame(width:w*0.32)
                    if !who.isEmpty {
                        Written(token:token,ring:true,start:store.fresh) {
                            Text(who).font(script(size)).padding(.horizontal,7).frame(maxWidth:.infinity).frame(height:h*0.65)
                        }
                        VStack(spacing:2) {
                            Text(lead).font(.system(size:size*0.75,weight:.bold,design:.rounded))
                            if let m,let i = ids.first {
                                Written(token:token,ring:false,start:store.fresh) {
                                    Text("\(shortPoints(m.totals[i])) pts").font(script(max(11,size*0.53)))
                                }
                            }
                        }.frame(width:w*0.22)
                    } else { Spacer(); Pencil(length:w*0.32).rotationEffect(.degrees(-18)); Spacer() }
                }.padding(.leading,14).padding(.trailing,who.isEmpty ? 8:length*0.48).padding(.top,5)
            } else {
                VStack(spacing:0) {
                    if full || (!tiny && who.isEmpty) || (!wide && h >= 49) {
                        Text(label).font(.system(size:full ? 11:10,weight:.bold)).frame(height:full ? 14:11)
                    }
                    if !who.isEmpty {
                        Written(token:token,ring:true,start:store.fresh) {
                            LeaderName(name:who,size:full ? size*0.80:11)
                                .padding(.horizontal,5).frame(maxWidth:.infinity).frame(height:full ? h*0.41 : h*0.35)
                        }
                        Text(full ? lead : ids.count > 1 ? "Tied":"+"+shortPoints(gap))
                            .font(.system(size:full ? 11:10,weight:.bold)).frame(height:full ? 13:10)
                    } else if tiny || (!full && h < 40 && wide == false) {
                        Text(w < 52 ? (store.state.isEmpty ? "Pad":"File") : label).font(.system(size:11,weight:.bold))
                    }
                }.padding(.top,full ? 5:4).padding(.leading,8).padding(.trailing,length*0.37+2)
            }
            if !wide && h < 40 && who.isEmpty {
                Pencil(length:w*0.48).rotationEffect(.degrees(-5)).position(x:w*0.65,y:3.5)
            } else if !smallSide && !(full && wide && who.isEmpty) {
                Pencil(length:length).rotationEffect(.degrees(-73)).position(x:w-length*0.24-1,y:h*0.5)
            }
        }.foregroundStyle(ink).lineLimit(1).minimumScaleFactor(0.78)
        .clipShape(RoundedRectangle(cornerRadius:5))
        .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(c.isPopupOpen ? .orange : .white.opacity(c.isHovered ? 0.9:0),lineWidth:2))
        .brightness(c.isPressed ? -0.14:c.isHovered ? 0.05:0)
        .tileValue(label + " " + (who.isEmpty ? "" : who+" "+lead))
    }
}
