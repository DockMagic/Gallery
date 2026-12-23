import SwiftUI
import DockMagicKit

struct Lifespans: DockWidget {
    let id = "lifespans"
    let name = "Lifespans"
    let symbol = "chart.bar.xaxis"
    var tileChrome:TileChrome { .fullBleed }
    var tileWidth:TileWidth { .extraWide }
    var handlesGlyphTier:Bool { true }
    var popupSizing:PopupSizing {
        let s = CGSize(width:568,height:486)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["Long names","Ancient","Gap","Answer","Editor","Quiz","Index"] }
    func tile(_ c:TileContext) -> some View {
        Face(c:c,store:c.isPreview ? Library(true,state:c.previewState,example:c.previewExample):Library.shared)
    }
    func popup(_ c:PopupContext) -> some View {
        Wall(store:c.isPreview ? Library(true,state:c.previewState,example:c.previewExample):Library.shared,index:c.previewExample == "Index")
    }
}
extension Life {
    var short:String {
        switch name {
        case "Seneca the Younger","Catherine the Great","Alexander the Great","William the Conqueror","Henry VIII","Elizabeth I","Justinian I": return String(name.split(separator:" ").first ?? "")
        case "Martin Luther King Jr.": return "King"
        case "Leonardo da Vinci": return "Leonardo"
        case "Vincent van Gogh": return "Van Gogh"
        default: return String(name.split(separator:" ").last ?? "")
        }
    }
}

struct NameStack: View {
    let match: Match
    let size: CGFloat
    var body: some View {
        VStack(spacing: size < 10 ? -1 : 0) {
            Text(match.a.short)
            Text(match.b.short)
        }
        .font(.system(size:size,weight:.bold).width(.compressed))
        .fixedSize()
    }
}

struct Face:View {
    let c:TileContext
    @ObservedObject var store:Library
    var body:some View {
        let w = c.size.width, h = c.size.height
        let m = store.book.match
        let one = store.book.find(store.book.first ?? store.book.second)
        let message = store.loading ? "Loading":store.failed ? "Retry":store.writeError ? "Unsaved":one == nil ? "Pick two":"Pick one"
        let label = store.writeError ? message:m?.value ?? message
        let wide = w > h*1.7
        let large = h >= 52
        let tiny = h < 34
        let pair = m.map{$0.a.short+" & "+$0.b.short} ?? one?.short ?? "Lifespans"
        let frame = c.isPressed ? rust:c.isPopupOpen ? sea:c.isHovered ? sun:ink
        let apart = (m?.years ?? 0) < 0 && !store.writeError
        let condensed = Font.system(size:10,weight:.bold).width(.compressed)
        let compact = apart ? label.replacingOccurrences(of:" apart",with:""):label
        let stacked = ViewThatFits(in:.horizontal) {
            if let m {
                NameStack(match:m,size:10)
                NameStack(match:m,size:9)
                NameStack(match:m,size:8)
            } else {
                Text(pair).font(condensed).fixedSize()
            }
            Text("Lives").font(condensed).fixedSize()
        }
        let names = ViewThatFits(in:.horizontal) {
            Text(pair).font(.system(size:w > 200 ? 14:10,weight:.bold)).fixedSize()
            Text(pair).font(.system(size:10,weight:.bold).width(.condensed)).fixedSize()
            Text(pair).font(.system(size:10,weight:.semibold).width(.compressed)).fixedSize()
            stacked
        }
        let brief = compact.replacingOccurrences(of:" years",with:" yr").replacingOccurrences(of:" year",with:" yr").replacingOccurrences(of:"No overlap",with:"Apart").replacingOccurrences(of:"Pick two",with:"Pick").replacingOccurrences(of:"Pick one",with:"Pick")
        let value = ViewThatFits(in:.horizontal) {
            Text(compact).font(poster(min(m == nil ? 15:26,h*0.36))).fixedSize()
            Text(compact).font(.system(size:large ? 15:11,weight:.heavy,design:.rounded)).fixedSize()
            Text(compact).font(.system(size:large ? 14:11,weight:.bold).width(.condensed)).fixedSize()
            Text(brief).font(.system(size:large ? 13:10,weight:.bold).width(.condensed)).fixedSize()
            Text(brief).font(.system(size:10,weight:.bold).width(.compressed)).minimumScaleFactor(0.55)
        }
        let picture = Chart(match:m,preview:store.preview).id([m?.a,m?.b].compactMap{$0}.map{$0.id+$0.dates}.joined())
        HStack(spacing:wide ? 4:0) {
            if wide && !large {
                stacked.frame(width:w*0.54)
                VStack(spacing:0) {
                    if apart {
                        Text(brief+" apart").font(condensed).minimumScaleFactor(0.78)
                    } else { value }
                    picture
                }
            } else if wide {
                VStack(spacing:0) {
                    value
                    names
                }.frame(width:w*0.52)
                VStack(spacing:1) {
                    if apart {
                        Text("apart").font(poster(min(h*0.3,22)))
                    } else {
                        ViewThatFits(in:.horizontal) {
                            Text(m?.range ?? "Life chart").fixedSize()
                            Text(m?.range ?? "Chart").font(.system(size:10,weight:.bold).width(.condensed)).fixedSize()
                            Text(m == nil ? "Chart":"Lives")
                        }.font(.system(size:w > 200 ? 13:10,weight:.bold))
                    }
                    picture
                }
            } else {
                VStack(spacing:0) {
                    if apart && h < 29 {
                        Text(brief.replacingOccurrences(of:"c. ",with:"c.").replacingOccurrences(of:" yr",with:"yr")+" gap").font(condensed).minimumScaleFactor(0.75)
                        picture
                    } else if h < 29 {
                        Text(brief == "Uncertain" ? "Maybe":brief).font(.system(size:11,weight:.heavy).width(.compressed)).minimumScaleFactor(0.7)
                        picture
                    } else if h < 44, let m {
                        Text(apart ? brief+" apart" : compact)
                            .font(.system(size:11,weight:.heavy).width(.compressed)).minimumScaleFactor(0.8)
                        ViewThatFits(in:.horizontal) {
                            NameStack(match:m,size:9)
                            NameStack(match:m,size:8)
                            picture
                        }
                    } else {
                        if apart {
                            Text(brief+" apart").font(.system(size:large ? 14:10,weight:.bold).width(.compressed)).minimumScaleFactor(0.8)
                        } else { value }
                        picture
                        names
                    }
                }
            }
        }.lineLimit(1).foregroundStyle(ink).padding(.horizontal,w < 50 ? 2:4).padding(.vertical,large && h >= 60 ? 5:tiny && !wide ? 1:2)
        .frame(width:w,height:h)
        .background(Cloth().overlay(frame.opacity(c.isPressed ? 0.24:c.isHovered ? 0.09:0)))
        .clipShape(RoundedRectangle(cornerRadius:6))
        .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(frame,lineWidth:c.isHovered || c.isPopupOpen || c.isPressed ? 2.5:1))
        .tileValue(m.map{$0.a.name+" and "+$0.b.name+", "+label} ?? message)
    }
}
