import SwiftUI
import DockMagicKit

struct DailySpendPopup:View {
    let c: PopupContext
    @ObservedObject var ledger = Ledger.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    @State var editing = false
    @FocusState var focused:Bool
    var b:Book { ledger.face(c.isPreview,c.previewState,c.previewExample) }
    var setup:Bool { editing || b.allowance == 0 }
    var valid:Bool { cents(setup ? b.setting : b.draft) != nil && (setup || b.purchases.count < 5000) }
    func submit() {
        ledger.sync()
        guard valid else { return }
        if setup {
            ledger.book.allowance = cents(b.setting)!
            editing = false
        } else {
            ledger.book.log()
            ledger.pulse += 1
        }
        focused = true
    }
    var body:some View {
        VStack(spacing:12) {
            HStack {
                Text(ledger.failed ? "Storage unavailable" : (c.previewState == .loading || (!c.isPreview && !ledger.ready) ? "Loading Daily Spend" : "Daily Spend")).font(roundFont(21,.heavy))
                Spacer()
                if b.allowance > 0 {
                    Button {
                        if !editing && b.setting.isEmpty { ledger.book.setting = money(b.allowance) }
                        editing.toggle()
                        focused = true
                    } label:{
                        Label(editing ? "Back" : "Allowance",systemImage:editing ? "arrow.left" : "slider.horizontal.3")
                            .padding(.horizontal,11).frame(height:29).background(blush,in:Capsule())
                    }.foregroundStyle(berry)
                }
            }.frame(height:30)
            hero
            VStack(spacing:10) {
                if setup {
                    HStack {
                        Text("Daily allowance").font(roundFont(16))
                        Spacer()
                        Text("USD").foregroundStyle(berry)
                    }
                    Toggle("Roll unused money to tomorrow",isOn:$ledger.book.roll).toggleStyle(.switch).tint(berry).frame(height:29)
                } else {
                    HStack(spacing:5) {
                        ForEach(icons.indices,id:\.self) { i in
                            Button { ledger.book.selected = i; focused = true } label:{
                                Image(systemName:icons[i]).font(.system(size:16,weight:.semibold))
                                    .frame(maxWidth:.infinity).frame(height:35)
                                    .foregroundStyle(i == b.selected ? .white : berry)
                                    .background(i == b.selected ? berry : blush,in:Circle())
                            }.help(names[i]).accessibilityLabel(names[i])
                        }
                    }
                }
                HStack(spacing:8) {
                    HStack {
                        Text("$").foregroundStyle(berry)
                        TextField(setup ? "Daily amount" : "Amount",text:setup ? $ledger.book.setting : $ledger.book.draft)
                            .textFieldStyle(.plain).focused($focused).onSubmit(submit)
                    }.font(roundFont(17)).padding(.horizontal,12).frame(height:42)
                    .background(.white,in:RoundedRectangle(cornerRadius:14))
                    .overlay(RoundedRectangle(cornerRadius:14).strokeBorder(focused ? pink : blush,lineWidth:1.5))
                    Button(action:submit) {
                        Text(setup ? "Set limit" : "Log spend").font(roundFont(15))
                            .frame(width:113,height:42).background(berry,in:RoundedRectangle(cornerRadius:14)).foregroundStyle(.white)
                    }.disabled(!valid)
                }
                HStack {
                    if !valid && !(setup ? b.setting : b.draft).isEmpty {
                        Text(!setup && b.purchases.count >= 5000 ? "Daily entry limit reached" : "Enter 0.01 to 999999999 with up to two decimals.")
                    } else if setup {
                        Text("Your limit applies today and each day after.")
                    } else if let last = b.purchases.last {
                        Text(names[last.icon] + "  ·  $" + money(last.sum))
                        Spacer()
                        Button("Undo last") { ledger.sync(); _ = ledger.book.purchases.popLast() }.foregroundStyle(berry)
                    } else { Text("Choose an icon and enter your first purchase.") }
                    Spacer(minLength:0)
                }.font(roundFont(12,.semibold)).frame(height:22)
            }.frame(height:128)
            week
        }.font(roundFont(13)).foregroundStyle(ink).buttonStyle(.plain).environment(\.colorScheme,.light)
        .padding(16).frame(maxWidth:.infinity,maxHeight:.infinity).background(paper)
        .disabled(c.previewState == .loading || !c.isPreview && !ledger.ready)
        .onAppear { if !c.isPreview { ledger.sync(); focused = true } }
        .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)) { _ in if !c.isPreview { ledger.sync() } }
    }
    var token:some View {
                ZStack {
                    Circle().fill(gold.gradient).overlay(Circle().strokeBorder(.yellow,lineWidth:2))
                    Image(systemName:"star.fill").foregroundStyle(.white).font(.system(size:11))
                }.frame(width:22,height:22)
                .keyframeAnimator(initialValue:CGFloat(0),trigger:reduce ? 0 : ledger.pulse) { v,k in
                    v.scaleEffect(1-k).offset(y:-36+25*k).opacity(Double(1-k))
                } keyframes: { _ in
                    CubicKeyframe(1,duration:0.27)
                    LinearKeyframe(1,duration:0.2)
                    CubicKeyframe(0,duration:0.26)
                }
    }
    var detail:String {
        let base = "$" + money(b.allowance) + " daily"
        if b.extra == 0 { return base }
        return base + " + $" + money(b.extra) + " carried"
    }
    var hero:some View {
        HStack(spacing:12) {
            ZStack {
                Pig(thin:b.left < 0,pulse:ledger.pulse).frame(width:78,height:78).offset(y:11)
                token
            }.frame(width:88,height:100)
            VStack(alignment:.leading,spacing:3) {
                if b.allowance == 0 {
                    Text("Welcome").foregroundStyle(berry)
                    Text("Set your limit").font(roundFont(26,.heavy))
                    Text("Start with a daily allowance.")
                } else {
                    Text(b.left < 0 ? "Thin  ·  Over today" : "Plump  ·  Left today").foregroundStyle(berry)
                    Text("$"+money(abs(b.left))).font(roundFont(34,.heavy)).monospacedDigit().minimumScaleFactor(0.36)
                    Text(detail).font(roundFont(12)).lineLimit(2)
                }
            }.lineLimit(1).frame(maxWidth:.infinity,alignment:.leading)
        }.padding(.horizontal,12).frame(height:108)
        .background(LinearGradient(colors:[blush,Color(red:1,green:0.89,blue:0.76)],startPoint:.leading,endPoint:.trailing),in:RoundedRectangle(cornerRadius:22))
    }
    var week:some View {
        let sums = (0..<7).map { $0 == 6 ? b.spent : b.past[b.date-6+$0,default:0] }
        let peak = max(1,sums.max()!)
        let weekday = Calendar.current.component(.weekday,from:Date())
        return VStack(spacing:8) {
            HStack {
                Text("Last 7 days").font(roundFont(16))
                Spacer()
                Text("$"+money(sums.reduce(0,+))+" spent").foregroundStyle(berry)
            }
            HStack(alignment:.bottom,spacing:2) {
                ForEach(0..<7,id:\.self) { i in
                    let count = Int(ceil(Double(sums[i])*9/Double(peak)))
                    VStack(spacing:5) {
                        Text("$"+short(sums[i],limit:5)).font(roundFont(11)).minimumScaleFactor(0.92)
                        ZStack(alignment:.bottom) {
                            Ellipse().fill(ink.opacity(0.09)).frame(width:32,height:8)
                            ForEach(0..<count,id:\.self) { j in
                                Coin().offset(y:-CGFloat(j)*6-2)
                            }
                        }.frame(height:66,alignment:.bottom)
                        Text(i == 6 ? "Today" : ["Sun","Mon","Tue","Wed","Thu","Fri","Sat"][(weekday+i)%7])
                            .font(roundFont(11)).foregroundStyle(i == 6 ? berry : ink)
                    }.frame(maxWidth:.infinity).help("$"+money(sums[i]))
                }
            }
        }.padding(12).frame(height:168).background(.white.opacity(0.87),in:RoundedRectangle(cornerRadius:20))
    }
}
struct Coin:View {
    var body:some View {
        ZStack(alignment:.top) {
            RoundedRectangle(cornerRadius:5).fill(LinearGradient(colors:[.orange,gold,.yellow,gold,.orange],startPoint:.leading,endPoint:.trailing)).frame(width:29,height:12)
            Ellipse().fill(Color(red:1,green:0.87,blue:0.43)).overlay(Ellipse().strokeBorder(.white.opacity(0.75),lineWidth:1)).frame(width:29,height:8)
            Ellipse().strokeBorder(gold,lineWidth:1).frame(width:21,height:5).offset(y:1.5)
        }
    }
}

