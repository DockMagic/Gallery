import SwiftUI

struct Entry:View {
    @Binding var draft:Visit
    var cancel:()->Void
    var commit:(Visit)->Void
    @State private var departure=false
    @State private var query=""
    @State private var choosing=false
    var body:some View {
        HStack(alignment:.top,spacing:24){
            VStack(alignment:.leading,spacing:9){
                Text("Visit details").font(.title2.bold())
                Text("Country or territory").bold()
                if draft.code.isEmpty {Text("Choose from the list →").italic()} else {Button(draft.country+" ▾"){choosing.toggle()}}
                Text("City").bold()
                TextField("City name",text:$draft.city).field()
                Text("One memory").bold()
                TextField("A line to remember",text:$draft.note).field()
                Spacer()
                if !draft.valid { Text("Choose a country and enter a city.").italic() }
                HStack {
                    Button("Cancel",action:cancel)
                    Button("Save visit"){
                        var v=draft
                        v.city=v.city.trimmingCharacters(in:.whitespacesAndNewlines)
                        commit(v)
                    }.buttonStyle(InkButton(fill:teal)).disabled(!draft.valid).opacity(draft.valid ? 1:0.45)
                }
            }.frame(width:225)
            if choosing || draft.code.isEmpty {
                VStack(alignment:.leading){
                    TextField("Find a country",text:$query).field()
                    ScrollView {
                        LazyVStack(alignment:.leading,spacing:0){
                            ForEach(Atlas.codes.filter{query.isEmpty || Atlas.name($0).range(of:query,options:[.caseInsensitive,.diacriticInsensitive]) != nil},id:\.self){ code in
                                Button {
                                    draft.code=code;choosing=false;query=""
                                } label:{
                                    HStack {
                                        Text(Atlas.name(code)).multilineTextAlignment(.leading)
                                        Spacer()
                                        Image(systemName:code==draft.code ? "checkmark":"chevron.right")
                                            .font(.caption.bold()).foregroundStyle(teal)
                                    }
                                    .padding(.horizontal,10).padding(.vertical,9)
                                    .background(ivory.opacity(0.52))
                                    .overlay(alignment:.bottom){Rectangle().fill(teal.opacity(0.24)).frame(height:1)}
                                    .contentShape(Rectangle())
                                }.buttonStyle(.plain)
                            }
                        }
                    }
                }
            } else {
                VStack(alignment:.leading,spacing:9){
                    ForEach([false,true],id:\.self){ end in
                        Button {
                            departure=end
                        } label:{
                            HStack { Text(end ? "Departure":"Arrival");Spacer();Text(Atlas.label(end ? draft.end:draft.start)) }
                        }.buttonStyle(InkButton(fill:end==departure ? teal:nil))
                    }
                    MonthPicker(date:departure ? draft.end:draft.start,minimum:departure ? draft.start:Atlas.day(1,1,1)){ d in
                        var v=draft
                        if departure {v.end=d}
                        else {v.start=d;v.end=max(v.end,d)}
                        draft=v
                    }.id(departure)
                    Text("Pick arrival, then departure.").italic()
                }
            }
        }.padding(22)
    }
}
extension View {
    func field()->some View {
        self.textFieldStyle(.plain).font(.system(size:14)).padding(8).background(ivory.opacity(0.85)).overlay(alignment:.bottom){Rectangle().fill(teal).frame(height:1)}
    }
}

struct MonthPicker:View {
    let date:Date
    let minimum:Date
    let pick:(Date)->Void
    @State private var offset=0
    var first:Date {
        let start = Atlas.day(Atlas.cal.component(.year,from:date),Atlas.cal.component(.month,from:date),1)
        return Atlas.cal.date(byAdding:.month,value:offset,to:start) ?? start
    }
    func step(_ amount:Int,_ title:String)->some View {
        let next = Atlas.cal.date(byAdding:.month,value:amount,to:first) ?? first
        let available = next >= Atlas.day(1,1,1) && next < Atlas.day(10000,1,1) && (Atlas.cal.date(byAdding:.month,value:1,to:next) ?? next)>minimum
        return Button(title){offset+=amount}.disabled(!available).opacity(available ? 1:0.35)
    }
    var body:some View {
        let start = first
        let lead = Atlas.cal.component(.weekday,from:start)-1
        let days = Atlas.cal.range(of:.day,in:.month,for:start)?.count ?? 0
        VStack(spacing:6){
            HStack(spacing:4){
                step(-12,"«").accessibilityLabel("Previous year")
                step(-1,"‹").accessibilityLabel("Previous month")
                Text(Atlas.label(start,"MMM yyyy")).bold().frame(maxWidth:.infinity)
                step(1,"›").accessibilityLabel("Next month")
                step(12,"»").accessibilityLabel("Next year")
            }
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:2),count:7),spacing:3){
                ForEach(["Su","Mo","Tu","We","Th","Fr","Sa"],id:\.self){Text($0).font(.caption.bold()).foregroundStyle(teal)}
                ForEach(0..<42,id:\.self){ i in
                    let number=i-lead+1
                    if number>0, number<=days, let d=Atlas.cal.date(byAdding:.day,value:number-1,to:start){
                        Button {
                            offset=0
                            pick(d)
                        } label:{
                            Text(String(number)).font(.system(size:14,weight:.medium,design:.serif))
                                .frame(width:29,height:27).foregroundStyle(d==date ? ivory:navy)
                                .background(d==date ? teal:ivory.opacity(0.62),in:RoundedRectangle(cornerRadius:5))
                        }.buttonStyle(.plain).disabled(d<minimum).opacity(d<minimum ? 0.35:1)
                    } else {Color.clear.frame(height:27)}
                }
            }
        }.padding(10).background(ivory.opacity(0.6),in:RoundedRectangle(cornerRadius:8))
    }
}
