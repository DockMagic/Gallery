import DockMagicKit
import SwiftUI

struct Console: View {
    let c: PopupContext
    @ObservedObject private var model = Mixer.shared
    @State private var editing = false
    @FocusState private var naming: Bool
    private let names = ["Rain","Ocean","Fan","Static","Train"]
    private let icons = ["cloud.rain.fill","water.waves","fan.fill","waveform","tram.fill"]
    private var on: Bool { c.isPreview ? c.previewState != .empty : model.playing }
    private var mix: MixSettings {
        guard c.isPreview else { return model.settings }
        var sample = MixSettings()
        if c.previewState != .empty {
            if c.previewExample == "Ocean" { sample.levels = [0,98,0,4,0] }
            sample.draft = c.previewExample == "Ocean" ? "Open sea" : "Rainy afternoon"
            if c.previewExample == "Long name" {
                sample.draft = "Warm waves under the willow tree"
                sample.levels = [100,100,100,100,100]
            }
            sample.save()
            sample.end = Date(timeIntervalSince1970: 1832)
        }
        return sample
    }
    private var rain: Double { Double(mix.levels[0])/100 }
    private var sea: Double { Double(mix.levels[1])/100 }
    var body: some View {
        VStack(spacing: 0) {
            header.frame(height: 54)
            instruments.frame(height: 96)
            HStack(spacing: 0) {
                ForEach(0..<5,id: \.self) { i in
                    Fader(name: names[i],icon: icons[i],level: mix.levels[i]) { level in
                        model.edit { $0.levels[i] = level }
                    }
                }
            }.padding(.vertical,14)
            controls.frame(height: 99)
        }
        .padding(.horizontal,16).padding(.top,4).padding(.bottom,16)
        .foregroundStyle(Color.ink)
        .background(Alloy())
        .clipShape(RoundedRectangle(cornerRadius: 7))
        .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(Color.white.opacity(0.54),lineWidth: 1))
        .shadow(color: .black.opacity(0.84),radius: 2,y: 2)
        .padding(14)
        .background(Walnut())
        .overlay(RoundedRectangle(cornerRadius: 15).strokeBorder(.white.opacity(0.24),lineWidth: 1))
        .frame(width: c.size.width,height: c.size.height)
        .task {
            if !c.isPreview {
                await model.load()
                editing = !model.settings.draft.isEmpty
            }
        }
    }
    private var header: some View {
        HStack(spacing: 12) {
            Text("Cafe Mixer").font(.system(size: 25, weight: .black).width(.condensed)).italic().tracking(-0.35)
            VStack(spacing: 3) {
                ForEach(0..<3,id: \.self) { i in
                    Rectangle().fill(i == 0 ? Color(0xe55f27) : i == 1 ? Color(0xba3f1c) : Color(0x74301d)).frame(height: 2)
                }
            }
            HStack(spacing: 6) {
                Circle().fill(on ? Color(0xff4c14) : Color(0x654339))
                    .overlay(Circle().strokeBorder(Color.ink,lineWidth: 1))
                    .shadow(color: Color.signal.opacity(on ? 0.72 : 0),radius: 3)
                    .frame(width: 10,height: 10)
                Text(on ? (mix.levels.allSatisfy { $0 == 0 } ? "SILENT" : "PLAYING") : "PAUSED")
                    .font(.system(size: 11,weight: .heavy)).tracking(1)
            }
            Button { model.toggle() } label: { Transport(playing: on,size: 38) }
                .buttonStyle(.plain).keyboardShortcut("p",modifiers: .command)
                .accessibilityLabel(on ? "Pause mix" : "Play mix")
        }
    }
    private var instruments: some View {
        HStack(spacing: 9) {
            dial(5,"L")
            Coast(rain: rain)
                .overlay {
                    if on && !c.isPreview && (sea > 0 || rain > 0) {
                        DMAnimation(c, fps: 12) { seconds in
                            Water(rain: rain,sea: sea,time: seconds)
                        }
                    } else {
                        Water(rain: rain,sea: sea,time: 0)
                    }
                }
                .modifier(WindowRim())
            dial(6,"R")
        }
    }
    private func dial(_ i: Int,_ label: String) -> some View {
        Dial(side: label)
            .overlay {
                if on && !c.isPreview {
                    DMAnimation(c, fps: 9) { _ in
                        Needle(value: model.meters.value(i))
                    }
                } else {
                    Needle(value: on ? MeterReading.sample.value(i) : 0)
                }
            }.modifier(WindowRim()).frame(width: 126)
    }
    private var controls: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                if !c.isPreview, let message = model.message {
                    Button(message) {
                        model.message = nil
                        if !model.ready { Task { await model.load() } }
                        else { model.persist() }
                    }.buttonStyle(.plain)
                    Spacer()
                } else if editing || c.previewExample == "Save mix" {
                    nameForm
                } else {
                    Image(systemName: "slider.horizontal.3").foregroundStyle(Color.amber).frame(width: 20)
                    if mix.favorites.isEmpty {
                        Text("No saved mixes").foregroundStyle(Color.ivory.opacity(0.84))
                    } else {
                        Menu {
                            ForEach(mix.favorites,id: \.name) { item in
                                Button(item.name) { model.edit { $0.levels = item.levels } }
                            }
                            Divider()
                            Menu("Delete mix") {
                                ForEach(mix.favorites,id: \.name) { item in
                                    Button(item.name,role: .destructive) { model.edit { $0.favorites.removeAll { $0.name == item.name } } }
                                }
                            }
                        } label: {
                            Text(mix.matching ?? "Load mix").lineLimit(1).truncationMode(.middle)
                        }.menuStyle(.borderlessButton).frame(maxWidth: 260, alignment: .leading)
                    }
                    Spacer(minLength: 0)
                    Button("Save mix") { editing = true; naming = true }
                        .buttonStyle(KeyStyle(lit: true)).fixedSize().disabled(!model.ready && !c.isPreview)
                }
            }.frame(height: 46)
            Rectangle().fill(Color.ivory.opacity(0.16)).frame(height: 1)
            HStack(spacing: 8) {
                Image(systemName: "moon.fill").foregroundStyle(Color.amber).frame(width: 20)
                if let end = mix.end {
                    if c.isPreview {
                        Text(c.previewExample == "Long name" ? "1:30:00" : "30:32")
                    } else {
                        TimelineView(.periodic(from: .now,by: 1)) { t in
                            Text(MixSettings.remaining(until: end,now: t.date)).monospacedDigit()
                                .accessibilityLabel("Sleep timer remaining")
                        }
                    }
                } else { Text("Sleep timer") }
                Spacer(minLength: 0)
                ForEach([15,30,60,90],id: \.self) { minutes in
                    Button("\(minutes)m") { model.sleep(minutes) }.buttonStyle(KeyStyle())
                }
                Button("Off") { model.sleep(nil) }.buttonStyle(KeyStyle(lit: mix.end != nil))
            }.frame(height: 46)
        }
        .font(.system(size: 13,weight: .semibold))
        .foregroundStyle(Color.ivory)
        .padding(.horizontal,14)
        .frame(maxWidth: .infinity,maxHeight: .infinity)
        .background(LinearGradient(colors: [Color(0x24211f),Color(0x35312c)],startPoint: .top,endPoint: .bottom),in: RoundedRectangle(cornerRadius: 7))
        .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(.black.opacity(0.72),lineWidth: 1.5))
        .shadow(color: .white.opacity(0.84),radius: 0.6,y: 1)
    }
    @ViewBuilder private var nameForm: some View {
        TextField("Mix name",text: Binding(get: { mix.draft },set: { name in model.edit { $0.draft = String(name.prefix(32)) } }))
            .textFieldStyle(.plain).focused($naming).onSubmit { store() }
            .padding(7).background(.black.opacity(0.48),in: RoundedRectangle(cornerRadius: 4))
        Button(mix.find(mix.draft) == nil ? "Save" : "Replace") { store() }
            .buttonStyle(KeyStyle(lit: true)).disabled(MixSettings.clean(mix.draft).isEmpty)
        Button("Cancel") {
            model.edit { $0.draft = "" }
            editing = false
        }.buttonStyle(KeyStyle())
    }
    private func store() {
        guard !MixSettings.clean(mix.draft).isEmpty else { return }
        model.edit { $0.save() }
        editing = false
    }
}

struct KeyStyle: ButtonStyle {
    var lit = false
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size: 12,weight: .bold))
            .foregroundStyle(lit ? Color(0x291607) : .ivory)
            .padding(.horizontal,10).frame(height: 27)
            .background(LinearGradient(colors: lit ? [Color(0xffc060),Color(0xf08d34)] : [Color(0x625d55),Color(0x433f38)],startPoint: .top,endPoint: .bottom),in: RoundedRectangle(cornerRadius: 4))
            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(.white.opacity(0.22),lineWidth: 1))
            .shadow(color: .black,radius: 0.8,y: configuration.isPressed ? 0 : 2)
            .offset(y: configuration.isPressed ? 1 : 0)
            .opacity(enabled ? 1 : 0.55)
    }
}
