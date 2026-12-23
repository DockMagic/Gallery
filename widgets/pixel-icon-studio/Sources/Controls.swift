import SwiftUI

func face(_ size: CGFloat, _ weight: Font.Weight = .bold) -> Font {
    .system(size: size, weight: weight, design: .rounded)
}
let muted = Color(rgb: 0x5D5961)
let shell = Color(rgb: 0xEAE2D3)
let sand = Color(rgb: 0xA99F94)

struct KeyStyle: ButtonStyle {
    var tint: Color = cream
    var down = false
    var radius: CGFloat = 8
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration: Configuration) -> some View {
        let sunk = configuration.isPressed || down
        configuration.label
            .foregroundStyle(ink)
            .offset(y: sunk ? 1.3 : -1.3)
            .background {
                // Draw the raised edge and bevel in one pass per button.
                Canvas { context, size in
                    let bounds = CGRect(origin: .zero, size: size).insetBy(dx: 0, dy: 2)
                    let top = bounds.offsetBy(dx: 0, dy: sunk ? 1.3 : -1.3)
                    let base = bounds.offsetBy(dx: 0, dy: 1.7)
                    func cap(_ rect: CGRect, inset: CGFloat = 0) -> Path {
                        Path(roundedRect: rect.insetBy(dx: inset, dy: inset),
                             cornerRadius: radius - inset, style: .continuous)
                    }
                    context.fill(cap(base), with: .color(ink.opacity(0.78)))
                    context.fill(cap(base, inset: 1), with: .color(tint.opacity(0.6)))
                    context.fill(cap(top), with: .color(tint))
                    let bevel = Gradient(colors: [.white.opacity(0.75), .white.opacity(0.05)])
                    context.stroke(cap(top, inset: 1.5), with: .linearGradient(bevel,
                        startPoint: CGPoint(x: 0, y: top.minY), endPoint: CGPoint(x: 0, y: top.maxY)), lineWidth: 1.5)
                    let border: CGFloat = down ? 1.6 : 1
                    context.stroke(cap(top, inset: border / 2), with: .color(ink.opacity(down ? 0.93 : 0.55)), lineWidth: border)
                }.padding(.vertical, -2)
            }
            .contentShape(Rectangle())
            .opacity(enabled ? 1 : 0.49)
    }
}

struct Cap: View {
    let icon: String
    var title: String = ""
    var width: CGFloat = 30
    var height: CGFloat = 28
    var tint: Color = cream
    var selected = false
    var help: String = ""
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon).font(face(13))
                if !title.isEmpty { Text(title).font(face(12)) }
            }.frame(width: width, height: height)
        }
        .buttonStyle(KeyStyle(tint: tint, down: selected))
        .accessibilityLabel(help.isEmpty ? title : help)
        .help(help.isEmpty ? title : help)
    }
}

struct Screw: View {
    var body: some View {
        Circle().fill(sand).overlay(Circle().strokeBorder(ink.opacity(0.5), lineWidth: 0.8))
            .overlay(Capsule().fill(ink.opacity(0.6)).frame(width: 6,height: 1.5).rotationEffect(.degrees(-35)))
            .frame(width: 9,height: 9).shadow(color: cream, radius: 0, y: 1)
    }
}

struct Recess: View {
    var radius: CGFloat = 12
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius,style: .continuous)
        shape.fill(Color(rgb: 0xD3C9BA))
            .overlay(shape.strokeBorder(ink.opacity(0.28),lineWidth: 1))
            .overlay(shape.strokeBorder(LinearGradient(colors: [ink.opacity(0.18),.clear],startPoint: .top,endPoint: .center),lineWidth: 3))
            .shadow(color: cream, radius: 0, y: 1)
    }
}

struct ColorEditor: View {
    @State var rgb: Int
    @State var hex: String
    let apply: (Int?) -> Void
    init(color: Int, apply: @escaping (Int?) -> Void) {
        _rgb = State(initialValue: color)
        _hex = State(initialValue: String(format:"%06X",color))
        self.apply = apply
    }
    // A stepped macOS slider lays out 256 tick marks for each channel.
    // Keep the track continuous and quantize only the stored byte.
    static func replacingChannel(in color: Int, shift: Int, value: Double) -> Int {
        guard value.isFinite else { return color }
        let byte = Int(min(255, max(0, value)).rounded())
        return (color & ~(255 << shift)) | (byte << shift)
    }
    func channel(_ title: String, _ shift: Int, _ tint: Color) -> some View {
        let value = Binding<Double>(get: { Double(rgb >> shift & 255) }, set: { n in
            rgb = Self.replacingChannel(in: rgb, shift: shift, value: n)
            hex = String(format:"%06X",rgb)
        })
        return VStack(spacing: 1) {
            HStack {
                Text(title)
                Spacer()
                Text("\(Int(value.wrappedValue))").monospacedDigit()
            }
            Slider(value: value, in: 0...255).tint(tint).accessibilityLabel(title)
                .accessibilityValue(String(Int(value.wrappedValue)))
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Edit color").font(face(17,.heavy))
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 8).fill(Color(rgb: rgb)).frame(width: 44,height: 40)
                    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(ink.opacity(0.55)))
                HStack(spacing: 2) {
                    Text("#")
                    TextField("Hex color", text: $hex)
                        .textFieldStyle(.plain)
                        .font(.system(size: 14, weight: .bold, design: .monospaced))
                        .onChange(of: hex) { _, new in if let n = Sheet.parseHex(new) { rgb = n } }
                }.padding(8).background(cream,in:RoundedRectangle(cornerRadius: 6))
            }
            channel("Red",16,.red)
            channel("Green",8,.green)
            channel("Blue",0,.blue)
            Text(Sheet.parseHex(hex) == nil ? "Enter six hex digits." : "Recolors this swatch in all frames.").foregroundStyle(muted)
                .frame(height: 36, alignment: .leading)
            Spacer(minLength: 0)
            HStack(spacing: 8) {
                Button("Cancel") { apply(nil) }.frame(width: 74,height: 30)
                    .buttonStyle(.plain)
                Cap(icon: "checkmark", title: "Apply", width: 82,height: 30,tint: mint) { apply(Sheet.parseHex(hex)) }
                    .disabled(Sheet.parseHex(hex) == nil)
            }
        }.font(face(12)).padding(14).frame(width: 200,height: 360).background(Recess())
    }
}
