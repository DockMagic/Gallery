import SwiftUI
import DockMagicKit

struct Chart: View {
    let c: PopupContext
    @ObservedObject var station = Station.shared
    @State private var focus: Int?
    var body: some View {
        let b = c.isPreview ? Logbook.preview(c.previewState,c.previewExample) : station.book
        VStack(spacing:12) {
            HStack(spacing:24) {
                Dial(book:b,d:212,preview:c.isPreview)
                    .shadow(color:.black.opacity(0.6),radius:5,y:4)
                VStack(alignment:.leading,spacing:8) {
                    Text("MOOD BAROMETER").tracking(3).font(.system(size:13,weight:.bold,design:.serif)).foregroundStyle(brass)
                    if let r = b.latest {
                        Text(r.label).font(.system(size:32,weight:.bold,design:.serif))
                        Text((b.old ? "Last known · " : "") + Reading.date(r.day,year:true) + " UTC")
                        if let prev = b.readings.first(where: { $0.day == r.day-1 }) {
                            let delta = r.score-prev.score
                            Text(delta == 0 ? "Unchanged from the previous day" : "\(delta > 0 ? "+" : "")\(delta) points from the previous day").foregroundStyle(shine)
                        }
                    } else {
                        Text(b.status).font(.system(size:30,weight:.bold,design:.serif))
                        Text(b.status == "Access denied" ? "Allow network access to read the index." : b.status == "Loading" ? "Checking the latest daily reading…" : "No reading available. Waiting for the next check.")
                    }
                    Text("Fear & Greed Index  ·  Alternative.me").font(.system(size:13,weight:.medium)).foregroundStyle(shine)
                    Text("The index tracks crypto sentiment through Bitcoin price swings, trading volume, market share, social activity and searches.").lineSpacing(2).fixedSize(horizontal:false,vertical:true)
                }.frame(maxWidth:.infinity,alignment:.leading)
            }.frame(height:216)
            Rectangle().fill(brass.opacity(0.45)).frame(height:1)
            history(b)
            Text("0 is extreme fear. 100 is extreme greed.  •  This is not financial advice.")
                .font(.system(size:14,weight:.semibold,design:.serif)).foregroundStyle(shine)
        }.font(.system(size:14)).foregroundStyle(enamel).padding(.horizontal,26)
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .overlay(RoundedRectangle(cornerRadius:13).strokeBorder(brass.opacity(0.7)).padding(7))
        .background(LinearGradient(colors:[ink,Color(red:0.035,green:0.105,blue:0.13)],startPoint:.topLeading,endPoint:.bottomTrailing))
    }
    func history(_ b: Logbook) -> some View {
        let last = b.latest?.day ?? Reading.today()
        let day = focus ?? last
        let entry = b.readings.first { $0.day == day }
        return VStack(spacing:5) {
            HStack {
                Text("30 DAYS").tracking(2).bold()
                Spacer()
                Text(focus == nil ? (b.latest == nil ? "Waiting for daily readings" : "Hover over a day for details") : Reading.date(day) + "  ·  " + (entry.map { "\($0.score)  \($0.label)" } ?? "No reading"))
            }
            HStack(spacing:0) {
                ForEach((last-29)...last,id:\.self) { key in
                    let item = b.readings.first { $0.day == key }
                    Image(systemName:item?.icon ?? "minus")
                        .font(.system(size:13)).imageScale(.medium)
                        .foregroundStyle(item.map { [Color(red:0.55,green:0.69,blue:1),Color.cyan,enamel,shine,brass][$0.rank] } ?? enamel.opacity(0.35))
                        .frame(width:20,height:26)
                        .background(RoundedRectangle(cornerRadius:4).fill(.white.opacity(focus == key ? 0.2 : 0)))
                        .contentShape(Rectangle())
                        .onHover { over in if over { focus = key } else if focus == key { focus = nil } }
                        .accessibilityLabel(Reading.date(key) + (item.map { " \($0.score) \($0.label)" } ?? " No reading"))
                }
            }
            HStack {
                Text(Reading.date(last-29))
                Spacer()
                Text("Storms · Fear      Clouds · Neutral      Sun · Greed")
                Spacer()
                Text(Reading.date(last))
            }.foregroundStyle(shine)
        }.font(.system(size:13,weight:.medium))
    }
}
