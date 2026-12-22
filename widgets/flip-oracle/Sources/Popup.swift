import SwiftUI
import DockMagicKit

struct FairTossPopup: View {
    let c: PopupContext
    @ObservedObject var model = TossModel.shared
    var b: Ledger {
        c.isPreview ? (c.previewState == .empty || c.previewState == .loading ? Ledger() : Ledger.example(c.previewExample)) : model.book
    }
    func field(_ side:Bool) -> some View {
        HStack(spacing:6) {
            Coin(side:side,design:b.design).frame(width:32,height:32)
            TextField(side ? "Tails" : "Heads", text:Binding(get:{ side ? b.second : b.first },set:{
                if side { model.book.second = Ledger.clean($0) }
                else { model.book.first = Ledger.clean($0) }
            })).textFieldStyle(.plain).font(.system(size:14,weight:.medium))
        }.padding(7).background(.white.opacity(0.08),in:RoundedRectangle(cornerRadius:10))
    }
    var body: some View {
        let busy = model.launch != nil && !c.isPreview
        let loading = c.isPreview ? c.previewState == .loading : !model.ready
        let failed = model.error && !c.isPreview
        VStack(alignment:.leading,spacing:12) {
            HStack {
                Text("Fair Toss").font(.system(size:20,weight:.bold,design:.serif))
                Spacer()
                if failed {
                    Button("Retry " + (model.ready ? "saving" : "loading")) { if model.ready { model.save() } else { model.load() } }
                } else if !b.rolls.isEmpty && !busy {
                    Button { model.book.rolls.removeLast() } label: { Label("Undo toss",systemImage:"arrow.uturn.backward") }.buttonStyle(.plain).foregroundStyle(gold)
                }
            }.frame(height:26)
            HStack(spacing:16) {
                ZStack {
                    Ellipse().fill(.black.opacity(0.6)).frame(width:90,height:10).blur(radius:4).offset(y:58)
                    FlyingCoin(book:b,launch:c.isPreview ? nil : model.launch,diameter:114,headroom:0.22).offset(y:6)
                }.frame(width:130)
                VStack(alignment:.leading,spacing:8) {
                    Text(busy ? "In the air" : b.rolls.isEmpty ? "Pick a side" : "Latest result").foregroundStyle(.white.opacity(0.75))
                    Text(loading ? (failed ? "Unavailable" : "Loading") : busy ? "Flipping" : b.rolls.isEmpty ? "Ready" : b.label(b.side))
                        .font(.system(size:31,weight:.bold,design:.serif)).foregroundStyle(gold).lineLimit(1).minimumScaleFactor(0.36)
                    Button { model.flip() } label: {
                        Text("Toss coin").font(.system(size:15,weight:.bold)).foregroundStyle(Color.black.opacity(0.84))
                            .frame(maxWidth:.infinity).frame(height:34).background(gold,in:Capsule())
                    }.buttonStyle(.plain).keyboardShortcut(.defaultAction).disabled(loading || busy)
                }
            }.frame(height:132)
            VStack(alignment:.leading,spacing:6) {
                HStack {
                    Text("Side labels").bold()
                    Spacer()
                    Text("Up to 12 characters").foregroundStyle(.white.opacity(0.68))
                }
                HStack { field(false); field(true) }
            }.disabled(loading || busy)
            VStack(alignment:.leading,spacing:6) {
                Text("Coin design").bold()
                HStack(spacing:8) {
                    ForEach(0..<3) { i in
                        Button { model.book.design = i } label: {
                            HStack(spacing:4) {
                                Coin(side:false,design:i).frame(width:28,height:28)
                                Text(designs[i]).font(.system(size:13,weight:.medium))
                            }.frame(maxWidth:.infinity).frame(height:42)
                                .background(.white.opacity(i == b.design ? 0.13 : 0.04),in:RoundedRectangle(cornerRadius:10))
                                .overlay { RoundedRectangle(cornerRadius:10).strokeBorder(i == b.design ? gold : .clear) }
                        }.buttonStyle(.plain)
                    }
                }
            }.disabled(loading || busy)
            let history = busy ? Array(b.rolls.dropLast()) : b.rolls
            VStack(alignment:.leading,spacing:6) {
                HStack {
                    Text("Recent tosses").bold()
                    Spacer()
                    if !history.isEmpty {
                        let n = Ledger(rolls:history).streak
                        Text("Streak  \(n)\(n == 4096 ? "+" : "")").bold().foregroundStyle(gold)
                    }
                }
                if history.isEmpty {
                    Text(loading ? (failed ? "Retry to load your tosses." : "Loading your tosses") : "Your last four tosses will appear here.")
                        .foregroundStyle(.white.opacity(0.72)).frame(maxWidth:.infinity).frame(height:52)
                        .background(.white.opacity(0.05),in:RoundedRectangle(cornerRadius:10))
                } else {
                    HStack(spacing:4) {
                        ForEach(Array(history.suffix(4).reversed().enumerated()),id:\.offset) { i, side in
                            VStack(spacing:1) {
                                Coin(side:side,design:b.design).frame(width:32,height:32)
                                Text(b.label(side)).font(.system(size:13,weight:.medium)).lineLimit(1).minimumScaleFactor(0.8)
                            }.frame(width:82,height:52).foregroundStyle(i == 0 ? gold : .white)
                        }
                    }
                }
            }
        }.font(.system(size:13)).foregroundStyle(.white).padding(18)
            .frame(width:c.size.width,height:c.size.height,alignment:.topLeading).background(Velvet())
    }
}
