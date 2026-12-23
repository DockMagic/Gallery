import SwiftUI
import DockMagicKit

struct KeyCap: ButtonStyle {
    var active = false
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(.system(size:12,weight:.semibold))
            .padding(.horizontal,10).frame(height:28)
            .foregroundStyle(active ? ink : .white)
            .background(RoundedRectangle(cornerRadius:7).fill((active ? mint : steel).gradient)
                .shadow(color:.black.opacity(0.65),radius:1,y:1))
            .opacity(!enabled ? 0.45 : c.isPressed ? 0.72 : 1)
    }
}
struct Rocker: View {
    let on: Bool
    @Environment(\.accessibilityReduceMotion) var still
    var body: some View {
        ZStack {
            Capsule().fill(ink).overlay(Capsule().strokeBorder(steel))
            Text(on ? "On" : "Off").font(.system(size:11,weight:.bold)).offset(x:on ? -10 : 10)
            Circle().fill((on ? mint : Color.gray).gradient).frame(width:18,height:18)
                .offset(x:on ? 15 : -15).animation(still ? nil : .easeInOut(duration:0.2),value:on)
        }.frame(width:56,height:26)
    }
}

struct Console: View {
    let p: Plan
    let status: String?
    @ObservedObject var store: Store
    @State var deleting: UUID?
    let gain: String?
    var tint: Color { p.high ? amber : mint }
    func update(_ transform:(inout Plan)->Void) {
        var next = store.plan
        transform(&next)
        store.change(next)
    }
    func field(_ label:String,_ key:WritableKeyPath<Plan,String>,_ hint:String = "—") -> some View {
        VStack(alignment:.leading,spacing:4) {
            Text(label).font(.system(size:11,weight:.medium)).foregroundStyle(.white.opacity(0.8))
            TextField(hint,text:Binding(get:{p[keyPath:key]},set:{ value in update { $0[keyPath:key] = value } }))
                .textFieldStyle(.plain).font(.system(size:14,weight:.medium,design:.monospaced))
                .padding(.horizontal,8).frame(height:29)
                .background(RoundedRectangle(cornerRadius:6).fill(ink).overlay(RoundedRectangle(cornerRadius:6).strokeBorder(steel)))
        }
    }
    var message: String {
        if store.unsaved { return "Changes not saved" }
        if p.high { return "⚠ Load exceeds 80% of rated watts" }
        if p.energy == nil || number(p.rating) == nil { return "Enter positive battery capacity and rated watts." }
        if p.usable == nil { return "Efficiency must be over 0 to 100%. Health is 0–100%." }
        return display(p.usable ?? 0)+" Wh usable  ·  "+display(p.load)+" W of "+p.rating+" W"
    }
    var body: some View {
        VStack(spacing:12) {
            HStack {
                Image(systemName:"power").foregroundStyle(mint)
                Text("Backup Watts").font(.system(size:17,weight:.semibold))
                Spacer()
                ForEach(0..<12,id:\.self) { _ in Capsule().fill(ink).frame(width:4,height:14) }
            }
            HStack(spacing:14) {
                VStack(spacing:3) {
                    Battery(runtime:p.runtime,tint:tint).frame(width:80,height:34)
                    Text("0–120 min").font(.system(size:11,weight:.medium))
                }
                VStack(alignment:.leading,spacing:2) {
                    Text("EST. RUNTIME").font(.caption)
                    HStack(spacing:6) {
                        Text(p.runtime.map { minutes($0)+" min" } ?? "—").font(.system(size:28,weight:.bold,design:.rounded))
                        if let gain { GainBadge(text:gain,size:16) }
                    }
                }
                Spacer()
                VStack(alignment:.trailing,spacing:2) {
                    Text("LOAD").font(.caption)
                    Text(status == nil ? display(p.load)+" W" : "—").font(.system(size:23,weight:.semibold,design:.rounded))
                }
            }.lineLimit(1).minimumScaleFactor(0.55).monospacedDigit().foregroundStyle(tint)
                .padding(14).background(RoundedRectangle(cornerRadius:10).fill(ink).overlay(RoundedRectangle(cornerRadius:10).strokeBorder(steel)))
            if let status {
                Spacer()
                Battery(runtime:nil,tint:status == "Error" ? amber : mint).frame(width:144,height:70)
                Text(status == "Error" ? "Couldn’t read your saved setup" : "Loading your setup")
                if status == "Error" {
                    Text("Saved data has been left untouched.")
                    Button("Retry") { Task { await store.load() } }
                }
                Spacer()
            } else {
                HStack {
                    Text(message).foregroundStyle(store.unsaved ? amber : tint).lineLimit(1).minimumScaleFactor(0.85)
                    Spacer()
                    if store.unsaved { Button("Retry") { store.change(p) } }
                    else { Button("Wh"){ update { $0.indirect = false } }.buttonStyle(KeyCap(active:!p.indirect))
                        Button("V × Ah"){ update { $0.indirect = true } }.buttonStyle(KeyCap(active:p.indirect)) }
                }
                HStack {
                    if p.indirect { field("Volts",\.volts); field("Ah",\.ah) }
                    else { field("Capacity (Wh)",\.wh) }
                    field("Rated W",\.rating)
                    field("Efficiency %",\.efficiency)
                    field("Health %",\.health)
                }
                Text("Runtime is an estimate. Heavy loads can shorten it further.")
                    .foregroundStyle(.white.opacity(0.76)).frame(maxWidth:.infinity,alignment:.leading)
                Divider()
                HStack {
                    Text("Devices").font(.system(size:15,weight:.semibold))
                    Spacer()
                    Text(p.load == 0 && !p.devices.isEmpty ? "All devices off" : "Switch off to compare").foregroundStyle(mint)
                }
                if p.devices.isEmpty {
                    VStack(spacing:6) {
                        Image(systemName:"powerplug.fill").font(.title2).foregroundStyle(mint)
                        Text("Add your first device below").font(.system(size:14,weight:.medium))
                    }.frame(maxWidth:.infinity,maxHeight:.infinity).background(ink.opacity(0.65),in:RoundedRectangle(cornerRadius:8))
                } else {
                    ScrollView {
                        LazyVStack(spacing:5) {
                            ForEach(p.devices) { device in row(device) }
                        }
                    }
                }
                HStack(alignment:.bottom) {
                    field(p.editing == nil ? "New device" : "Edit device",\.draft.name,"Device name")
                    field("Watts",\.draft.watts).frame(width:90)
                    if p.editing != nil || !p.draft.name.isEmpty || !p.draft.watts.isEmpty { Button(p.editing == nil ? "Clear" : "Cancel"){ update { $0.clear() } } }
                    Button(p.editing == nil ? "Add device" : "Save"){ update { $0.commit() } }
                        .buttonStyle(KeyCap(active:true)).disabled(!p.canSave)
                }
                if !p.draft.watts.isEmpty && number(p.draft.watts) == nil { Text("Use positive watts from 0.000001 to 1 billion.").foregroundStyle(amber) }
            }
        }.font(.system(size:12)).buttonStyle(KeyCap()).tint(mint).padding(18)
            .frame(maxWidth:.infinity,maxHeight:.infinity).background(Case(radius:16))
            .environment(\.colorScheme,.dark)
    }
    func row(_ d:Device) -> some View {
        HStack {
            Button {
                var next = store.plan
                let gained = next.flip(d.id)
                store.change(next, gained:gained)
            } label: { Rocker(on:d.on) }
                .buttonStyle(.plain).accessibilityLabel(d.name + (d.on ? " on" : " off"))
            Text(d.name).font(.system(size:14,weight:.medium)).lineLimit(1).help(d.name)
            Spacer()
            Text(display(number(d.watts) ?? 0)+" W").monospacedDigit().fixedSize()
            if deleting == d.id {
                Button("Keep"){ deleting = nil }
                Button("Delete?"){ update { $0.remove(d.id) }; deleting = nil }
            } else {
                Button("Edit"){ update { $0.editing = d.id; $0.draft = Device(name:d.name,watts:d.watts) } }
                    .disabled(p.editing != nil || !p.draft.name.isEmpty || !p.draft.watts.isEmpty)
                Button { deleting = d.id } label: { Image(systemName:"trash").foregroundStyle(amber) }.accessibilityLabel("Delete device")
            }
        }.padding(6).background(ink.opacity(d.on ? 0.85 : 0.4),in:RoundedRectangle(cornerRadius:8))
    }
}
