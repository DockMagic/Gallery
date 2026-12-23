import SwiftUI
import DockMagicKit

struct Rocker: View {
    let on: Bool
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius:6).fill(ink.gradient)
                .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(.black,lineWidth:2))
            let paint = on ? amber : Color(white:0.72)
            RoundedRectangle(cornerRadius:4)
                .fill(LinearGradient(colors:[paint,paint.opacity(0.75)],startPoint:.top,endPoint:.bottom))
                .overlay(RoundedRectangle(cornerRadius:4).strokeBorder(.white.opacity(0.4)))
                .overlay {
                    VStack(spacing:3) {
                        Text(on ? "ON" : "OFF")
                            .font(.system(size:11,weight:.heavy,design:.rounded))
                            .foregroundStyle(.black)
                        ForEach(0..<3) { _ in
                            Capsule().fill(.black.opacity(0.48)).frame(width:22,height:1.5)
                                .shadow(color:.white.opacity(0.6),radius:0,y:1)
                        }
                    }
                }
                .frame(width:36,height:48)
                .shadow(color:.black.opacity(0.8),radius:2,y:2)
                .offset(y:on ? -7:7)
                .animation(reduce ? nil : .spring(response:0.19,dampingFraction:0.64),value:on)
        }.frame(width:44,height:66)
    }
}

private struct Door: View {
    private var screw: some View {
        Circle().fill(LinearGradient(colors:[.white,.gray],startPoint:.top,endPoint:.bottom))
            .overlay(Capsule().fill(ink).frame(width:8,height:2))
            .overlay(Circle().strokeBorder(ink.opacity(0.85)))
            .frame(width:12,height:12)
            .shadow(color:.black.opacity(0.45),radius:1,y:1)
    }
    var body: some View {
        let rim = RoundedRectangle(cornerRadius:11)
        rim.fill(LinearGradient(colors:[Color(white:0.58),Color(white:0.90),
            Color(white:0.69),Color(white:0.78),Color(white:0.53)],
            startPoint:.topLeading,endPoint:.bottomTrailing))
            .overlay(rim.strokeBorder(.black,lineWidth:4))
            .overlay(rim.inset(by:4).strokeBorder(.white.opacity(0.65),lineWidth:1))
            .overlay {
                VStack {
                    HStack { screw.rotationEffect(.degrees(-32)); Spacer(); screw.rotationEffect(.degrees(16)) }
                    Spacer()
                    HStack { screw.rotationEffect(.degrees(39)); Spacer(); screw.rotationEffect(.degrees(-61)) }
                }.padding(10)
            }.accessibilityHidden(true)
    }
}

struct Panel: View {
    let c: PopupContext
    @ObservedObject private var store = PanelStore.shared
    @State private var draft: String?
    @State private var numeric = true
    @State private var copied = false
    @State private var copyError = false
    @FocusState private var focus: Bool?
    private var shown: (Mode,Phase) {
        c.isPreview ? example(c.previewState,c.previewExample) : (store.mode,store.phase)
    }
    private func apply(_ value: Mode) {
        draft = nil
        copyError = false
        copied = false
        store.set(value)
    }
    private func field(_ digits: Bool) -> some View {
        let mode = shown.0
        let binding = Binding<String>(get:{
            if numeric == digits, let draft { return draft }
            return digits ? mode.number : mode.symbols
        },set:{ text in
            copied = false
            numeric = digits
            if let m = Mode(text), (m.number == text.trimmingCharacters(in:.whitespacesAndNewlines)) == digits {
                apply(m)
            } else { draft = String(text.prefix(32)) }
        })
        let displayNumber = digits && focus != true && !(numeric && draft != nil)
        return HStack {
            Text(digits ? "Octal":"Symbolic").font(.system(size:12,weight:.medium)).foregroundStyle(.white.opacity(0.8))
            TextField(digits ? "644":"rw-r--r--",text:binding).textFieldStyle(.plain)
                .font(.system(size:digits ? 26:20,weight:.bold,design:.monospaced))
                .foregroundStyle(displayNumber ? Color.clear : phosphor)
                .contentShape(Rectangle())
                .focused($focus,equals:digits)
                .accessibilityLabel(digits ? "Octal permissions":"Symbolic permissions")
                .multilineTextAlignment(.trailing).lineLimit(1)
                .overlay(alignment:.trailing) {
                    if digits {
                        RollingDigits(value:mode.number)
                            .font(.system(size:26,weight:.bold,design:.monospaced))
                            .opacity(displayNumber ? 1 : 0).allowsHitTesting(false).accessibilityHidden(true)
                    }
                }.foregroundStyle(phosphor)
        }.padding(.horizontal,12).frame(height:46).background(.black.opacity(0.62),in:RoundedRectangle(cornerRadius:8))
        .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(focus == digits ? amber:.white.opacity(0.18)))
    }
    private func bank(_ m: Mode) -> some View {
        Grid(horizontalSpacing:0,verticalSpacing:7) {
            GridRow {
                Image(systemName:"bolt.fill").foregroundStyle(ink.opacity(0.6))
                ForEach(0..<3) { col in
                    Text(Mode.actions[col].capitalized + " " + String(4 >> col)).frame(width:74)
                }
                Text("Sum").frame(width:44)
            }.font(.system(size:12,weight:.bold))
            ForEach(0..<3) { row in
                Divider()
                GridRow {
                    Text(Mode.roles[row].uppercased())
                        .font(.system(size:14,weight:.bold,design:.monospaced)).tracking(1)
                        .foregroundStyle(.white).frame(width:76,height:26)
                        .background(ink.gradient,in:RoundedRectangle(cornerRadius:2))
                        .shadow(color:.black.opacity(0.45),radius:1,y:1)
                        .rotationEffect(.degrees(row == 1 ? 1 : -1))
                        .frame(width:84)
                    ForEach(0..<3) { col in
                        let i = row*3+col
                        Button { focus = nil; apply(m.flipped(i)) } label: { Rocker(on:m.enabled(i)) }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Mode.roles[row]+" "+Mode.actions[col])
                            .accessibilityValue(m.enabled(i) ? "On":"Off")
                    }
                    RollingDigits(value:String((m.bits >> (6-3*row)) & 7))
                        .font(.system(size:26,weight:.bold,design:.monospaced))
                        .foregroundStyle(phosphor).frame(width:36,height:42)
                        .clipped()
                        .background(LinearGradient(colors:[.black,ink,.black],startPoint:.top,endPoint:.bottom))
                        .clipShape(RoundedRectangle(cornerRadius:5))
                        .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(
                            LinearGradient(colors:[.black,.white.opacity(0.8)],startPoint:.top,endPoint:.bottom),lineWidth:2))
                }
            }
        }.padding(.horizontal,10).padding(.top,23).padding(.bottom,23).frame(maxWidth:.infinity)
        .foregroundStyle(ink).environment(\.colorScheme,.light)
        .background(Door())
        .shadow(color:.black.opacity(0.22),radius:2,y:2)
    }
    var body: some View {
        let (m,p) = shown
        VStack(spacing:12) {
            HStack {
                Image(systemName:"bolt.fill").foregroundStyle(ink).frame(width:24,height:24).background(amber,in:RoundedRectangle(cornerRadius:5))
                Text("Permission Breakers").font(.system(size:17,weight:.semibold))
                Spacer()
                if m.warning {
                    Label("Others can write",systemImage:"exclamationmark.triangle.fill")
                        .font(.system(size:12,weight:.bold)).padding(5).foregroundStyle(ink).background(amber,in:Capsule())
                }
            }
            if p == .loading || p == .failed || p == .damaged {
                Spacer()
                Image(systemName:p == .loading ? "hourglass":"exclamationmark.triangle").font(.largeTitle).foregroundStyle(amber)
                Text(p == .loading ? "Loading saved permissions" : "Couldn’t read the saved mode.")
                if p != .loading {
                    Button("Try again") { Task { await store.load() } }
                    if p == .damaged { Button("Reset to 644") { apply(Mode()) } }
                }
                Spacer()
            } else {
                HStack { field(true).frame(width:130); field(false) }
                bank(m)
                HStack(spacing:8) {
                    Text("Presets").font(.system(size:13,weight:.medium))
                    ForEach(["600","644","755","700"],id:\.self) { num in
                        Button { focus = nil; if let mode = Mode(num) { apply(mode) } } label: {
                            Text(num).font(.system(size:15,weight:.bold,design:.monospaced))
                                .frame(maxWidth:.infinity).frame(height:30)
                                .foregroundStyle(m.number == num ? ink:.white)
                                .background(m.number == num ? amber:.white.opacity(0.12),in:RoundedRectangle(cornerRadius:6))
                        }.buttonStyle(.plain)
                    }
                }
                VStack(alignment:.leading,spacing:4) {
                    if draft != nil {
                        Text(numeric ? "Enter three digits from 0 to 7." : "Use nine letters or dashes in rwxrwxrwx order.")
                            .foregroundStyle(amber)
                    } else if p == .unsaved {
                        Button("Mode not saved. Retry") { apply(m) }.foregroundStyle(amber)
                    } else {
                        Text(m.sentence).fixedSize(horizontal:false,vertical:true)
                    }
                }.font(.system(size:14)).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.leading)
                Button {
                    Task {
                    do { try await DM.copy(m.command)
                    guard store.mode == m else { return }
                    copyError = false
                    copied = true
                    } catch { copied = false; copyError = true }
                    }
                } label: {
                    HStack {
                        Image(systemName:copied ? "checkmark":"doc.on.doc")
                        Text(copyError ? "Copy failed. Retry" : copied ? "Copied":"Copy")
                        Text(m.command).monospaced()
                    }.font(.system(size:15,weight:.bold)).foregroundStyle(ink)
                        .frame(maxWidth:.infinity).frame(height:40).background(amber,in:RoundedRectangle(cornerRadius:8))
                }.buttonStyle(.plain).disabled(draft != nil).opacity(draft == nil ? 1:0.45)
            }
        }.padding(16).frame(maxWidth:.infinity,maxHeight:.infinity).foregroundStyle(.white).background(steel)
    }
}
