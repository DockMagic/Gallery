import SwiftUI
import DockMagicKit
extension View {
    func frost(_ active:Bool = false)->some View {
        self.padding(.horizontal,9).frame(height:30)
            .foregroundStyle(active ? deep : Color.white)
            .background(active ? ice : deep.opacity(0.65),in:RoundedRectangle(cornerRadius:9))
            .overlay(RoundedRectangle(cornerRadius:9).stroke(.white.opacity(0.32)))
    }
}
struct Panel:View {
    let c:PopupContext
    @ObservedObject var log = Journal.shared
    @State private var history = false
    @State private var deleting:Int?
    @State private var dragScale:GaugeScale?
    var d:Int {log.today}
    var b:Book {
        guard c.isPreview else {return log.book}
        if c.previewState == .empty {return Book()}
        var sample = Book.example(d)
        if c.previewExample == "Dragging in inches" {
            sample.inches = true
            sample.draft = "1.35"
        }
        return sample
    }
    var error:String? {c.isPreview ? (c.previewState == .failed ? "Couldn’t read saved data. Log protected.":nil):log.error}
    var ready:Bool {c.isPreview ? c.previewState != .failed && c.previewState != .loading:log.ready}
    func field(_ label:String,_ value:String,_ width:CGFloat,_ set:@escaping(inout Book,String)->Void)->some View {
        TextField(label,text:Binding(get:{value},set:{new in log.change{set(&$0,String(new.prefix(64)))}}))
            .textFieldStyle(.plain).multilineTextAlignment(.center).frame(width:width).frost().accessibilityLabel(label)
    }
    var body:some View {
        VStack(spacing:12){
            HStack {
                Image(systemName:"cloud.rain.fill").foregroundStyle(ice)
                Text("Rain Tally").font(.system(size:23,weight:.bold,design:.serif))
                Spacer()
                if ready {
                    Button(history ? "Back to gauges":"Reading log"){history.toggle();deleting = nil}.frost()
                }
            }
            if let error {
                HStack{
                    Text(error).foregroundStyle(gold)
                    Button("Retry"){if ready {log.save()} else {Task{await log.load()}}}.frost()
                }
            }
            if !ready {
                Spacer()
                Tube(level:0,preview:true).frame(width:47,height:130)
                Text(error == nil ? "Loading readings":"Saved readings unavailable")
                Spacer()
            } else if history {list}
            else {
                ScrollView(.vertical,showsIndicators:false){
                    VStack(spacing:12){
                        summary
                        weeks
                        editor
                        settings
                    }.padding(1)
                }
            }
        }.padding(18).frame(width:c.size.width,height:c.size.height)
        .font(.system(size:13,weight:.semibold,design:.rounded)).monospacedDigit()
        .foregroundStyle(.white).buttonStyle(.plain)
        .background{Fence().overlay(LinearGradient(colors:[deep.opacity(0.74),deep.opacity(0.05),deep.opacity(0.9)],startPoint:.top,endPoint:.bottom))}
        .task{if !c.isPreview {await log.load()}}
    }
    var summary:some View {
        HStack{
            VStack(alignment:.leading){
                Text("Past 7 days · rain + watering").foregroundStyle(ice)
                Text(b.show(b.total(d))+" of "+b.show(b.goal)).font(.system(size:22,weight:.bold))
            }
            Spacer()
            VStack(alignment:.trailing){
                Text("Shortfall").foregroundStyle(gold)
                Text(b.show(b.short(d))).font(.system(size:22,weight:.bold))
            }
        }.lineLimit(1).minimumScaleFactor(0.56)
    }
    var weeks:some View {
        let peak = max(b.goal,(0..<8).map{b.total(d-$0*7)}.max() ?? 0)
        return VStack(spacing:7){
            HStack{
                Text("Weeks ending").foregroundStyle(ice)
                Spacer()
                Text("Full tube · "+b.show(peak))
            }.font(.system(size:12,weight:.medium))
            HStack(spacing:3){
                ForEach(0..<8,id:\.self){i in
                    let end = d-(7-i)*7
                    let value = b.total(end)
                    VStack(spacing:5){
                        let label = number(value/b.factor)
                        if label.count>7 {
                            ScrollView(.horizontal,showsIndicators:true){ Text(label).fixedSize() }.frame(width:49,height:16)
                        } else {
                            Text(label).lineLimit(1).minimumScaleFactor(0.76)
                        }
                        Tube(level:value/peak,preview:c.isPreview).frame(width:34,height:106)
                        Text(i==7 ? "Today":stamp(end)).font(.system(size:11,weight:.semibold))
                    }.frame(maxWidth:.infinity).foregroundStyle(i==7 ? gold:.white)
                }
            }
        }.padding(10).background(deep.opacity(0.53),in:RoundedRectangle(cornerRadius:16))
    }
    var entryGauge:some View {
        let value = (b.pending ?? 0)/b.factor
        let scale = dragScale ?? GaugeScale(inches:b.inches == true,value:value)
        let fraction = min(1,value/scale.capacity)
        let active = dragScale != nil || c.previewExample == "Dragging in inches"
        return ZStack(alignment:.topLeading){
            ForEach(0...scale.divisions,id:\.self){i in
                Text(scale.label(i)).font(.system(size:12,weight:.bold))
                    .lineLimit(1).minimumScaleFactor(0.84)
                    .frame(width:50,alignment:.trailing)
                    .position(x:25,y:190-168*CGFloat(i)/CGFloat(scale.divisions))
            }
            Tube(level:fraction,preview:c.isPreview || active,scale:scale)
                .frame(width:80,height:200).contentShape(Rectangle())
                .highPriorityGesture(DragGesture(minimumDistance:0).onChanged{v in
                    if dragScale == nil {dragScale = scale}
                    let reading = scale.reading(at:(190-Double(v.location.y))/168)
                    let text = number(reading)
                    if text != b.draft {log.change{$0.draft = text}}
                }.onEnded{_ in dragScale = nil})
                .offset(x:46)
            Text(number(value)+" "+scale.unit)
                .font(.system(size:active ? 23:20,weight:.bold,design:.rounded))
                .lineLimit(1).minimumScaleFactor(0.52)
                .frame(width:94,height:34)
                .foregroundStyle(active ? deep:gold)
                .background(active ? gold:deep,in:RoundedRectangle(cornerRadius:9))
                .overlay(RoundedRectangle(cornerRadius:9).stroke(gold.opacity(0.7)))
                .position(x:171,y:190-168*fraction)
                .allowsHitTesting(false)
        }.frame(width:220,height:208,alignment:.topLeading)
    }
    var editor:some View {
        let end = b.selected ?? d
        let invalid = b.pending == nil && !(b.draft ?? "").isEmpty
        return HStack(spacing:14){
            entryGauge
            VStack(spacing:10){
                HStack{
                    Button("Rain"){log.change{$0.watering = false}}.frost(b.watering != true)
                    Button("Watering"){log.change{$0.watering = true}}.frost(b.watering == true)
                }
                HStack{
                    Button("‹"){log.change{$0.selected = end-1}}.frost().disabled(end <= -700000).accessibilityLabel("Previous day")
                    Text(end==d ? "Today":stamp(end,"d MMM yy")).frame(width:96)
                    Button("›"){log.change{$0.selected = end+1 == d ? nil:end+1}}.frost().disabled(end>=d).accessibilityLabel("Next day")
                }
                HStack(spacing:6){
                    field("Amount",b.draft ?? "",82){$0.draft = $1}
                    ForEach(["mm","in"],id:\.self){u in
                        Button(u){log.change{$0.inches = u=="in"}}.frost(u==b.unit)
                    }
                }
                Text(invalid ? "Enter 0 or 0.01 to 1,000,000." : "Drag the gold line in "+(b.inches == true ? "0.05 in":"1 mm")+" steps or type a reading.")
                    .font(.system(size:12)).foregroundStyle(invalid ? gold:ice)
                    .multilineTextAlignment(.center).frame(height:32)
                Button("Add reading"){log.today = day();log.change{$0.add(today:day())}}.frost(true).disabled(b.pending == nil || end>d).opacity(b.pending == nil ? 0.55:1)
            }.frame(maxWidth:.infinity)
        }.padding(10).background(deep.opacity(0.69),in:RoundedRectangle(cornerRadius:16))
    }
    @ViewBuilder var settings:some View {
        HStack{
            Text("Target")
            field("Weekly target",b.goalText ?? number(b.goal),94){a,s in
                a.goalText = s
                if let n = amount(s),n>=0.01 {a.target = n}
            }
            Text("mm")
            Spacer()
            Text("Bed")
            field("Area",b.bedText ?? b.area.map(number) ?? "",94){a,s in
                a.bedText = s
                a.area = amount(s).flatMap{$0>=0.01 ? $0:nil}
            }
            Text("m²")
            Spacer()
            }
        HStack {
            Text("Water for this bed").foregroundStyle(ice)
            Spacer()
            Text((amount(b.goalText ?? "25") ?? 0)<0.01 ? "Check target":b.litres(d).map{number($0)+" litres needed"} ?? ((b.bedText ?? "").isEmpty ? "Enter area":"Check area")).foregroundStyle(gold).lineLimit(1).minimumScaleFactor(0.8)
        }
    }
    var list:some View {
        VStack {
            if b.entries.isEmpty {Text("No readings yet. Return to the gauges to add one.").padding()}
            ScrollView{
                LazyVStack{
                    ForEach(b.entries.indices.reversed(),id:\.self){i in
                        if b.entries.indices.contains(i){
                            let item = b.entries[i]
                            HStack{
                                Text(stamp(item.date,"MMM d, yyyy"))
                                Text(item.watered == true ? "Watering":"Rain").foregroundStyle(ice)
                                Spacer()
                                Text(b.show(item.mm))
                                if deleting == i {Button("Cancel"){deleting = nil}.frost()}
                                Button(deleting==i ? "Confirm":"Remove"){
                                    if deleting==i {
                                        log.change{if $0.entries.indices.contains(i){$0.entries.remove(at:i)}}
                                        deleting = nil
                                    } else {deleting = i}
                                }.frost()
                            }.padding(6).background(deep.opacity(0.68),in:RoundedRectangle(cornerRadius:10))
                        }
                    }
                }
            }
        }
    }
}
