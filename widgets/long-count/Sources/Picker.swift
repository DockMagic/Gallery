import SwiftUI

struct Carved: ButtonStyle {
    var green = false
    var bright = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size:14,weight:.semibold))
            .foregroundStyle(bright ? Color.oxblood : Color.ivory)
            .background {
                let cut = RoundedRectangle(cornerRadius:7)
                cut.fill(LinearGradient(colors:bright ? [.ivory,.honey] :
                    green ? [Color(0x207862),Color(0x08483c)] : [Color(0x872818),Color(0x5b1913)],startPoint:.top,endPoint:.bottom))
                    .overlay(cut.strokeBorder(Color.honey.opacity(0.61),lineWidth:1))
                    .shadow(color:Color.black.opacity(0.37),radius:configuration.isPressed ? 0 : 1,y:configuration.isPressed ? 0 : 2)
            }.contentShape(Rectangle())
            .brightness(configuration.isPressed ? -0.1 : 0)
    }
}

struct DatePanel: View {
    @State var base: CivilDay
    @State var yearText: String? = nil
    private var year: String { yearText ?? String(base.displayYear) }
    private var candidate: CivilDay? { base.enteringYear(year) }
    private var draft: CivilDay {
        get { candidate ?? base }
        nonmutating set {
            base = newValue
            yearText = nil
        }
    }
    let cancel: () -> Void
    let choose: (CivilDay) -> Void
    @State private var monthGrid = false
    var body: some View {
        VStack(spacing:12) {
            HStack {
                Text("Gregorian date").font(.system(size:22,weight:.bold,design:.serif))
                Spacer()
                Button("Cancel",action:cancel).buttonStyle(.plain).foregroundStyle(Color.honey)
            }
            HStack(spacing:9) {
                VStack(alignment:.leading,spacing:5) {
                    Text("Year").fontWeight(.semibold)
                    TextField("Year", text:Binding(get:{ year },set:{ yearText = $0 }))
                        .textFieldStyle(.plain).lineLimit(1)
                        .font(.system(size:19,weight:.bold,design:.rounded))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(Color.ivory).tint(Color.honey)
                        .frame(width:82,height:34)
                        .background(Color.trench,in:RoundedRectangle(cornerRadius:6))
                        .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(candidate == nil ? Color(0xff9577) : Color.honey,lineWidth:candidate == nil ? 2 : 1))
                        .accessibilityLabel("Year, 1 through 9999")
                        .onSubmit { if let valid = candidate { choose(valid) } }
                }
                Spacer()
                ForEach([1000,100,10,1],id:\.self) { place in
                    VStack(spacing:2) {
                        arrow("up","Add \(place) years") { shift(place) }
                        Text(candidate == nil ? "–" : String(draft.displayYear/place%10)).font(.system(size:21,weight:.bold,design:.rounded))
                        arrow("down","Subtract \(place) years") { shift(-place) }
                    }.disabled(candidate == nil).opacity(candidate == nil ? 0.52 : 1)
                }
                Spacer()
                Button {
                    if let changed = draft.setting(year:1-draft.year,month:draft.month) { draft = changed }
                } label: {
                    Text(draft.year > 0 ? "CE" : "BCE").frame(width:48,height:35)
                }.buttonStyle(Carved(green:true)).accessibilityLabel("Switch era").disabled(candidate == nil).opacity(candidate == nil ? 0.52 : 1)
            }
            Group {
                HStack {
                    arrow("left","Previous month") { if let date = draft.adjacent(-1) { draft = date } }
                        .disabled(draft.adjacent(-1) == nil).opacity(draft.adjacent(-1) == nil ? 0.35 : 1)
                    Button {
                        monthGrid.toggle()
                    } label: {
                        HStack {
                            Text(CivilDay.months[draft.month-1])
                            Image(systemName:monthGrid ? "chevron.up" : "chevron.down").font(.caption)
                        }.frame(maxWidth:.infinity,minHeight:32)
                    }.buttonStyle(Carved(green:true))
                    arrow("right","Next month") { if let date = draft.adjacent(1) { draft = date } }
                        .disabled(draft.adjacent(1) == nil).opacity(draft.adjacent(1) == nil ? 0.35 : 1)
                }
                Group {
                    if monthGrid {
                        LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:3),spacing:9) {
                            ForEach(1...12,id:\.self) { m in
                                Button {
                                    if let next = draft.setting(year:draft.year,month:m) { draft = next }
                                    monthGrid = false
                                } label:{
                                    Text(CivilDay.months[m-1]).frame(maxWidth:.infinity,minHeight:41)
                                }.buttonStyle(Carved(green:true,bright:m==draft.month))
                            }
                        }
                    } else {
                        LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:7),spacing:5) {
                            ForEach(["Su","Mo","Tu","We","Th","Fr","Sa"],id:\.self) { day in
                                Text(day).font(.system(size:13,weight:.bold)).foregroundStyle(Color.honey)
                            }
                            ForEach(0..<42,id:\.self) { i in
                                let n = i-draft.firstWeekday+1
                                if let date = CivilDay(draft.year,draft.month,n) {
                                    Button { choose(date) } label: {
                                        Text(String(n)).frame(maxWidth:.infinity,minHeight:29)
                                    }.buttonStyle(Carved(green:true,bright:n==draft.day))
                                    .accessibilityLabel(date.label)
                                } else { Color.clear.frame(height:29) }
                            }
                        }
                    }
                }.frame(height:226)
            }.disabled(candidate == nil).opacity(candidate == nil ? 0.52 : 1)
            if let valid = candidate {
                Button { choose(valid) } label: {
                    Text("Show \(valid.label)").frame(maxWidth:.infinity,minHeight:34)
                }.buttonStyle(Carved(bright:true)).keyboardShortcut(.defaultAction)
            } else {
                Label("Enter a year from 1 to 9999.",systemImage:"exclamationmark.triangle.fill")
                    .font(.system(size:14,weight:.semibold))
                    .frame(maxWidth:.infinity,minHeight:34)
                    .background(Color.oxblood,in:RoundedRectangle(cornerRadius:7))
            }
        }.padding(20).frame(width:400)
        .background(Mineral().clipShape(RoundedRectangle(cornerRadius:16)))
        .overlay(RoundedRectangle(cornerRadius:16).strokeBorder(Color.honey,lineWidth:1.5))
        .foregroundStyle(Color.ivory)
    }
    func shift(_ delta: Int) {
        let y = cycle(draft.displayYear-1+delta,9999)+1
        if let next = draft.setting(year:draft.year > 0 ? y : 1-y,month:draft.month) { draft = next }
    }
    func arrow(_ direction:String,_ title:String,perform:@escaping ()->Void) -> some View {
        Button(action:perform) {
            Image(systemName:"chevron."+direction).frame(width:39,height:25)
        }.buttonStyle(Carved()).accessibilityLabel(title)
    }
}
