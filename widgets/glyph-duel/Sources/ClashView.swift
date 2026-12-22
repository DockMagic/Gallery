import SwiftUI

struct TurningCard: View, Animatable {
    let face: Sigil
    var turn: Double
    var animatableData: Double {
        get { turn }
        set { turn = newValue }
    }
    var body: some View {
        Tarot(sigil: turn < 0.5 ? nil : face)
            .rotation3DEffect(.degrees(turn < 0.5 ? 180*turn : 180*(turn-1)),
                              axis:(x:0,y:1,z:0),perspective:0.55)
    }
}

struct Sparks: View, Animatable {
    var travel: Double
    var animatableData: Double {
        get { travel }
        set { travel = newValue }
    }
    var body: some View {
        Canvas { ctx, size in
            let p = Plate(g:ctx)
            let x = size.width/2, y = size.height/2
            for i in 0..<36 {
                let angle = Double(i)*2.4
                let r = travel * Double(54+(i*37)%78)
                let dx = cos(angle), dy = sin(angle) * 0.26
                let tail = max(0,r-17*(1-travel))
                p.line(x+dx*tail,y+dy*tail,x+dx*r,y+dy*r,i%2 == 0 ? .ivory : .foil,2)
                if i%4 == 0 { p.star(x+dx*r,y+dy*r,4*(1-travel),.white) }
            }
            p.star(x,y,34*(1-travel),.ivory)
        }
        .opacity(travel == 0 ? 0 : 1-travel*travel)
    }
}

struct Reveal: View {
    let hit: Clash
    let still: Bool
    @State private var turn = 0.0
    @State private var gap = 50.0
    @State private var flash = 0.0
    @State private var scored = false
    var body: some View {
        ZStack {
            Color.night
            VStack(spacing:16) {
                HStack(spacing:still ? 24 : gap) {
                    side(hit.player,"You",hit.playerPower)
                    side(hit.rival,"Rival",hit.rivalPower)
                }
                Text(hit.outcome).font(.system(size:21,weight:.bold,design:.serif))
                    .opacity(still || scored ? 1 : 0)
            }
            if !still {
                Sparks(travel:flash).frame(width:300,height:300).offset(y:-20)
            }
        }
        .task {
            guard !still else { return }
            do {
                try await Task.sleep(for:.milliseconds(60))
                withAnimation(.easeInOut(duration:0.42)) { turn = 1 }
                try await Task.sleep(for:.milliseconds(320))
                withAnimation(.easeIn(duration:0.15)) { gap = -2 }
                try await Task.sleep(for:.milliseconds(150))
                withAnimation(.easeOut(duration:0.12)) { scored = true }
                withAnimation(.easeOut(duration:0.48)) { flash = 1 }
                withAnimation(.easeOut(duration:0.23)) { gap = 32 }
            } catch { return }
        }
    }
    func side(_ sigil: Sigil,_ label: String,_ power: Int) -> some View {
        VStack(spacing:12) {
            Text(label).font(.system(size:17,weight:.semibold,design:.serif))
            TurningCard(face:sigil,turn:still ? 1 : turn)
            Text("Power \(power)").font(.system(size:15,weight:.bold))
                .foregroundStyle(Color.foil).opacity(still || scored ? 1 : 0)
        }
    }
}
