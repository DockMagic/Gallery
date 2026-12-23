import SwiftUI

struct DistanceReadout: View, Animatable {
    var km: Double
    let unit: Units
    var digitsOnly = false
    var animatableData: Double {
        get { km }
        set { km = newValue }
    }
    var body: some View {
        Text(digitsOnly ? unit.number(km) : unit.label(km)).monospacedDigit()
    }
}
struct Rolling:View {
    let km:Double
    let unit:Units
    var digitsOnly = false
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        DistanceReadout(km:km,unit:unit,digitsOnly:digitsOnly)
            .animation(reduce ? nil : .easeOut(duration:0.8),value:km)
    }
}

struct Hanging:ViewModifier {
    var amount:Double
    var radius:CGFloat
    var length:CGFloat
    var x:CGFloat = 0.5
    func body(content:Content) -> some View {
        content.padding(.top,length)
            .overlay {
                GeometryReader { g in
                    let cx = g.size.width*x
                    let hole = length+radius*1.65
                    Circle().fill(ink).overlay(Circle().strokeBorder(LinearGradient(colors:[brass,rust,brass],startPoint:.top,endPoint:.bottom),lineWidth:radius*0.42))
                        .frame(width:radius*2,height:radius*2).position(x:cx,y:hole)
                    Path { p in
                        p.move(to:CGPoint(x:cx-radius*0.65,y:radius))
                        p.addLine(to:CGPoint(x:cx,y:hole))
                        p.addLine(to:CGPoint(x:cx+radius*0.65,y:radius))
                    }.stroke(Color(red:0.83,green:0.64,blue:0.37),lineWidth:max(0.75,radius*0.24))
                    Circle().fill(RadialGradient(colors:[brass,.brown,ink],center:.init(x:0.32,y:0.26),startRadius:0,endRadius:radius*1.75))
                        .overlay(Circle().strokeBorder(ink,lineWidth:0.7))
                        .frame(width:radius*2.2,height:radius*2.2).shadow(radius:1,y:1).position(x:cx,y:radius*1.1)
                }.allowsHitTesting(false)
            }
            .modifier(Swing(amount:amount,anchor:UnitPoint(x:x,y:0.04)))
    }
}

extension View {
    func ruled() -> some View {
        self.textFieldStyle(.plain).foregroundStyle(ink).padding(.horizontal,4).frame(minHeight:24)
            .overlay(alignment:.bottom) { Rectangle().fill(rust.opacity(0.54)).frame(height:1) }
    }
}
struct LedgerDate:View {
    let title:String
    @Binding var selection:Date
    let today:Int
    @State private var open = false
    var body:some View {
        Button { open.toggle() } label:{
            Label(selection.formatted(.dateTime.locale(Locale(identifier:"en_US")).month().day().year()),systemImage:"calendar")
                .font(.system(size:13,weight:.medium))
        }.buttonStyle(.plain).ruled().accessibilityLabel(title)
        .popover(isPresented:$open) {
            DatePicker(title,selection:$selection,in:dateOf(-719162)...dateOf(today),displayedComponents:.date)
                .datePickerStyle(.graphical).padding().foregroundStyle(ink).background(paper)
                .onChange(of:selection) { _,_ in open = false }
        }
    }
}
