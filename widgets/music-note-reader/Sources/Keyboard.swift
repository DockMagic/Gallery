import SwiftUI

struct KeyStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.brightness(configuration.isPressed ? -0.12 : 0)
            .offset(y:configuration.isPressed ? 1.5 : 0)
    }
}

struct Keyboard: View {
    var pressed: Int?
    var correct: Int?
    var action: (Int) -> Void
    private let wood = Color(red:0.245,green:0.137,blue:0.092)
    private let edge = Color(red:0.70,green:0.60,blue:0.46)
    var body: some View {
        GeometryReader { frame in
            let w = frame.size.width/7
            let h = frame.size.height
            ZStack(alignment:.topLeading) {
                ForEach(0..<7) { i in
                    let isGood = correct == i
                    let isBad = pressed == i && !isGood
                    let tint = isGood ? moss : isBad ? wine : ink
                    Button { action(Pitch.semitones[i]) } label: {
                        ZStack(alignment:.bottom) {
                            RoundedRectangle(cornerRadius:4).fill(edge)
                            RoundedRectangle(cornerRadius:3)
                                .fill(LinearGradient(colors:[edge,ivory,Color(red:1,green:0.995,blue:0.95),ivory],
                                                     startPoint:.top,endPoint:.bottom))
                                .overlay(RoundedRectangle(cornerRadius:3).fill(tint.opacity(isGood || isBad ? 0.30 : 0)))
                                .overlay(RoundedRectangle(cornerRadius:3).strokeBorder(.white.opacity(0.65),lineWidth:1))
                                .padding(.bottom, isGood || isBad ? 1 : 4)
                            Text(Pitch.letters[i])
                                .font(.custom("Baskerville-SemiBold",size:min(23,h*0.204)))
                                .foregroundStyle(tint).padding(.bottom,h*0.084)
                        }
                        .frame(width:w-1.4,height:h)
                        .contentShape(Rectangle())
                    }
                    .accessibilityLabel(Pitch.letters[i])
                    .offset(x:w*CGFloat(i)+0.7)
                }
                ForEach([1,2,4,5,6],id:\.self) { i in
                    let k = Pitch.semitones[i]-1
                    Button { action(k) } label: {
                        RoundedRectangle(cornerRadius:3)
                            .fill(Color.black)
                            .overlay {
                                RoundedRectangle(cornerRadius:2)
                                    .fill(LinearGradient(colors:[.black,Color(white:0.155),Color(white:0.085),Color(white:0.22)],
                                                         startPoint:.top,endPoint:.bottom))
                                    .overlay(RoundedRectangle(cornerRadius:2).strokeBorder(.white.opacity(0.18),lineWidth:0.75))
                                    .padding(.horizontal,2.2).padding(.bottom,6)
                            }
                            .frame(width:w*0.54,height:h*0.59)
                            .shadow(color:.black.opacity(0.45),radius:1.5,x:0.8,y:2.5)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Play " + Pitch.letters[i-1] + " sharp")
                    .offset(x:w*(CGFloat(i)-0.27))
                }
            }
            .buttonStyle(KeyStyle())
        }
        .padding(.horizontal,8).padding(.bottom,6).padding(.top,9)
        .overlay(alignment:.top) {
            Rectangle().fill(wine).frame(height:3).padding(.horizontal,8).padding(.top,6)
        }
        .background {
            RoundedRectangle(cornerRadius:7)
                .fill(LinearGradient(colors:[wood,ink,wood,ink],startPoint:.topLeading,endPoint:.bottomTrailing))
                .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(brass,lineWidth:0.8).padding(2))
        }
        .shadow(color:ink.opacity(0.22),radius:2,y:2)
    }
}
