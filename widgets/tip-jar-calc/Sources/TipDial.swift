import DockMagicKit
import SwiftUI
import Combine

struct TipDial: DockWidget {
    let id = "tip-dial"
    let name = "Tip Dial"
    let symbol = "phone.fill"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var popupSizing: PopupSizing {
        let s = CGSize(width: 380,height: 548)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c: TileContext) -> some View { DialTile(c:c) }
    func popup(_ c: PopupContext) -> some View { DialPopup(c:c) }
}

struct Check: Codable, Equatable {
    var bill = ""
    var rate = 18
    var people = 1
    var roundUp = false
    static func parse(_ raw:String) -> Int? {
        let s = raw.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !s.isEmpty, s.count <= 18, s.allSatisfy({ "0123456789.,".contains($0) }) else { return nil }
        var whole = s, fraction = ""
        if let i = s.lastIndex(where:{ $0 == "." || $0 == "," }) {
            let tail = String(s[s.index(after:i)...])
            if tail.count <= 2 {
                whole = String(s[..<i])
                fraction = tail
                if whole.contains(s[i]) { return nil }
            }
        }
        if whole.contains(".") && whole.contains(",") { return nil }
        let groups = whole.components(separatedBy:CharacterSet(charactersIn:".,"))
        if groups.count > 1 {
            guard (1...3).contains(groups[0].count), groups.dropFirst().allSatisfy({$0.count == 3}) else { return nil }
        }
        let digits = groups.joined()
        guard !digits.isEmpty || !fraction.isEmpty, let n = Int("0"+digits), n <= 99999999 else { return nil }
        return n*100 + (Int((fraction+"00").prefix(2)) ?? 0)
    }
    var amounts: (tip:Int,total:Int,each:Int)? {
        guard let cents = Self.parse(bill) else { return nil }
        let base = cents + (cents*rate+50)/100
        let total = roundUp ? ((base+100*people-1)/(100*people))*100*people : base
        return (total-cents,total,(total+people/2)/people)
    }
    var encoded:String { String(decoding:(try? JSONEncoder().encode(self)) ?? Data(),as:UTF8.self) }
    static func restore(_ s:String) -> Check? {
        guard let a = try? JSONDecoder().decode(Self.self,from:Data(s.utf8)),
              (1...99).contains(a.people),(0...50).contains(a.rate) else { return nil }
        return a
    }
}
func money(_ cents:Int?) -> String {
    guard let cents else { return "—" }
    return "\(cents/100)." + String(format:"%02d",cents%100)
}
final class DialStore: ObservableObject {
    static let shared = DialStore()
    @Published var check = Check() {
        didSet {
            guard ready, check != oldValue else { return }
            retrySave()
        }
    }
    func retrySave() {
        let snapshot = check.encoded, previous = saving
        saving = Task { @MainActor in
            await previous?.value
            do { try await DM.storageSet("tip-dial",snapshot); failed = false }
            catch { failed = true }
        }
    }

    private var saving:Task<Void,Never>?
    @Published var ready = false
    @Published var failed = false
    init() { reload() }
    func reload() {
        failed = false
        Task { @MainActor in
            do {
                if let s = try await DM.storageGet("tip-dial") {
                    guard let value = Check.restore(s) else { failed = true; return }
                    check = value
                }
                ready = true
            } catch { failed = true }
        }
    }
    func display(_ preview:Bool,_ state:PreviewState) -> Check {
        if !preview { return check }
        switch state {
        case .loading,.empty,.failed: return Check()
        default: return Check(bill:"86.50",people:3)
        }
    }
}

private let ink = Color(red:0.19,green:0.135,blue:0.10)
private let red = Color(red:0.63,green:0.19,blue:0.105)
private let paper = Color(red:1,green:0.975,blue:0.88)
private let tan = Color(red:0.69,green:0.55,blue:0.37)
private let cream = Color(red:0.95,green:0.88,blue:0.73)
private let shell = LinearGradient(colors:[paper,cream,Color(red:0.87,green:0.77,blue:0.59)],startPoint:.topLeading,endPoint:.bottomTrailing)
private let brass = LinearGradient(colors:[tan,paper,tan,ink],startPoint:.topLeading,endPoint:.bottomTrailing)

struct Wheel: View {
    let d:CGFloat
    var large = false
    var body:some View {
        ZStack {
            Circle().fill(brass)
            Circle().fill(ink).padding(d*0.021)
            Circle().fill(shell).padding(d*0.038)
                .shadow(color:.black.opacity(0.5),radius:d*0.012,y:d*0.014)
            ForEach(0..<10,id:\.self) { i in
                let a = Double(i*32+52)*Double.pi/180
                ZStack {
                    Circle().fill(LinearGradient(colors:[.black,ink,ink.opacity(0.85)],startPoint:.top,endPoint:.bottom))
                        .overlay(Circle().stroke(brass,lineWidth:d*0.009))
                    if large {
                        Text("\(i*5)").font(.system(size:15,weight:.bold,design:.serif)).foregroundStyle(paper)
                    }
                }.frame(width:d*0.15,height:d*0.15)
                 .offset(x:cos(a)*d*0.357,y:sin(a)*d*0.357)
            }
            Circle().fill(ink).padding(d*0.24)
            Circle().fill(brass).padding(d*0.253)
            Circle().fill(paper).padding(d*0.27)
        }.frame(width:d,height:d)
    }
}
struct DialTile: View {
    let c:TileContext
    @ObservedObject var store = DialStore.shared
    var body:some View {
        let check = store.display(c.isPreview,c.previewState)
        let amount = check.amounts?.each
        let h = c.size.height, w = c.size.width
        let diameter = min(h-9,w-63)
        let showWheel = w > h*1.55 && diameter >= 28
        let available = w - (showWheel ? diameter+3 : 0) - 15
        let small = h < 35 || available < 36
        let value = tileNumber(amount,available)
        HStack(spacing:2) {
            if showWheel {
                Wheel(d:diameter).rotationEffect(.degrees(c.isPopupOpen ? 32 : c.isHovered ? 15 : 0))
            }
            VStack(spacing:0) {
                if !small {
                    Text(amount == nil ? "Tip Dial" : "Each").font(.system(size:min(13,max(10,min(available/4.2,h*0.21))),weight:.bold,design:.serif)).foregroundStyle(red)
                }
                if amount != nil {
                    Text(value).font(.system(size:max(11,min(h*0.43,available/(CGFloat(value.count)*0.61))),weight:.bold,design:.rounded)).monospacedDigit().fontWidth(available < CGFloat(value.count)*6.5 ? .compressed : .standard).minimumScaleFactor(0.92).padding(.horizontal,2)
                } else if small {
                    Image(systemName:"phone.fill").font(.system(size:h*0.52))
                } else {
                    Image(systemName:"phone.fill").font(.system(size:h*0.33))
                }
            }.frame(maxWidth:.infinity,maxHeight:.infinity)
            .background(paper,in:RoundedRectangle(cornerRadius:5))
            .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(tan,lineWidth:1))
        }.foregroundStyle(ink).padding(4)
        .frame(width:w,height:h)
        .background(shell,in:RoundedRectangle(cornerRadius:min(12,h/4)))
        .overlay(RoundedRectangle(cornerRadius:min(12,h/4)).strokeBorder(c.isPopupOpen ? red : c.isHovered ? .white : tan,lineWidth:c.isPopupOpen || c.isHovered ? 2 : 1))
        .scaleEffect(c.isPressed ? 0.92 : 1)
        .animation(.easeOut(duration:0.16),value:c.isHovered)
        .tileValue(amount == nil ? "Enter a bill" : "Each \(money(amount))")
    }
    func tileNumber(_ n:Int?,_ width:CGFloat)->String {
        guard let n else { return "" }
        let s = money(n)
        if CGFloat(s.count)*4.9 <= width { return s }
        let units = (n+50)/100
        if units < 1000 { return "\(units)" }
        let divisor = units >= 1000000 ? 1000000 : 1000
        let suffix = divisor == 1000 ? "K" : "M"
        return String(format:width >= 39 ? "%.1f" : "%.0f",Double(units)/Double(divisor))+suffix
    }
}

struct Turn {
    var last:Double?
    var remainder = 0.0
    mutating func next(_ angle:Double,_ current:Int)->Int {
        let delta = angle - (last ?? angle)
        last = angle
        remainder += atan2(sin(delta),cos(delta))*180 / .pi
        let steps = Int(remainder/6)
        remainder -= Double(steps)*6
        return min(50,max(0,current+steps))
    }
}

struct DialPopup: View {
    let c:PopupContext
    @ObservedObject var store = DialStore.shared
    @State private var turn = Turn()
    @State private var rotation = 0.0
    @Environment(\.accessibilityReduceMotion) var reduce
    @FocusState private var typing:Bool
    var check:Check { store.display(c.isPreview,c.previewState) }
    var loading:Bool { c.isPreview ? c.previewState == .loading : !store.ready && !store.failed }
    var failed:Bool { c.isPreview ? c.previewState == .failed : store.failed }
    var body:some View {
        VStack(spacing:0) {
            HStack {
                Image(systemName:"phone.fill").foregroundStyle(red)
                Text("Tip Dial").font(.system(size:23,weight:.bold,design:.serif))
                Spacer()
                Button("Reset") { store.check = Check(); typing = true }
                    .disabled(!store.ready).font(.system(size:13,weight:.semibold))
            }.frame(height:32)
            HStack {
                Text("Bill").font(.headline)
                Spacer()
                TextField("Enter amount",text:c.isPreview ? .constant(check.bill) : $store.check.bill)
                    .lineLimit(1).focused($typing).textFieldStyle(.plain).multilineTextAlignment(.trailing)
                    .font(.system(size:22,weight:.medium,design:.monospaced))
                    .padding(.horizontal,10).frame(width:248,height:40)
                    .background(paper,in:RoundedRectangle(cornerRadius:6))
                    .overlay(RoundedRectangle(cornerRadius:6).stroke(typing ? red : tan,lineWidth:1.5))
            }.frame(height:54).disabled(!store.ready && !c.isPreview)
            dial.frame(height:250).disabled(!store.ready && !c.isPreview)
            Group {
                if failed {
                    Button(store.ready ? "Save failed · Retry" : "Couldn’t load · Retry") {
                        if !store.ready { store.reload() }
                        else { store.retrySave() }
                    }
                } else if loading { Text("Loading last bill") }
                else if !check.bill.isEmpty && check.amounts == nil { Text("Enter up to 8 digits and 2 decimal places") }
                else { Text("Drag to turn  ·  Tap a number to set the tip") }
            }.font(.system(size:13,weight:.medium)).foregroundStyle(red).frame(height:24)
            HStack {
                Text("People")
                step("minus","Remove one person") { store.check.people -= 1 }.disabled(check.people <= 1)
                Text("\(check.people)").monospacedDigit().frame(width:24)
                step("plus","Add one person") { store.check.people += 1 }.disabled(check.people >= 99)
                Spacer()
                Toggle("Round up",isOn:c.isPreview ? .constant(false) : $store.check.roundUp)
                    .toggleStyle(.switch).tint(red).controlSize(.small)
                    .help("Round each share up to a whole unit and add the extra to the tip")
            }.font(.system(size:14,weight:.semibold)).frame(height:54).disabled(!store.ready && !c.isPreview)
            receipt
        }.padding(.horizontal,20).frame(maxWidth:.infinity,maxHeight:.infinity)
        .buttonStyle(.plain).foregroundStyle(ink).environment(\.colorScheme,.light)
        .background(shell)
        .disabled(!c.isPreview && !store.ready && !failed)
        .sensoryFeedback(.alignment, trigger: check.rate)
        .onAppear { typing = !c.isPreview }
    }
    func step(_ icon:String,_ label:String,_ action:@escaping ()->Void)->some View {
        Button(action:action) {
            Image(systemName:icon).font(.system(size:13,weight:.bold)).frame(width:28,height:28)
                .background(shell,in:Circle()).overlay(Circle().stroke(tan))
                .shadow(color:ink.opacity(0.22),radius:1,y:1)
        }.accessibilityLabel(label)
    }
    var receipt:some View {
        let a = check.amounts
        return VStack(spacing:5) {
            HStack { Text("Tip"); Spacer(); Text(money(a?.tip)) }
            HStack { Text("Total"); Spacer(); Text(money(a?.total)) }
            HStack {
                Text("Each").font(.system(size:18,weight:.bold,design:.serif))
                Spacer()
                Text(money(a?.each)).font(.system(size:28,weight:.bold,design:.monospaced)).minimumScaleFactor(0.72).lineLimit(1)
            }.foregroundStyle(red)
        }.font(.system(size:15,weight:.medium,design:.monospaced))
        .padding(.horizontal,16).frame(height:100)
        .background(paper,in:RoundedRectangle(cornerRadius:7))
        .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(tan,lineWidth:2))
    }
    var dial:some View {
        ZStack {
            Wheel(d:238,large:true).rotationEffect(.degrees(rotation))
                .shadow(color:ink.opacity(0.42),radius:4,y:4)
                .contentShape(Circle())
                .gesture(DragGesture(minimumDistance:0).onChanged { g in
                    typing = false
                    let p = g.location
                    guard hypot(p.x-119,p.y-119)>60 else { turn.last = nil; return }
                    let rate = turn.next(atan2(p.y-119,p.x-119),check.rate)
                    if rate != check.rate {
                        let delta = Double(rate-check.rate)*6
                        withAnimation(reduce ? nil : .easeOut(duration:0.055)) { rotation += delta }
                        select(rate)
                    }
                }.onEnded { g in
                    if hypot(g.translation.width,g.translation.height)<4 && rotation == 0 {
                        for i in 0..<10 {
                            let a = Double(i*32+52)*Double.pi/180
                            if hypot(g.location.x-119-85*cos(a),g.location.y-119-85*sin(a)) < 22 { select(i*5) }
                        }
                    }
                    turn = Turn()
                    withAnimation(reduce ? nil : .spring(response:0.47,dampingFraction:0.77)) { rotation = 0 }
                })
            Capsule().fill(brass).frame(width:23,height:14).shadow(radius:2,y:2)
                .rotationEffect(.degrees(17)).offset(x:110,y:34).allowsHitTesting(false)
            VStack(spacing:1) {
                Text("TIP").tracking(2).font(.system(size:11,weight:.bold))
                Text("\(check.rate)%").font(.system(size:29,weight:.bold,design:.serif)).foregroundStyle(red)
                HStack(spacing:6) {
                    step("minus","Decrease tip") { select(check.rate-1) }.disabled(check.rate == 0)
                    step("plus","Increase tip") { select(check.rate+1) }.disabled(check.rate == 50)
                }
            }
        }
    }
    func select(_ rate:Int) {
        guard rate != check.rate, (0...50).contains(rate) else { return }
        store.check.rate = rate
    }
}
