import SwiftUI
import DockMagicKit
struct Panel:View {
    let c:PopupContext
    @ObservedObject var m:Store
    var body:some View {
        content
            .task{await m.load()}
    }
    var content:some View {
        VStack(spacing:10){
            ZStack(alignment:.leading){
                Glass(frost:m.frost,context:.popup(c))
                HStack(spacing:14){
                    GardenScale(low:m.low?.low,limit:m.data.limit)
                    VStack(alignment:.leading,spacing:4){
                        Text("PIPE FROST").tracking(2).font(.system(size:12,weight:.bold))
                        Text(m.low.map{degrees($0.low)+"C"} ?? (m.data.place==nil ? "Your cottage":m.status))
                            .font(.system(size:m.low==nil ? 24:34,weight:.bold,design:.rounded))
                            .foregroundStyle(m.warning ? coral:.white)
                        Text(m.low.map{(m.warning ? "Warning  ·  ":"Low  ·  ")+m.data.label($0.start,"EEE d MMM")} ?? "Seven nights ahead").bold()
                    }.shadow(color:navy,radius:2)
                }.padding(.leading,9)
            }.frame(height:132)
            VStack(spacing:7){
                if !m.storage.isEmpty {
                    HStack{Text(m.storage);Button("Retry"){if m.ready{m.save()}else{Task{await m.load()}}}.glass()}
                }
                HStack{
                    TextField("Town or postcode",text:$m.data.query).textFieldStyle(.plain).onSubmit{m.search()}.glass().disabled(m.looking || !m.ready)
                    Button(m.looking ? "Searching":"Search"){m.search()}.glass().disabled(m.looking || !m.ready)
                }
                if !m.notice.isEmpty && m.matches.isEmpty{Text(m.notice).font(.system(size:12)).foregroundStyle(coral)}
                if !m.matches.isEmpty {
                    ScrollView{
                        VStack{
                            ForEach(m.matches.indices,id:\.self){i in
                                let p=m.matches[i]
                                Button{m.choose(p)}label:{Text(p.title).frame(maxWidth:.infinity,alignment:.leading)}.glass().disabled(m.busy)
                            }
                            Button("Cancel"){m.matches=[]}.glass()
                        }
                    }
                }else{
                    if let p=m.data.place {
                        HStack{
                            VStack(alignment:.leading){
                                Text(p.title).bold().lineLimit(1).help(p.title)
                                Text(m.data.fetched.map{(m.stale ? "Old forecast · ":"Updated ")+m.data.label($0,"d MMM HH:mm")+" local"} ?? (m.busy ? "Getting forecast":"Forecast unavailable"))
                                    .foregroundStyle(m.stale ? coral:ice).font(.system(size:12))
                            }
                            Spacer()
                            Button(m.busy ? "Updating":"Refresh"){Task{await m.refresh()}}.glass().disabled(m.busy)
                        }
                    }
                    if m.week.isEmpty {
                        Text(m.data.place==nil ? "Choose a nearby town to see the forecast." : m.data.failed ? "Check your connection and press Refresh." : "Checking the next seven nights…")
                            .font(.system(size:13,weight:.medium)).frame(maxWidth:.infinity,alignment:.leading)
                    }
                        VStack(spacing:3){
                            HStack{
                                Text("6 pm – 6 am local")
                                Spacer()
                                Text("Low °C      Hours below 0°C")
                            }.font(.system(size:12)).foregroundStyle(ice)
                            if m.week.isEmpty {
                                ForEach(1...7,id:\.self){ i in
                                    HStack {
                                        Text("Night \(i)")
                                        Spacer()
                                        Text("—")
                                        HStack(spacing:2) {
                                            ForEach(0..<13,id:\.self){ _ in
                                                Capsule().fill(ice.opacity(0.13)).frame(width:5,height:9)
                                            }
                                        }.frame(width:101)
                                        Text("—").frame(width:32,alignment:.trailing)
                                    }.foregroundStyle(ice.opacity(0.65)).frame(height:16)
                                }
                            }
                            ForEach(m.week.indices,id:\.self){i in
                                let n=m.week[i]
                                HStack{
                                    Text(m.data.label(n.start,"EEE d MMM"))
                                    Spacer()
                                    if n.low<Double(m.data.limit){Text("Alert").font(.system(size:11,weight:.bold))}
                                    Text(degrees(n.low)).bold().frame(width:56,alignment:.trailing)
                                    HStack(spacing:2){
                                        ForEach(0..<13,id:\.self){j in
                                            Capsule().fill(j<n.hours ? ice:ice.opacity(0.14)).frame(width:5,height:10)
                                        }
                                    }.frame(width:101)
                                    Text("\(n.hours) h").frame(width:32,alignment:.trailing)
                                }.foregroundStyle(n.low<Double(m.data.limit) ? coral:.white).frame(height:18)
                            }
                        }.monospacedDigit()
                    HStack{
                        Text("Warn below").bold()
                        Spacer()
                        adjust(-1)
                        Text(degrees(Double(m.data.limit))+"C").bold().frame(width:54)
                        adjust(1)
                    }
                    Divider().overlay(ice.opacity(0.4))
                    HStack{
                        Text("Cold spell checklist").font(.system(size:16,weight:.bold,design:.serif))
                        Spacer()
                        if !m.data.chores.isEmpty {
                            Text("\(m.data.chores.filter{$0.done}.count) of \(m.data.chores.count)").foregroundStyle(ice)
                        }
                    }
                    HStack{
                        TextField("Add a job for each cold spell",text:$m.data.draft).textFieldStyle(.plain).onSubmit{m.data.add()}.glass()
                        Button("Add"){m.data.add()}.glass().disabled(m.data.draft.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                    }.disabled(!m.ready)
                    ScrollView{
                        VStack(spacing:4){
                            ForEach(m.data.chores){job in
                                HStack {
                                    Button{
                                        if let i=m.data.chores.firstIndex(where:{$0.id==job.id}){m.data.chores[i].done.toggle()}
                                    }label:{
                                        HStack{
                                            Image(systemName:job.done ? "checkmark.square.fill":"square").foregroundStyle(ice)
                                            Text(job.text).foregroundStyle(job.done ? ice:.white).multilineTextAlignment(.leading)
                                            Spacer()
                                        }.frame(minHeight:30).contentShape(Rectangle())
                                    }
                                    Button{m.data.chores.removeAll{$0.id==job.id}}label:{Image(systemName:"trash").frame(width:24,height:22)}.accessibilityLabel("Remove job")
                                }
                            }
                            ForEach(m.data.suggestions,id:\.self){ title in
                                Button {
                                    m.data.suggest(title)
                                } label:{
                                    HStack {
                                        Image(systemName:"plus.circle")
                                        Text(title)
                                        Spacer()
                                        Text("Add").font(.system(size:12,weight:.medium))
                                    }.padding(.horizontal,9).frame(height:m.data.place == nil ? 36:29)
                                        .background(ice.opacity(0.09),in:RoundedRectangle(cornerRadius:7))
                                        .foregroundStyle(ice)
                                }.disabled(!m.ready)
                            }
                        }
                    }.frame(minHeight:36)
                }
            }.padding(.horizontal,18).padding(.bottom,12)
        }.buttonStyle(.plain).font(.system(size:14)).foregroundStyle(.white)
            .background(LinearGradient(colors:[Color(red:0.11,green:0.29,blue:0.39),navy],startPoint:.topLeading,endPoint:.bottomTrailing))
    }
    func adjust(_ by:Int)->some View {
        Button(by<0 ? "−":"＋"){
            m.data.limit+=by
            let date=m.now
            m.data.prepare(date)
        }.glass().disabled(!(-40...10).contains(m.data.limit+by) || !m.ready)
    }
}
extension View {
    func glass()->some View {
        self.padding(.horizontal,11).frame(height:29).background(ice.opacity(0.13),in:RoundedRectangle(cornerRadius:8))
            .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(ice.opacity(0.36)))
    }
}
