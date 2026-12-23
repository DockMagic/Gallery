import SwiftUI
import DockMagicKit

struct Tablet: View {
    let period: String
    let n: Int
    var body: some View {
        let cut = RoundedRectangle(cornerRadius:12)
        VStack(spacing:2) {
            Text(period).font(.system(size:13,weight:.bold)).foregroundStyle(Color.ivory)
            NumberStone(value:n).frame(width:47,height:38)
            Text(String(n)).font(.system(size:21,weight:.bold,design:.serif))
        }.frame(maxWidth:.infinity,minHeight:98)
        .background {
            Mineral(jade:true).clipShape(cut)
                .overlay(cut.fill(Color.trench.opacity(0.35)))
                .overlay(cut.strokeBorder(Color(0x91c898),lineWidth:1.5))
                .overlay(cut.inset(by:4).strokeBorder(Color.trench.opacity(0.65),lineWidth:1))
                .shadow(color:.trench,radius:0,y:2.5)
                .shadow(color:.black.opacity(0.38),radius:2,y:3)
        }
        .accessibilityElement(children:.ignore)
        .accessibilityLabel("\(period) \(n)")
    }
}

struct LongCountPopup: View {
    let c: PopupContext
    @ObservedObject var book = Almanac.shared
    @State private var editing = false
    @State private var copyLabel = "Copy result"
    @State private var units = false
    var body: some View {
        let day = c.isPreview ? sampleDay(c.previewExample) : (book.chosen ?? book.today)
        let units = self.units || c.previewExample == "Reading the count"
        let loading = c.previewState == .loading || (!c.isPreview && book.busy)
        let failed = c.previewState == .failed || (!c.isPreview && book.failed)
        let empty = c.previewState == .empty
        let unavailable = loading || failed || empty || day == nil
        ZStack {
            Mineral()
            RoundedRectangle(cornerRadius:13).strokeBorder(Color.honey.opacity(0.62),lineWidth:1).padding(6)
            if let day, !unavailable {
                let v = Maya(day)
                let panel = editing || c.previewExample == "Choose date" || c.previewExample == "Invalid year"
                VStack(spacing:0) {
                    HStack(spacing:9) {
                        Text("Long Count").font(.system(size:25,weight:.bold,design:.serif))
                        Spacer(minLength:0)
                        Button { editing = true } label: {
                            HStack(spacing:7) {
                                if day.year > 0 { Image(systemName:"calendar") }
                                Text(day.label).lineLimit(1).fixedSize(horizontal:true,vertical:false)
                                Image(systemName:"chevron.down").font(.system(size:11,weight:.bold))
                            }.padding(.horizontal,10).frame(height:34)
                        }.buttonStyle(Carved())
                        if book.chosen != nil || c.isPreview {
                            Button { book.select(nil) } label: {
                                Text("Today").frame(width:63,height:34)
                            }.buttonStyle(Carved(green:true)).help("Clear the chosen date and follow today")
                        } else if let last = book.undo {
                            Button { book.select(last) } label: {
                                Text("Undo").frame(width:62,height:34)
                            }.buttonStyle(Carved(green:true))
                        }
                    }
                    Spacer(minLength:8)
                    HStack(spacing:7) {
                        ForEach(Array(zip(v.periods,v.parts)),id:\.0) { item in Tablet(period:item.0,n:item.1) }
                    }
                    Spacer(minLength:6)
                    HStack(spacing:10) {
                        Text(v.long).font(.system(size:17,weight:.bold,design:.rounded))
                        Spacer(minLength:0)
                        if v.days < 0 {
                            Text("Previous era").font(.system(size:13,weight:.semibold))
                        }
                        Text("Dot = 1   ·   Bar = 5   ·   Shell = 0").font(.system(size:13,weight:.semibold)).foregroundStyle(Color.honey)
                    }.lineLimit(1).minimumScaleFactor(0.87)
                    Spacer(minLength:2)
                    Wheels(value:v,enabled:!c.isPreview).frame(height:247)
                    Spacer(minLength:2)
                    VStack(alignment:.leading,spacing:5) {
                        HStack {
                            Text(units ? "Reading the count" : "The 52-year Calendar Round").font(.system(size:19,weight:.bold,design:.serif))
                            Spacer()
                            Button { self.units.toggle() } label:{
                                Text(units ? "Calendar Round" : "How to read").padding(.horizontal,10).frame(height:26)
                            }.buttonStyle(Carved())
                        }
                        Text(units ?
                            "A kin is one day. A winal is 20 days. A tun is 18 winals (360 days). A katun is 20 tuns, and a baktun is 20 katuns. A piktun is 20 baktuns." :
                            "The Tzolk’in pairs 13 numbers with 20 signs over 260 days. The Haab’ has 18 months of 20 days plus 5 extra days. This pair returns after 18,980 days, or 52 Haab’ years.")
                            .font(.system(size:14,weight:.medium)).lineSpacing(1.5)
                            .fixedSize(horizontal:false,vertical:true)
                    }.frame(height:88,alignment:.top)
                    Spacer(minLength:5)
                    HStack {
                        if book.unsaved {
                            Button { book.save() } label: { Text("Unsaved · Retry").padding(8) }.buttonStyle(Carved())
                        } else {
                            Text("GMT correlation   584283").font(.system(size:13,weight:.medium)).foregroundStyle(Color.honey)
                        }
                        Spacer()
                        Button {
                            Task {
                                do { try await DM.copy(v.result); copyLabel = "Copied" }
                                catch { copyLabel = "Retry copy" }
                            }
                        } label: {
                            Label(copyLabel,systemImage:copyLabel == "Copied" ? "checkmark" : "doc.on.doc").frame(width:137,height:35)
                        }.buttonStyle(Carved(bright:true)).keyboardShortcut("c",modifiers:.command)
                    }
                }.padding(.horizontal,21).padding(.vertical,20)
                .disabled(panel)
                .onChange(of:day) { _,_ in copyLabel = "Copy result" }
                if panel {
                    Color.black.opacity(0.61).onTapGesture { editing = false }
                    DatePanel(base:day,yearText:c.previewExample == "Invalid year" ? "10000" : nil,cancel:{ editing = false },choose:{ date in
                        book.select(date == book.today ? nil : date)
                        editing = false
                    })
                }
            } else {
                VStack(spacing:20) {
                    Text("Long Count").font(.system(size:28,weight:.bold,design:.serif))
                    Wheels(value:nil,enabled:false).frame(height:248)
                    Text(loading ? "Reading your date" : failed ? "Couldn’t read the saved date" : "No date selected")
                        .font(.system(size:19,weight:.semibold))
                    Text(loading ? "The wheels will align when the date is ready." : failed ? "Your saved date is unchanged. Try reading it again." : "Start with today, then choose a date to explore.")
                        .font(.system(size:14))
                    if !loading {
                        Button { book.load() } label: {
                            Text(failed ? "Try again" : "Show today").frame(width:140,height:36)
                        }.buttonStyle(Carved(green:true))
                    }
                }.padding(22)
            }
        }.foregroundStyle(Color.ivory)
        .frame(width:c.size.width,height:c.size.height)
        .onAppear { if !c.isPreview { book.load() } }
    }
}
