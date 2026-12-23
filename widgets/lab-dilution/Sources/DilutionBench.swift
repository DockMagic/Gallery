import DockMagicKit
import SwiftUI

let ink = Color(red:0.04,green:0.19,blue:0.34)
let blue = Color(red:0.02,green:0.35,blue:0.77)
let aqua = Color(red:0,green:0.69,blue:0.78)
let ice = Color(red:0.89,green:0.96,blue:1)
let amber = Color(red:0.67,green:0.25,blue:0.02)

struct DilutionBench: DockWidget {
    let id = "dilution-bench"
    let name = "Dilution Bench"
    let symbol = "flask"
    var handlesGlyphTier: Bool {true}
    var tileWidth: TileWidth {.extraWide}
    var tileChrome: TileChrome {.fullBleed}
    var popupSizing: PopupSizing {
        let s = CGSize(width:500,height:536)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates:[PreviewState] {[.empty,.loading,.failed]}
    var previewExamples:[String] {["Trace volume","Stronger target","Molecular weight"]}
    func tile(_ c:TileContext) -> some View { BenchTile(c:c) }
    func popup(_ c:PopupContext) -> some View { BenchPopup(c:c) }
}

func example(_ name:String?) -> Book {
    var b = Book()
    b.edit(Recipe(stock:"1",target:"10",volume:"50",from:"M",solvent:"Buffer"))
    b.save()
    b.edit(Recipe(stock:"100",target:"25",volume:"10"))
    b.save()
    if name == "Trace volume" {b.edit(Recipe(stock:"100",target:"5",volume:"2",to:"µM"))}
    if name == "Stronger target" {b.edit(Recipe(stock:"10",target:"20",volume:"5"))}
    if name == "Molecular weight" {b.edit(Recipe(stock:"1",target:"1",volume:"10",from:"mg/mL",weight:"180.16"))}
    return b
}

struct BenchTile:View {
    let c:TileContext
    @ObservedObject var store = BenchStore.shared
    var body:some View {
        let book = c.isPreview ? (c.previewState == .empty ? Book():example(c.previewExample)) : store.book
        let failed = c.isPreview ? c.previewState == .failed : !store.error.isEmpty
        let loading = c.isPreview ? c.previewState == .loading : !store.ready
        let mix = failed || loading ? nil : book.last?.evaluation.mix
        let status = failed ? "Check recipes" : loading ? "Loading" : "New dilution"
        let h = c.size.height, w = c.size.width
        let wide = w > h*1.75
        let full = c.tier == .full
        let glass = Vessel(level:mix?.ratio ?? 0)
        let shape = RoundedRectangle(cornerRadius:min(13,h*0.22),style:.continuous)
        ZStack {
            shape.fill(LinearGradient(colors:[.white,c.isHovered ? Color(red:0.71,green:0.92,blue:1):ice],startPoint:.top,endPoint:.bottom))
            Group {
                if full && wide {
                    HStack(spacing:2) {
                        glass.frame(width:h*0.64)
                        if let mix {
                            VStack(alignment:.leading,spacing:1) {
                                amount(mix.first,"Stock",h)
                                amount(mix.second,book.last?.liquid ?? "Water",h)
                            }
                        } else {
                            VStack(alignment:.leading) {
                                Text("Dilution Bench").font(.system(size:min(17,h*0.22),weight:.bold))
                                Text(failed || loading ? status:"Open to start").font(.system(size:12))
                            }
                        }
                    }
                } else if full {
                    VStack(spacing:0) {
                        glass.frame(height:h*0.34)
                        if let mix {
                            smallRow("Stock",mix.first,w)
                            smallRow(book.last?.liquid ?? "Water",mix.second,w)
                        } else {
                            Text(failed || loading ? status:"Dilution").font(.system(size:12,weight:.bold))
                            Text(failed ? "Open" : loading ? "Recipes":"Open to start").font(.system(size:10))
                        }
                    }
                } else if let mix, w < 46 {
                    glyph(mix,book.last?.liquid == "Buffer" ? "B":"W")
                } else if let mix {
                    let solvent = book.last?.liquid == "Buffer" ? "B":"W"
                    let point = min(13, (h-5)/2.5)
                    ViewThatFits(in:.horizontal) {
                        HStack(spacing:3) {
                            glass.frame(width:min(23,h*0.62),height:h-6)
                            pair(mix,solvent,point)
                        }.fixedSize()
                        pair(mix,solvent,point)
                        pair(mix,solvent,10,true)
                        Text("Open").font(.system(size:10,weight:.medium))
                    }
                } else {
                    HStack(spacing:3) {
                        glass.frame(width:h*0.65)
                        if w >= 46 {Text(failed ? "Fix" : loading ? "Wait":"New").font(.system(size:10,weight:.bold))}
                    }
                }
            }.padding(.horizontal,w < 46 ? 2:4).padding(.vertical,h < 26 ? 0:h < 35 ? 1:3).lineLimit(1)
            shape.strokeBorder(c.isPopupOpen ? blue : c.isHovered ? aqua:blue.opacity(0.22),lineWidth:c.isPopupOpen ? 2:1)
        }.foregroundStyle(ink).brightness(c.isPressed ? -0.16:0)
        .tileValue(mix == nil ? status : book.last?.line ?? status)
        .task {if !c.isPreview {await store.load()}}
    }
    func glyph(_ mix:Mix,_ solvent:String)->some View {
        let sharedUnit = mix.first.split(separator:" ").last == mix.second.split(separator:" ").last
        return Canvas { context,size in
            let row = size.height/2
            for (index,value) in [mix.first,mix.second].enumerated() {
                let y = row * (Double(index)+0.5)
                let key = Text(index == 0 ? "S":solvent).font(.system(size:9,weight:.bold)).foregroundColor(blue)
                context.draw(key,at:CGPoint(x:4.5,y:y))
                let number = sharedUnit ? String(value.prefix(while: { $0 != " " })) : value.replacingOccurrences(of:" ",with:"")
                let text = context.resolve(Text(number).font(.system(size:10.5,weight:.bold)).fontWidth(.condensed).foregroundColor(ink))
                let width = text.measure(in:CGSize(width:200,height:20)).width
                let scale = min(1,(size.width-10)/max(1,width))
                var line = context
                line.translateBy(x:10,y:y)
                if scale >= 0.65 {
                    line.scaleBy(x:scale,y:1)
                    line.draw(text,at:.zero,anchor:.leading)
                } else {
                    line.draw(Text("View").font(.system(size:9,weight:.medium)).fontWidth(.condensed),at:.zero,anchor:.leading)
                }
            }
        }
    }
    func pair(_ mix:Mix,_ solvent:String,_ size:CGFloat,_ tight:Bool = false)->some View {
        VStack(alignment:.leading,spacing:0) {
            ForEach(["S",solvent],id:\.self) { key in
                let value = key == "S" ? mix.first:mix.second
                HStack(spacing:tight ? 1:3) {
                    Text(key).font(.system(size:10,weight:.bold)).foregroundStyle(blue).frame(width:10)
                    Text(tight ? value.replacingOccurrences(of:" ",with:""):value)
                        .font(.system(size:size,weight:.bold)).fontWidth(tight ? .condensed:.standard)
                }
            }
        }.fixedSize()
    }
    func amount(_ value:String,_ label:String,_ h:CGFloat)->some View {
        HStack(spacing:4) {
            Text(label).font(.system(size:max(11,h*0.18),weight:.medium)).frame(width:h*0.55,alignment:.leading)
            fit(value,h*0.30)
        }
    }
    func fit(_ value:String,_ size:CGFloat)->some View {
        ViewThatFits(in:.horizontal) {
            Text(value).font(.system(size:size,weight:.bold)).fixedSize()
            Text(value).font(.system(size:max(11,size*0.8),weight:.bold)).fixedSize()
            Text(value.replacingOccurrences(of:" ",with:"")).font(.system(size:10,weight:.bold)).fixedSize()
            Text("Open").font(.system(size:10,weight:.medium))
        }
    }
    func smallRow(_ label:String,_ value:String,_ w:CGFloat)->some View {
        HStack(spacing:2) {
            Text(label).font(.system(size:10))
            Spacer(minLength:0)
            fit(value,max(13,w*0.17))
        }
    }
}
