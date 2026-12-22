import SwiftUI
import AVFoundation
import DockMagicKit

@MainActor final class Printer: ObservableObject {
    private var typing = false
    private var waiting: [CheckedContinuation<Void, Never>] = []
    func acquire() async {
        if typing {
            await withCheckedContinuation { waiting.append($0) }
        } else {
            typing = true
        }
    }
    func release() {
        if waiting.isEmpty { typing = false }
        else { waiting.removeFirst().resume() }
    }
    private lazy var player: AVAudioPlayer? = {
        // A short damped impact with a second, quieter key return.
        var wav = Data()
        func tag(_ text:String) { wav.append(contentsOf:text.utf8) }
        func number(_ n:Int,_ bytes:Int) {
            for i in 0..<bytes { wav.append(UInt8(truncatingIfNeeded:n >> (i*8))) }
        }
        tag("RIFF"); number(36+1600,4); tag("WAVEfmt "); number(16,4)
        number(1,2); number(1,2); number(22050,4); number(44100,4)
        number(2,2); number(16,2); tag("data"); number(1600,4)
        for i in 0..<800 {
            let t = Double(i % 400)
            let hit = Double.random(in:-1...1) + sin(t*0.45) + 0.6*sin(t*0.23)
            number(Int(hit * exp(-t/75) * (i < 400 ? 3200 : 1000)),2)
        }
        return try? AVAudioPlayer(data:wav)
    }()
    func strike() {
        player?.currentTime = 0
        player?.play()
    }
}

@MainActor struct DispatchRow: View {
    let item: Story
    let now: Date
    let unread, preview: Bool
    let printer: Printer
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var count = 0
    @State private var hover = false
    var model: Wire { Wire.shared }

    var body: some View {
        Button {
            if !preview { Task { await model.open(item) } }
        } label: {
            VStack(alignment:.leading,spacing:5) {
                HStack(spacing:6) {
                    Circle().fill(unread ? stamp : ink.opacity(0.22)).frame(width:7,height:7)
                    Text(item.source.uppercased()).fixedSize(horizontal:false,vertical:true)
                    Spacer(minLength:4)
                    Text(elapsed(item.date,now)).fixedSize()
                    Image(systemName:"arrow.up.right")
                }
                .font(.system(size:11,weight:.bold,design:.monospaced))
                .foregroundStyle(unread ? stamp : caseColor)
                Text(display)
                    .font(.custom(unread ? "Courier-Bold" : "Courier",size:16))
                    .lineLimit(nil).fixedSize(horizontal:false,vertical:true)
                    .frame(maxWidth:.infinity,alignment:.leading)
            }
            .padding(.vertical,12).contentShape(Rectangle())
            .background(hover ? stamp.opacity(0.065) : .clear)
            .overlay(alignment:.bottom) { Rectangle().fill(ink.opacity(0.23)).frame(height:0.7) }
        }
        .buttonStyle(.plain).onHover { hover = $0 }
        .contextMenu {
            Button("Copy link") {
                Task {
                    do { try await DM.copy(item.link) }
                    catch { model.warning = "Couldn’t copy link." }
                }
            }
        }
        .accessibilityLabel(item.title + ", " + item.source + (unread ? ", unread" : ""))
        .task(id:item.id) {
            guard !preview, !model.roll.printed.contains(item.id) else { count = item.title.count; return }
            await printer.acquire()
            defer { printer.release() }
            guard !Task.isCancelled else { return }
            if model.roll.printed.contains(item.id) { count = item.title.count; return }
            model.roll.printed.insert(item.id)
            model.save()
            if reduce || model.roll.read.contains(item.id) { count = item.title.count; return }
            for n in 1...item.title.count {
                if Task.isCancelled || model.roll.read.contains(item.id) { return }
                count = n
                if n % 4 == 1 && model.roll.sound { printer.strike() }
                try? await Task.sleep(for:.milliseconds(22))
            }
        }
    }
    var display: AttributedString {
        var full = AttributedString(item.title)
        full.foregroundColor = hover ? stamp : ink.opacity(unread ? 1 : 0.77)
        if !preview && unread && count < item.title.count {
            let cut = full.characters.index(full.startIndex,offsetBy:count)
            full[cut...].foregroundColor = .clear
        }
        return full
    }
}
