import SwiftUI

struct BenchButton: ButtonStyle {
    var primary = false
    var dark = false
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        let bevel = RoundedRectangle(cornerRadius:7)
        let wood = [Color.dye(0x794122),Color.dye(0x492315)]
        let green = [Color.dye(0x28634d),Color.dye(0x103d32)]
        let paper = [Color.dye(0xffedc5),Color.dye(0xe2b370)]
        return configuration.label
            .font(.system(size:13,weight:.semibold))
            .foregroundStyle(primary || dark ? Color.cream : Color.ink)
            .padding(.horizontal,12).frame(minHeight:32)
            .background {
                bevel.fill(.linearGradient(colors:primary ? green : dark ? wood : paper,startPoint:.top,endPoint:.bottom))
                    .overlay(bevel.strokeBorder(Color.brass.opacity(0.8),lineWidth:1))
                    .shadow(color:.black.opacity(0.55),radius:1.5,y:2)
            }
            .brightness(configuration.isPressed ? -0.1 : 0)
            .opacity(enabled ? 1 : 0.56)
            .contentShape(bevel)
    }
}

private struct PaintWell: View {
    let tint: Tincture
    let chosen: Bool
    let labelled: Bool
    var body: some View {
        VStack(spacing:1) {
            ZStack {
                Circle().fill(.linearGradient(colors:[Color.ink,.dye(0x985e34),.cream],startPoint:.top,endPoint:.bottom))
                Circle().fill(tint.color).padding(2.6)
                    .overlay(Circle().strokeBorder(.black.opacity(0.18),lineWidth:1.5).padding(2.6))
                Circle().trim(from:0.60,to:0.76).stroke(.white.opacity(0.46),style:StrokeStyle(lineWidth:1.7,lineCap:.round)).padding(5)
                if chosen {
                    Image(systemName:"checkmark").font(.system(size:12,weight:.black))
                        .foregroundStyle(tint.metal ? Color.ink : Color.white)
                }
            }
            .frame(width:labelled ? 31 : 26,height:labelled ? 31 : 26)
            if labelled {
                Text(tint.name).font(.system(size:10.5,weight:chosen ? .bold : .medium))
                    .lineLimit(1).fixedSize()
            }
        }.frame(maxWidth:.infinity,minHeight:27).contentShape(Rectangle())
    }
}

private struct Pick: View {
    let name: String
    let selected: Bool
    var sample: Arms? = nil
    var charge: Charge? = nil

    var body: some View {
        let color: Color = selected ? .cream : .ink
        HStack(spacing:4) {
            if let sample {
                FlatArms(arms:sample).frame(width:17,height:20)
            } else if let charge, charge != .none {
                charge.silhouette.applying(CGAffineTransform(translationX:8,y:8).scaledBy(x:15,y:15))
                    .fill(color,style:FillStyle(eoFill:true)).frame(width:16,height:16)
            }
            Text(name).font(.system(size:11.5,weight:.semibold)).foregroundStyle(color)
                .lineLimit(1).fixedSize()
        }
        .frame(maxWidth:.infinity,minHeight:29)
        .background {
            let shape = RoundedRectangle(cornerRadius:5)
            shape.fill(selected ? Color.lake : Color.cream.opacity(0.65))
                .overlay(shape.strokeBorder(Color.ink.opacity(0.3),lineWidth:0.85))
                .shadow(color:.ink.opacity(0.22),radius:0.6,y:1)
        }.contentShape(Rectangle())
    }
}

struct Palette: View {
    let arms: Arms?
    let change: (Arms) -> Void

    private func edit(_ apply: (inout Arms) -> Void) {
        guard var new = arms else { return }
        apply(&new)
        change(new)
    }
    private func row(_ selected: Tincture?, label: String, labelled: Bool = false, _ apply: @escaping (Tincture) -> Void) -> some View {
        HStack(spacing:0) {
            ForEach(Tincture.allCases,id:\.self) { tint in
                Button { apply(tint) } label: {
                    PaintWell(tint:tint,chosen:selected == tint,labelled:labelled)
                }
                .accessibilityLabel("\(label), \(tint.name), \(tint.kind)")
                .accessibilityAddTraits(selected == tint ? .isSelected : [])
                .help("\(label) · \(tint.name) (\(tint.kind))")
            }
        }
    }
    private func heading(_ title: String,_ note: String) -> some View {
        HStack {
            Text(title).font(.system(size:16,weight:.bold,design:.serif))
            Spacer()
            Text(note).font(.system(size:11.5,weight:.medium)).foregroundStyle(Color.lake)
        }.frame(height:19)
    }
    private var rule: some View { Rectangle().fill(Color.lake.opacity(0.26)).frame(height:1) }
    private func tip(_ string: String) -> some View {
        Text(string).font(.system(size:12,design:.serif).italic()).foregroundStyle(Color.lake)
            .frame(maxWidth:.infinity,minHeight:27,alignment:.leading)
    }

    private var divisions: some View {
        VStack(spacing:4) {
            heading("Division",arms?.divided == true ? "Second field · " + (arms?.second.name ?? "") : "Field pattern")
            HStack(spacing:5) {
                ForEach(Division.allCases,id:\.self) { d in
                    Button { edit { $0.division = d } } label: {
                        Pick(name:d.rawValue, selected:(arms?.division ?? .plain) == d,
                             sample:Arms(field:.argent,division:d,second:.azure))
                    }
                }
            }
            if let arms, arms.divided {
                row(arms.second,label:"Second field") { tint in edit { $0.paintField(tint,other:true) } }
            } else { tip("Divide the field to add a second tincture.") }
        }
    }
    private var ordinary: some View {
        VStack(spacing:4) {
            heading("Ordinary",arms?.ordinary == Ordinary.none || arms == nil ? "Optional" : arms?.band.name ?? "")
            HStack(spacing:5) {
                ForEach(Ordinary.allCases,id:\.self) { shape in
                    Button { edit { $0.choose(shape) } } label: {
                        Pick(name:shape.rawValue.capitalized,selected:(arms?.ordinary ?? .none) == shape,
                             sample:shape == .none ? nil : Arms(field:.azure,ordinary:shape,band:.or))
                    }
                }
            }
            if let arms, arms.ordinary != .none {
                row(arms.band,label:"Ordinary") { tint in edit { $0.band = tint } }
            } else { tip("An ordinary is a band across the shield.") }
        }
    }
    private var charges: some View {
        VStack(spacing:4) {
            HStack {
                heading("Charge", arms?.charge == Charge.none || arms == nil ? "Optional" : arms?.pigment.name ?? "")
                if let arms, arms.charge != .none {
                    HStack(spacing:3) {
                        ForEach(1...3,id:\.self) { n in
                            Button { edit { $0.count = n } } label: {
                                Text("\(n)").font(.system(size:12,weight:.bold)).frame(width:24,height:22)
                                    .foregroundStyle(arms.count == n ? Color.cream : Color.ink)
                                    .background(arms.count == n ? Color.lake : Color.cream,in:RoundedRectangle(cornerRadius:5))
                            }.accessibilityLabel(n == 1 ? "One charge" : "\(n) charges")
                        }
                    }
                }
            }.frame(height:22)
            HStack(spacing:5) {
                ForEach(Charge.allCases,id:\.self) { shape in
                    Button { edit { $0.add(shape) } } label: {
                        Pick(name:shape.rawValue.capitalized,selected:(arms?.charge ?? .none) == shape,charge:shape)
                    }
                }
            }
            if let arms, arms.charge != .none {
                row(arms.pigment,label:"Charge") { tint in edit { $0.pigment = tint } }
            } else { tip("A five-pointed star is called a mullet.") }
        }
    }
    var body: some View {
        VStack(spacing:8) {
            VStack(spacing:4) {
                heading("Field",arms.map { "\($0.field.name) · \($0.field.kind)" } ?? "Choose a paint to begin")
                row(arms?.field,label:"Field",labelled:true) { tint in
                    if arms == nil { change(.start(tint)) }
                    else { edit { $0.paintField(tint,other:false) } }
                }
            }
            Group {
                rule
                divisions
                rule
                ordinary
                rule
                charges
            }.disabled(arms == nil)
        }
        .buttonStyle(.plain)
        .foregroundStyle(Color.ink)
        .padding(.horizontal,17)
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .background { Vellum() }
    }
}
