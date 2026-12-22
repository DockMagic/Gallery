import DockMagicKit
import SwiftUI

struct ClockworkSkylineSkin: DockSkin {
    let id = "clockwork-skyline"
    let name = "Clockwork Skyline"
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .clear, pressed: .clear,
                   selected: Color.white.opacity(0.05), text: .white,
                   secondaryText: Color.white.opacity(0.94), separator: Color.white.opacity(0.48))
    }
    func background(_ c: SkinContext) -> some View {
        TimelineView(.periodic(from: .now, by: 60)) { clock in
            Skyline(c: c, light: Daylight(date: clock.date))
        }
    }
}

struct Skyline: View {
    let c: SkinContext
    let light: Daylight
    @Environment(\.accessibilityReduceMotion) var reduceMotion

    var body: some View {
        let city = City(size:c.size, side:c.edge != .bottom, tiles:c.tiles,
                        stop:c.separator ?? c.addButton, light:light, pin:c.pinButton)
        let active = c.pressedIndex ?? c.hoveredIndex
        ZStack {
            Canvas { g, _ in
                city.drawSky(&g,light:light)
                city.drawTier(&g,0,light:light)
            }
            fog(city, layer:0)
            Canvas { g, _ in city.drawTier(&g,1,light:light) }
            fog(city, layer:1)
            Canvas { g, _ in city.drawTier(&g,2,light:light) }
            ForEach(c.tiles.indices, id: \.self) { i in
                Windows(city:city, district:i, tile:c.tiles[i], progress:i == active ? 1 : 0)
                    .frame(width:city.districts[i].width,height:city.districts[i].height)
                    .position(x:city.districts[i].midX,y:city.districts[i].midY)
                    .animation(reduceMotion ? nil : .easeInOut(duration:i == active ? 0.74 : 0.27),value:active)
            }
            Canvas { g, _ in
                let ink = Pigment(0x080e30).color
                for (i,r) in c.tiles.enumerated() {
                    let plate = Path(roundedRect:r,cornerRadius:min(city.unit*0.16,r.height/4))
                    let distance = max(0,max(r.minX-city.orb.maxX,city.orb.minX-r.maxX))
                    let near = max(0,1-distance/city.unit)
                    let top = 0.555 + 0.065 * (city.side && i > 0 ? 0 : near)
                    let base = active == i ? 0.53 : 0.38
                    let shade = Gradient(colors:[ink.opacity(top),ink.opacity(top),Pigment(0x242454).color.opacity(base)])
                    g.fill(plate,with:.linearGradient(shade,startPoint:CGPoint(x:r.midX,y:r.minY),
                                                     endPoint:CGPoint(x:r.midX,y:r.maxY)))
                }
                let control = c.pressedControl ?? c.hoveredControl
                for (frame,lit) in [(c.pinButton,control == .pin),(c.settingsButton,control == .settings),
                                    (c.addButton,control == .add)] {
                    guard let r = frame else { continue }
                    let fill = lit ? Pigment(c.pressedControl == nil ? 0x864c31 : 0x673752).color : ink.opacity(0.5)
                    g.fill(Path(roundedRect:r,cornerRadius:r.width*0.3),with:.color(fill))
                }
            }
        }
        .frame(width:c.size.width,height:c.size.height)
        .clipped()
    }

    func fog(_ city: City, layer: Int) -> some View {
        DMAnimation(c,fps:8) { time in
            Canvas { g,_ in city.drawHaze(&g, time:time, layer:layer, light:light) }
        }
    }
}

extension City {
    func drawSky(_ g: inout GraphicsContext, light: Daylight) {
        let bounds = CGRect(origin:.zero,size:size)
        g.fill(Path(bounds),with:.color(light.top.color))
        for (i,r) in districts.enumerated() where side || i == 0 {
            let area = side ? r : bounds
            let top = i == 0 ? 0 : area.minY
            let tint = i == 0 ? light.top : light.top.toward(Pigment(0x111233),0.52)
            let horizon = i == 0 ? light.horizon : light.horizon.toward(Pigment(0x453879),0.24)
            let start = CGPoint(x:area.midX,y:top)
            let end = CGPoint(x:area.midX,y:area.maxY-0.31*area.height)
            let field = CGRect(x:0,y:top,width:size.width,height:area.maxY-top)
            g.fill(Path(field),with:.linearGradient(Gradient(colors:[tint.color,horizon.color]),
                                                  startPoint:start,endPoint:end))
        }
        guard !orb.isEmpty else { return }
        let center = CGPoint(x:orb.midX,y:orb.midY)
        let glow = light.disc.color
        g.fill(Path(bounds),with:.radialGradient(Gradient(colors:[glow.opacity(0.23),glow.opacity(0)]),
                                               center:center,startRadius:0,endRadius:orb.width*1.65))
        let halo = orb.insetBy(dx:-orb.width*0.2,dy:-orb.width*0.2)
        g.fill(Path(ellipseIn:halo),with:.color(glow.opacity(0.07)))
        var disc = Path(ellipseIn:orb)
        if light.night {
            let cut = orb.offsetBy(dx:orb.width*0.345,dy:-orb.width*0.19)
            disc = disc.subtracting(Path(ellipseIn:cut))
        }
        g.stroke(disc,with:.color(glow.opacity(0.88)),lineWidth:1.5)
        g.fill(disc,with:.linearGradient(Gradient(colors:[glow,light.disc.toward(light.top,0.12).color]),
                                        startPoint:CGPoint(x:orb.midX,y:orb.minY),
                                        endPoint:CGPoint(x:orb.midX,y:orb.maxY)))
    }

    func drawTier(_ g: inout GraphicsContext, _ layer: Int, light: Daylight) {
        let colors = [[0x6a73df,0x5698ef,0xb260cd,0x6367da],
                      [0x503392,0x364ca2,0x893c95,0x5843a0],
                      [0x10265a,0x2e1d60,0x161443,0x3d1952]][layer]
        for tower in layers[layer] {
            let r = tower.frame
            let base = Pigment(colors[Int(Self.variation(tower.seed + 23)*4)])
            let color = base.toward(light.mist,[0.33,0.14,0.04][layer])
            let bottom = layer == 2 ? Pigment(0x171840) : color.toward(light.horizon,0.36)
            let start = CGPoint(x:r.midX,y:r.minY)
            let end = CGPoint(x:r.midX,y:r.maxY)
            g.fill(tower.profile,with:.linearGradient(Gradient(colors:[color.color,bottom.color]),
                                                      startPoint:start,endPoint:end))
            if layer == 2 && tower.district < districts.count-1 {
                for (j,item) in tower.panes(unit:unit).enumerated() where (tower.seed + j*3)%7 < 2 {
                    let tint = tower.seed%3 == 1 ? Pigment(0xf5a7bf) : Pigment(0x99bcff)
                    g.fill(Path(item.0),with:.color(tint.color.opacity(0.38)))
                }
            }
        }
    }

    static func drift(time: Double, layer: Int, length: Double) -> Double {
        let speed = layer == 0 ? 1.6 : 3.3
        return (speed*time).truncatingRemainder(dividingBy:length)
    }

    func drawHaze(_ g: inout GraphicsContext, time: Double, layer: Int, light: Daylight) {
        let span = unit * (side ? 2.6 : 4.8)
        let shift = Self.drift(time:time,layer:layer,length:span)
        let count = side ? districts.count : 1
        let tint = light.mist.toward(Pigment(0xffecff),0.38).color
        for i in 0..<count {
            let band = side ? districts[i] : CGRect(origin:.zero,size:size)
            let y = band.minY + band.height*(layer == 0 ? 0.36 : 0.63)
            let offset = (shift + Self.variation(i+13*layer)*span).truncatingRemainder(dividingBy:span)
            for j in -1...Int(ceil(size.width/span)) {
                let x = offset + CGFloat(j)*span
                let h = min(unit,band.height)*(layer == 0 ? 0.058 : 0.078)
                let r = CGRect(x:x-span*0.38,y:y,width:span*0.76,height:h)
                if r.maxX <= 0 || r.minX >= size.width { continue }
                let gradient = Gradient(colors:[tint.opacity(0),tint.opacity(0.42),tint.opacity(0.16),tint.opacity(0)])
                g.fill(Path(ellipseIn:r),with:.linearGradient(gradient,startPoint:CGPoint(x:r.minX,y:y),endPoint:CGPoint(x:r.maxX,y:y)))
            }
        }
    }
}

struct Windows: View, Animatable {
    let city: City
    let district: Int
    let tile: CGRect
    var progress: Double
    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        Canvas { g,_ in
            guard progress > 0 else { return }
            let bounds = city.districts[district]
            g.translateBy(x:-bounds.minX,y:-bounds.minY)
            let gold = Pigment(0xffbd66).color
            let lamp = Pigment(0xffe296).color
            for tower in city.layers[2] where tower.district == district {
                let r = tower.frame
                let glow = Gradient(colors:[gold.opacity(progress*0.36),gold.opacity(progress*0.08)])
                g.fill(tower.profile,with:.linearGradient(glow,startPoint:CGPoint(x:r.midX,y:r.maxY),
                                                          endPoint:CGPoint(x:r.midX,y:r.minY)))
                g.stroke(tower.profile,with:.color(gold.opacity(progress*0.96)),style:StrokeStyle(lineWidth:1.5,lineJoin:.round))
                for (pane,start) in tower.panes(unit:city.unit) {
                    let strength = min(1,max(0,(progress-start)/0.19))
                    let edge = pane.midY >= tile.maxY-1 || pane.midX < tile.minX+4 || pane.midX > tile.maxX-4
                    g.fill(Path(pane),with:.color(lamp.opacity(strength * (edge ? 1 : 0.92))))
                }
            }
        }
    }
}
