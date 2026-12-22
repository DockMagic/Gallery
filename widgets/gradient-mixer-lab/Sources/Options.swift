import SwiftUI

struct PNGOptions: View {
    @State var width: String
    @State var height: String
    var close: (Int?, Int?) -> Void
    var valid: Bool { Mix.pixels(width) != nil && Mix.pixels(height) != nil }
    var body: some View {
        Text("Save PNG").font(.system(size: 22, weight: .semibold, design: .serif))
        HStack(alignment: .bottom, spacing: 10) {
            field("Width", $width)
            Image(systemName: "multiply").padding(.bottom,10)
            field("Height", $height)
        }
        Text("Enter 1 to 4096 pixels per side.")
            .foregroundStyle(valid ? graphite : 0xaf1840.ink)
        HStack {
            Button { close(nil,nil) } label: {
                Text("Cancel").frame(maxWidth: .infinity).frame(height: 36)
            }.buttonStyle(Press())
            Button { close(Mix.pixels(width),Mix.pixels(height)) } label: {
                Text("Choose location").frame(maxWidth: .infinity).frame(height: 36)
            }.buttonStyle(Press(prominent: true)).disabled(!valid).keyboardShortcut(.defaultAction)
        }
    }
    func field(_ name: String, _ value: Binding<String>) -> some View {
        VStack(alignment: .leading) {
            Text(name).foregroundStyle(graphite)
            TextField(name, text: value).textFieldStyle(.plain).monospacedDigit()
                .padding(10).background(putty,in: RoundedRectangle(cornerRadius: 9))
        }
    }
}

struct ColourOptions: View {
    @State var value: String
    var close: (Int?) -> Void
    var rgb: Int? { Int.pigment(value) }
    var body: some View {
        Text("Edit colour").font(.system(size: 22,weight: .semibold,design: .serif))
        HStack(spacing: 16) {
            Bead(rgb: rgb ?? 0xdddddd,size: 52)
            TextField("Six-digit hex colour",text: $value).textFieldStyle(.plain).monospaced()
                .font(.system(size: 16,weight: .medium)).padding(10)
                .background(putty,in: RoundedRectangle(cornerRadius: 9))
        }
        if rgb == nil { Text("Use six hex digits, like #A064FF.").foregroundStyle(0xaf1840.ink) }
        ForEach(0..<3, id: \.self) { i in
            let current = channel(i)
            HStack {
                Text(["Red","Green","Blue"][i]).frame(width: 45,alignment: .leading)
                Slider(value: current, in: 0...255).tint([Color.red,.green,.blue][i])
                    .accessibilityLabel(["Red","Green","Blue"][i])
                Text("\(Int(current.wrappedValue))").monospacedDigit().frame(width: 30,alignment: .trailing)
            }
        }
        HStack {
            Button { close(nil) } label: {
                Text("Cancel").frame(maxWidth: .infinity).frame(height: 36)
            }.buttonStyle(Press())
            Button { close(rgb) } label: {
                Text("Apply colour").frame(maxWidth: .infinity).frame(height: 36)
            }.buttonStyle(Press(prominent: true)).disabled(rgb == nil).keyboardShortcut(.defaultAction)
        }
    }
    func channel(_ i: Int) -> Binding<Double> {
        let shift = 16 - 8*i
        return Binding(get: {
            Double(((rgb ?? 0) >> shift) & 255)
        }, set: { v in
            let masked = (rgb ?? 0) & ~(255 << shift)
            value = (masked | (Int(v.rounded()) << shift)).hex
        })
    }
}
