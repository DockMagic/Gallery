import SwiftUI

struct MonthPicker: View {
    let day, today: String
    let pick: (String?) -> Void
    @State private var month: Date
    init(day:String,today:String,pick:@escaping (String?)->Void) {
        self.day = day
        self.today = today
        self.pick = pick
        _month = State(initialValue:Days.start(Days.parse(day) ?? Date()))
    }
    func move(_ months:Int,_ icon:String,_ title:String) -> some View {
        let next = Days.shift(month,months)
        let allowed = Days.key(next) <= today && Days.key(next) >= "1800-01-01"
        return Button { month = next } label: { Image(systemName:icon) }
            .accessibilityLabel(title).help(title).disabled(!allowed).opacity(allowed ? 1:0.3)
    }
    var body: some View {
        let first = Days.calendar.component(.weekday,from:month)-1
        let count = Days.calendar.range(of:.day,in:.month,for:month)?.count ?? 0
        VStack(spacing:12) {
            HStack {
                move(-12,"chevron.left.2","Previous year")
                move(-1,"chevron.left","Previous month")
                Text(month.formatted(Date.FormatStyle(locale:Locale(identifier:"en_US"),calendar:Days.calendar).month(.wide).year())).font(display(19)).frame(width:145)
                move(1,"chevron.right","Next month")
                move(12,"chevron.right.2","Next year")
            }
            LazyVGrid(columns:Array(repeating:GridItem(.fixed(41)),count:7),spacing:5) {
                ForEach(["Su","Mo","Tu","We","Th","Fr","Sa"],id:\.self) { Text($0).font(type(12)) }
                ForEach(0..<42,id:\.self) { index in
                    let n = index-first+1
                    if n>0 && n<=count, let d = Days.calendar.date(byAdding:.day,value:n-1,to:month) {
                        let key = Days.key(d)
                        Button { pick(key) } label:{
                            Text(String(n)).font(type(14)).frame(width:38,height:32)
                                .foregroundStyle(key == day ? Color.sheet:.ink)
                                .background(key == day ? Color.brick:.white.opacity(0.42))
                        }.buttonStyle(.plain).disabled(key>today).opacity(key>today ? 0.32:1)
                    } else { Color.clear.frame(height:32) }
                }
            }
            HStack { Button("Cancel") { pick(nil) }; Spacer(); Button("Today") { pick(today) }.buttonStyle(Stamp(fill:.brick)) }
        }.padding(24).frame(width:398).background(Paper())
    }
}

struct World: View {
    let fields: [String:Int]
    @Binding var selected:String
    let letters = Array("ABCDEFGHIJKLMNOPQR")
    var body: some View {
        VStack(spacing:12) {
            HStack {
                Text(counted(fields.count,"field")+" worked").font(display(21))
                Spacer()
                Text(selected.isEmpty ? "Select a field to see its count" : selected+"  ·  "+counted(fields[selected] ?? 0,"contact")).font(type(13))
            }
            ZStack {
                Color.ink
                HStack(spacing:0) {
                    ForEach(0..<18,id:\.self) { i in
                        Text(String(letters[i])).font(type(12)).frame(width:32)
                    }
                }.foregroundStyle(Color.brass).offset(y:-193)
                VStack(spacing:0) {
                    ForEach(0..<18,id:\.self) { i in
                        Text(String(letters[17-i])).font(type(12)).frame(height:20)
                    }
                }.foregroundStyle(Color.brass).offset(x:-301)
                if let image = Atlas.land(nil) { Image(decorative:image,scale:1).resizable().frame(width:576,height:360) }
                Canvas { ctx,_ in
                    for i in 0..<18 {
                        for j in 0..<18 {
                            let field = String(letters[i])+String(letters[j])
                            let box = CGRect(x:CGFloat(i)*32,y:CGFloat(17-j)*20,width:32,height:20)
                            ctx.stroke(Path(box),with:.color(.sheet.opacity(0.37)),lineWidth:0.7)
                            if fields[field] != nil {
                                ctx.fill(Path(box.insetBy(dx:1,dy:1)),with:.color(.brass))
                                ctx.draw(Text(field).font(type(12)).foregroundColor(.ink),at:CGPoint(x:box.midX,y:box.midY))
                            }
                            if selected == field { ctx.stroke(Path(box.insetBy(dx:1,dy:1)),with:.color(.coral),lineWidth:2) }
                        }
                    }
                }.contentShape(Rectangle()).onTapGesture { pos in
                    let i = min(17,max(0,Int(pos.x/32))), j = min(17,max(0,Int(pos.y/20)))
                    selected = String(letters[i])+String(letters[17-j])
                }
            }.frame(width:576,height:360).padding(.top,27).padding(.leading,26).padding([.bottom,.trailing],12).background(Color.ink)
            Text(fields.isEmpty ? "Log your first contact to mark its field in gold." : "Gold marks worked fields. Read the column first, then the row.").font(type(12))
        }.padding(.horizontal,32).frame(maxHeight:.infinity)
    }
}
