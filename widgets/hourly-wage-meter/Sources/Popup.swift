import SwiftUI
import DockMagicKit

struct PayPopup:View {
    let c:PopupContext
    @ObservedObject var book = Book.shared
    var body:some View {
        Group {
            if c.isPreview {
                if c.previewState == .loading || c.previewState == .failed { waiting(c.previewState == .failed) }
                else if c.previewState == .empty { Page(l:.constant(Ledger()),t:nil) }
                else { Page(l:.constant(example),t:sample(c.previewExample == "After hours")) }
            } else if book.ready {
                VStack(spacing:4) {
                    Tick(ledger:book.ledger,visible:true) { Page(l:$book.ledger,t:$0) }
                    if book.failed { Button("Save failed • Retry"){ book.save() } }
                }
            } else { waiting(book.failed) }
        }.font(.custom("Georgia",size:14)).foregroundStyle(ink)
        .padding(20).frame(maxWidth:.infinity,maxHeight:.infinity).background(paper)
        .environment(\.colorScheme,.light).tint(rust)
    }
    func waiting(_ failed:Bool)->some View {
        VStack(spacing:14) {
            Pan(count:0).frame(width:120,height:82)
            Text("Earnings Ticker").font(.custom("Georgia-Bold",size:25))
            Text(failed ? "Couldn’t read your saved ledger." : "Opening your ledger…")
            if failed { Button("Retry"){ Task { await book.load() } } }
        }
    }
}
struct Page:View {
    @Binding var l:Ledger
    let t:Tally?
    func rule()->some View { Rectangle().fill(rust.opacity(0.42)).frame(height:1) }
    func heading(_ s:String)->some View { Text(s).font(.custom("Georgia-Bold",size:17)) }
    func field(_ label:String,_ binding:Binding<String>)->some View {
        TextField("",text:Binding(get:{binding.wrappedValue},set:{binding.wrappedValue=String($0.prefix(48))}),prompt:Text(label).foregroundColor(ink.opacity(0.64)))
            .accessibilityLabel(label).textFieldStyle(.plain).padding(7)
            .background(.white.opacity(0.54),in:RoundedRectangle(cornerRadius:6))
    }
    func time(_ b:Binding<Int>)->some View {
        HStack(spacing:1) {
            Picker("Hour",selection:Binding(get:{b.wrappedValue/60},set:{b.wrappedValue=$0*60+b.wrappedValue%60})) {
                ForEach(0..<24,id:\.self){Text(String(format:"%02d",$0)).tag($0)}
            }.frame(width:53)
            Text(":")
            Picker("Minute",selection:Binding(get:{b.wrappedValue%60},set:{b.wrappedValue=b.wrappedValue/60*60+$0})) {
                ForEach(0..<60,id:\.self){Text(String(format:"%02d",$0)).tag($0)}
            }.frame(width:53)
        }.labelsHidden()
    }
    var hint:String {
        if l.pay.isEmpty { return "Enter your pay and choose your working hours." }
        if Ledger.number(l.pay) == nil { return "Enter positive pay under one trillion, up to two decimals." }
        if l.start == l.end { return "Choose different start and finish times." }
        if !l.days.contains(true) { return "Select at least one workday." }
        return l.monthly ? "Monthly pay is split across this month’s scheduled hours." : "Totals use your current schedule, starting Monday each week."
    }
    func total(_ label:String,_ amount:Double?)->some View {
        VStack(alignment:.leading,spacing:4) {
            Text(label).italic().foregroundStyle(rust)
            Text(amount.map{l.money($0)} ?? "—").font(.custom("Georgia-Bold",size:21)).minimumScaleFactor(0.5)
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
    var body:some View {
        VStack(alignment:.leading,spacing:7) {
            HStack {
                Text("Earnings Ticker").font(.custom("Georgia-Bold",size:23))
                Spacer()
                Text(t.map{$0.active ? "On shift" : "Off shift"} ?? "Set up your ledger").italic().foregroundStyle(rust)
            }
            rule()
            HStack {
                Pan(count:t?.nuggets ?? 0).frame(width:105,height:79)
                VStack(alignment:.leading,spacing:2) {
                    Text("Today").italic().foregroundStyle(rust)
                    Text(t.map{l.money($0.today)} ?? "Set your pay").font(.custom("Georgia-Bold",size:31)).minimumScaleFactor(0.4).frame(height:37)
                    Text(t.map{l.money($0.hourly)+" per hour  •  "+l.money($0.chunk)+" per nugget"} ?? "Your earnings will appear here.").font(.custom("Georgia",size:12)).minimumScaleFactor(0.84)
                }
            }
            HStack { total("This week",t?.week); total("This month",t?.month) }
            rule()
            heading("Pay & hours")
            HStack {
                field("Pay amount",$l.pay)
                Picker("Currency",selection:$l.currency) {
                    ForEach(["USD","EUR","GBP","VND","JPY","CAD","AUD","INR"],id:\.self){Text($0)}
                }.labelsHidden().frame(width:75)
                Picker("Pay period",selection:$l.monthly) {
                    Text("Hourly").tag(false)
                    Text("Monthly").tag(true)
                }.pickerStyle(.segmented).labelsHidden().frame(width:152)
            }
            HStack {
                Text("From")
                time($l.start)
                Text("to")
                time($l.end)
                if l.end < l.start { Text("next day").font(.custom("Georgia-Italic",size:12)) }
            }
            HStack(spacing:5) {
                ForEach(0..<7,id:\.self) { i in
                    Button { l.days[i].toggle() } label:{
                        Text(["Mon","Tue","Wed","Thu","Fri","Sat","Sun"][i])
                            .frame(maxWidth:.infinity,minHeight:27)
                            .foregroundStyle(l.days[i] ? Color.white : ink)
                            .background(l.days[i] ? rust : .white.opacity(0.4),in:RoundedRectangle(cornerRadius:5))
                    }.buttonStyle(.plain).accessibilityValue(l.days[i] ? "Working" : "Off")
                }
            }
            Text(hint).font(.custom("Georgia-Italic",size:12)).minimumScaleFactor(0.85).foregroundStyle(rust)
            rule()
            heading("How much work?")
            HStack {
                field("Something you want",$l.item)
                field("Price in "+l.currency,$l.price).frame(width:148)
            }
            Text(t.map{l.duration($0.hourly)} ?? "Set your pay to calculate work time.")
                .font(.custom("Georgia-Bold",size:15)).foregroundStyle(rust)
        }.lineLimit(1)
    }
}
