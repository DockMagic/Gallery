import SwiftUI

struct PaperButton: ButtonStyle {
    var tint: Color = .ink
    var filled = false
    var compact = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size:compact ? 12 : 13,weight:.semibold))
            .foregroundStyle(filled ? Color.paper : tint)
            .padding(.horizontal,compact ? 9 : 13).frame(minHeight:compact ? 26 : 33)
            .background {
                let base = RoundedRectangle(cornerRadius:6)
                base.fill(filled ? tint : Color.paper)
                    .shadow(color:.ink.opacity(configuration.isPressed ? 0 : 0.2),radius:0.5,y:1.5)
                base.strokeBorder(tint.opacity(0.35),lineWidth:1)
            }
            .opacity(configuration.isPressed ? 0.72 : 1)
            .contentShape(Rectangle())
    }
}
struct Rule: View {
    var body: some View { Rectangle().fill(Color.ink.opacity(0.16)).frame(height:1) }
}
struct FieldTitle: View {
    let name: String
    init(_ name: String) { self.name = name }
    var body: some View { Text(name.uppercased()).font(type(11)).tracking(1).foregroundStyle(Color.blueMail) }
}
struct Entry: View {
    let title, hint: String
    @Binding var text: String
    var body: some View {
        VStack(alignment:.leading,spacing:6) {
            FieldTitle(title)
            TextField(title,text:$text,prompt:Text(hint).foregroundColor(.ink.opacity(0.55)))
                .textFieldStyle(.plain).font(.system(size:16,design:.serif))
                .padding(10).background(.white.opacity(0.55),in:RoundedRectangle(cornerRadius:6))
                .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(Color.ink.opacity(0.25)))
        }
    }
}
