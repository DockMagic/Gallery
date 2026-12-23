import SwiftUI
import DockMagicKit

struct KeyStyle:ButtonStyle {
    var hot=false
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(.system(size:12,weight:.semibold))
            .foregroundStyle(hot ? coal:.white)
            .padding(.horizontal,11).frame(height:29)
            .background(RoundedRectangle(cornerRadius:8).fill(hot ? mint:steel)
                .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(.white.opacity(0.14))))
            .opacity(configuration.isPressed ? 0.65:1)
    }
}
extension View {
    func well()->some View {
        padding(11).background(RoundedRectangle(cornerRadius:13).fill(.black.opacity(0.31))
            .overlay(RoundedRectangle(cornerRadius:13).strokeBorder(.white.opacity(0.1))))
    }
}
struct Panel:View {
    let c:PopupContext
    @ObservedObject var m=Store.shared
    @State var removing=false
    @State var feedback=""
    var data:(Shelf,String){c.isPreview ? example(c.previewState,c.previewExample=="Weigh spool"):(m.shelf,m.status)}
    var s:Shelf {data.0}
    var need:Int? {amount(s.need ?? "").flatMap{$0>0 ? $0:nil}}
    func field(_ label:String,_ binding:Binding<String>)->some View {
        VStack(alignment:.leading,spacing:4){
            Text(label).font(.system(size:12)).foregroundStyle(silver)
            TextField("",text:binding).textFieldStyle(.plain).font(.system(size:15,weight:.medium)).monospacedDigit()
                .padding(.horizontal,9).frame(height:33).background(coal,in:RoundedRectangle(cornerRadius:8))
                .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(silver.opacity(0.36)))
        }
    }
    func bind(_ key:WritableKeyPath<Draft,String>)->Binding<String>{
        Binding(get:{s.draft?[keyPath:key] ?? ""},set:{v in
            feedback=""
            m.update{$0.draft?[keyPath:key]=v}
        })
    }
    func open(_ draft:Draft?){
        removing=false;feedback=""
        m.update{$0.draft=draft}
    }
    func commit(_ r:Reel){
        removing=false;feedback=""
        m.update{$0.put(r)}
    }
    var body:some View {
        VStack(spacing:13){
            HStack {
                Text("Spool Shelf").font(.system(size:21,weight:.bold,design:.rounded))
                Spacer()
                if data.1.isEmpty {
                    if s.draft != nil {Button("Cancel"){open(nil)}}
                    else if !s.reels.isEmpty {Button("Add spool"){open(Draft())}.buttonStyle(KeyStyle(hot:true))}
                }
            }
            if !data.1.isEmpty {placeholder(data.1)}
            else if let d=s.draft {editor(d)}
            else if s.reels.isEmpty {placeholder("")}
            else {
                HStack(spacing:16){
                    field("Print weight (g)",Binding(get:{s.need ?? ""},set:{v in m.update{$0.need=v}})).frame(width:130)
                    VStack(alignment:.leading,spacing:5){
                        Text(need.map{"\(num($0+1000)) g with reserve"} ?? "10 g reserve").bold().foregroundStyle(mint)
                        Text(need != nil || (s.need ?? "").isEmpty ? "1.75 mm filament  ·  USD":"Enter 0.01–1000000 g").foregroundStyle(silver)
                    }
                    Spacer()
                }.well()
                ScrollView {
                    LazyVStack(spacing:9){
                        ForEach(s.reels){r in row(r)}
                    }
                }
            }
        }.font(.system(size:14)).foregroundStyle(.white).buttonStyle(KeyStyle())
        .padding(16).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.top)
        .background(LinearGradient(colors:[steel,coal,coal],startPoint:.topLeading,endPoint:.bottomTrailing))
    }
    func placeholder(_ state:String)->some View {
        VStack(spacing:16){
            Spacer()
            Picture(r:s.current).frame(height:165)
            Text(state.isEmpty ? "Your shelf is empty":state).font(.system(size:20,weight:.semibold))
            Text(state.isEmpty ? "Weigh a spool and enter its empty weight.\nYour first usable spool loads automatically." :
                 state=="Loading" ? "Opening your saved spools…" :
                 state=="Read error" ? "Couldn’t open the shelf. Saved data is untouched." :
                 state=="Shelf full" ? "Change too large. Shorten the entry or free space." :
                 "Changes are in memory. Retry before quitting.")
                .foregroundStyle(silver).multilineTextAlignment(.center)
            if state.isEmpty {Button("Add first spool"){open(Draft())}.buttonStyle(KeyStyle(hot:true))}
            else if state != "Loading" {
                Button(state=="Shelf full" ? "Back":"Retry"){
                    if state=="Read error"{Task{await m.load()}}
                    else if state=="Shelf full"{m.status=""}
                    else {m.save()}
                }
            }
            Spacer()
        }.frame(maxWidth:.infinity).well()
    }
    func row(_ r:Reel)->some View {
        let loaded=r.id==s.current?.id
        return HStack(spacing:12){
            VStack(spacing:4){
                Picture(r:r).frame(width:92)
                if loaded {Text("Loaded").foregroundStyle(mint).bold()}
                else if r.left>0 {Button("Load"){m.update{$0.loaded=r.id}}}
                else {Text("Empty").foregroundStyle(silver)}
            }
            VStack(alignment:.leading,spacing:6){
                HStack {
                    Text(r.title).bold().lineLimit(1)
                    Spacer()
                    Button("Edit & logs"){open(Draft(r))}.fixedSize()
                }
                Text("\(r.remaining) g left  ·  ≈ \(Int(r.metres.rounded())) m").monospacedDigit().font(.system(size:16,weight:.semibold))
                if let n=need {
                    HStack{
                        Text(r.fits(n) ? "Fits":n>r.left ? "Short":"Low reserve").foregroundStyle(r.fits(n) ? mint:.orange)
                        Text(r.cost(n)).monospacedDigit().textSelection(.enabled)
                    }.font(.system(size:13,weight:.medium))
                    if n<=r.left {
                        Button(r.fits(n) ? "Log print":"Log using reserve"){
                            var copy=r
                            if copy.change(n){commit(copy)}
                        }.buttonStyle(KeyStyle(hot:loaded))
                    }
                } else {Text("Enter grams for fit and cost").font(.caption).foregroundStyle(silver)}
            }
        }.well().overlay(RoundedRectangle(cornerRadius:13).strokeBorder(loaded ? mint.opacity(0.65):.clear))
    }
    @ViewBuilder func editor(_ d:Draft)->some View {
        let original=s.reels.first{$0.id==d.reel.id}
        if let id=d.job,let r=original,let j=r.jobs?.first(where:{$0.id==id}){
            VStack(spacing:16){
                Picture(r:r).frame(height:120)
                Text(r.title).lineLimit(2)
                Text("Recorded \(num(j.grams)) g · \(j.date.formatted(date:.abbreviated,time:.shortened))").foregroundStyle(silver)
                if j.archived==true {Text("Logged before reweighing. Changes affect history only.").foregroundStyle(silver)}
                field("Correct print weight (g)",bind(\.usage))
                if !feedback.isEmpty {Text(feedback).foregroundStyle(.orange)}
                if removing {
                    Button(j.archived==true ? "Confirm delete":"Confirm delete and return \(num(j.grams)) g"){correct(r,id,0)}
                } else {
                    HStack{
                        Button("Delete print"){removing=true}
                        Button("Save correction"){
                            if let n=amount(d.usage),n>0 {correct(r,id,n)}
                            else {feedback="Enter a positive weight."}
                        }.buttonStyle(KeyStyle(hot:true))
                    }
                }
            }.well()
        } else {
            ScrollView {
                VStack(alignment:.leading,spacing:11){
                    HStack{
                        Picture(r:d.result ?? d.reel).frame(width:88)
                        VStack(alignment:.leading){
                            HStack {
                                ForEach(Resin.allCases,id:\.self){a in
                                    Button(a.rawValue){m.update{$0.draft?.reel.material=a}}.buttonStyle(KeyStyle(hot:a==d.reel.material))
                                }
                            }
                            field("Colour name",bind(\.reel.name))
                        }
                    }
                    HStack(spacing:8){
                        ForEach(inks.indices,id:\.self){i in
                            Button{m.update{$0.draft?.reel.hue=i}}label:{
                                Circle().fill(inks[i]).frame(width:24,height:24)
                                .overlay(Circle().strokeBorder(.white.opacity(0.4)))
                                .padding(3).overlay(Circle().strokeBorder(i==d.reel.hue ? .white:.clear,lineWidth:2))
                            }.buttonStyle(.plain).accessibilityLabel(["Mint","Orange","Pink","Blue","Yellow","Purple","Green","White","Grey","Black"][i])
                        }
                    }
                    HStack{field("Empty spool (g)",bind(\.empty));field("Weighed now (g)",bind(\.gross))}
                    HStack{field("Original filament (g)",bind(\.weight));field("Spool price (USD)",bind(\.price))}
                    if let r=d.result {
                        if let old=original, !(old.jobs ?? []).isEmpty,old.left != r.left || old.capacity != r.capacity {
                            Text("Reweighing keeps past prints as history only.").foregroundStyle(silver)
                        }
                        HStack{
                            Text("\(r.remaining) g left · ≈ \(Int(r.metres.rounded())) m").foregroundStyle(mint)
                            Spacer()
                            Button("Save spool"){commit(r)}.buttonStyle(KeyStyle(hot:true))
                        }
                    } else {
                        Text("Name the colour and fill all weights and price (0–1000000, up to two decimals). Net weight must fit a positive original weight.").foregroundStyle(silver).font(.caption)
                    }
                    if let r=original {
                        if removing {
                            HStack{
                                Button("Keep"){removing=false}
                                Button("Confirm delete spool and logs"){m.update{v in
                                    v.reels.removeAll{$0.id==r.id}
                                    if v.loaded==r.id {v.loaded=nil}
                                    v.draft=nil
                                };removing=false}
                            }
                        } else {Button("Delete spool"){removing=true}}
                        Divider()
                        Text("Print log").bold()
                        if (r.jobs ?? []).isEmpty {Text("No prints logged yet.").foregroundStyle(silver)}
                        ForEach(r.jobs ?? []){j in
                            HStack{
                                Text(j.date.formatted(date:.abbreviated,time:.shortened))
                                Spacer()
                                Text("\(num(j.grams)) g · \(r.cost(j.grams))")
                                if d.result?.title==r.title && d.result?.left==r.left && d.result?.price==r.price && d.result?.hue==r.hue && d.result?.tare==r.tare && d.result?.capacity==r.capacity {
                                    Button("Edit"){var x=Draft(r);x.job=j.id;x.usage=num(j.grams);open(x)}
                                } else {Text("Save first")}
                            }.font(.caption)
                        }
                    }
                }.well()
            }
        }
    }
    func correct(_ r:Reel,_ id:UUID,_ n:Int){
        var copy=r
        if copy.change(n,id:id){commit(copy)}
        else {feedback="This would put the spool outside its weight range. Check the current weight first."}
    }
}
