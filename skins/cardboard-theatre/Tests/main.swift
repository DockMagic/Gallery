import SwiftUI
import DockMagicKit

func dock(_ edge: DockEdge, _ size: CGFloat, _ count: Int, _ hover: Int?) -> SkinContext {
    let side = edge != .bottom
    let ratio = size/48
    let tile = (side ? 45 : 54)*ratio
    let length = (side ? 47 : 49)*ratio+(tile+4*ratio)*CGFloat(count)
    let rects = (0..<count).map { i -> CGRect in
        let pos = CGFloat(i)*(tile+4*ratio)
        return side ? CGRect(x:3*ratio,y:16*ratio+pos,width:size-6*ratio,height:tile) : CGRect(x:8*ratio+pos,y:4*ratio,width:tile,height:size-8*ratio)
    }
    var c = SkinContext(size: side ? CGSize(width:size,height:length) : CGSize(width:length,height:size),edge:edge,tiles:rects,hoveredIndex:hover)
    if side {
        c.pinButton=CGRect(x:size/2-5*ratio,y:2*ratio,width:10*ratio,height:10*ratio)
        c.addButton=CGRect(x:9*ratio,y:length-20*ratio,width:14*ratio,height:14*ratio)
        c.settingsButton=CGRect(x:25*ratio,y:length-20*ratio,width:14*ratio,height:14*ratio)
        c.separator=CGRect(x:9*ratio,y:length-26*ratio,width:30*ratio,height:ratio)
    } else {
        c.addButton=CGRect(x:length-33*ratio,y:4*ratio,width:18*ratio,height:18*ratio)
        c.settingsButton=CGRect(x:length-33*ratio,y:26*ratio,width:18*ratio,height:18*ratio)
        c.separator=CGRect(x:length-39*ratio,y:10*ratio,width:ratio,height:28*ratio)
    }
    return c
}

expectEqual(Daylight(hour:0).day,0,"night")
expectEqual(Daylight(hour:5).day,0,"dawn begins")
expectEqual(Daylight(hour:6.5).twilight,1,"dawn")
expectEqual(Daylight(hour:8).day,1,"full morning")
expectEqual(Daylight(hour:17).day,1,"late day")
expectEqual(Daylight(hour:18.5).twilight,1,"twilight")
expectEqual(Daylight(hour:20).day,0,"nightfall")
let now = Calendar.current.date(from:DateComponents(year:2026,month:6,day:1,hour:18,minute:30))!
expectEqual(Daylight(date:now).day,0.5,"local clock")
for m in 0..<1440 {
    let light = Daylight(hour:Double(m)/60)
    let prev = Daylight(hour:Double((m+1439)%1440)/60)
    expect(abs(light.day-prev.day) < 0.009 && (0...1).contains(light.day) && (0...1).contains(light.twilight),"smooth all day")
}
let night=Daylight(hour:0)
let noon=Daylight(hour:12)
let twilight=Daylight(hour:18.5)
expectEqual(night.ink(0x151544,0x297bc6,0x584994),Color(0x151544),"night indigo")
expectEqual(noon.ink(0x151544,0x297bc6,0x584994),Color(0x297bc6),"day blue")
expectEqual(twilight.ink(0x151544,0x297bc6,0x584994),Color(0x584994),"twilight violet")
for i in 0..<4 {
    var change = 0.0
    for j in 0..<600 {
        let t = Double(j)/6
        let x = Stage.drift(t,i)
        let next = Stage.drift(t+1.0/6.0,i)
        change += abs(x-next)
        expect(abs(x) <= 1 && abs(x-next) < 0.024,"bounded slow slide")
    }
    expect(change > 4,"each cloud travels")
}
for right in [false,true] {
    let samples = (0..<40).map { Stage.swing(Double($0)/8,right,true) }
    expect(samples.min()! < -0.21 && samples.max()! > 0.21,"both tassel directions")
}
for edge in [DockEdge.bottom,.left,.right] {
    for size: CGFloat in [28,32,40,48,56,72,96] {
        for n in [1,2,3,6,10,20,35] {
            let c=dock(edge,size,n,n-1)
            let s=Stage(c)
            let controls = [c.pinButton,c.addButton,c.settingsButton,c.separator].compactMap { $0 }
            expect(s.scene.contains(s.celestial),"sky disc fits")
            expect(!s.celestial.intersects(s.tower),"distinct silhouettes")
            for right in [false,true] {
                for bottom in (s.side ? [false,true] : [false]) {
                    let box = s.curtainFrame(bottom:bottom,right:right)
                    expect(box.width > 0 && box.height > 0,"curtain present")
                    expect(!controls.contains { box.intersects($0) },"clear of controls")
                    if !s.side {
                        expect(!c.tiles.contains { box.intersects($0) },"tie and skirt clear of text")
                    }
                    let ratio = box.height/box.width
                    let scale = Stage.tasselScale(ratio,tie:50)
                    for angle in [-0.22,0.22] {
                        for tip: CGFloat in [-6,6] {
                            let x = 58+(tip*cos(angle)-27*sin(angle))*ratio*scale
                            let y = 56+(tip*sin(angle)+27*cos(angle))*scale
                            expect((0...100).contains(x) && (0...100).contains(y),"swing stays inside gutter")
                        }
                    }
                }
            }
            if s.side && n >= 3 {
                for tile in c.tiles {
                    let center = tile.insetBy(dx:0,dy:tile.height*0.26)
                    expect(!s.tower.intersects(center) && !s.celestial.intersects(center),"tile center unobstructed")
                }
            }
            expect(s.scene.contains(s.tower),"tower fits")
            expect(s.tower.height > 0.45*size,"tower prominent")
            expect(!s.lights.isEmpty,"footlights present")
            for p in s.lights {
                expect(!c.occupied.contains{$0.contains(p)} && !c.separator!.contains(p),"clear light")
            }
            let f=s.focus!
            expectEqual(f,c.tiles.last!,"target")
            let r=FollowSpot.radius(f)
            expect(2*r >= 0.76*size && 2*r <= min(f.width,f.height),"generous circle")
            expect(!s.tower.intersects(c.separator!) && !s.tower.intersects(c.addButton!) && !s.tower.intersects(c.settingsButton!),"tower off controls")
        }
    }
}

// Recreate the mixed lengths in the layout preview. The weather glyph and
// both lines of the percentage tile occupy the middle of their tiles.
for edge in [DockEdge.left,.right] {
    let tiles = [(24,98),(128,69),(202,53),(260,107),(371,82),(458,69)].map { y,h in
        CGRect(x:3,y:y,width:71,height:h)
    }
    var c = SkinContext(size:CGSize(width:77,height:575),edge:edge,tiles:tiles,hoveredIndex:1)
    c.pinButton = CGRect(x:30,y:4,width:16,height:16)
    c.separator = CGRect(x:15,y:534,width:46,height:1)
    let s = Stage(c)
    expect(s.tower.minY > tiles[3].midY+22 && s.tower.maxY < tiles[4].midY-20,"between weather and chart")
    expect(s.celestial.minY > tiles[0].midY+24 && s.celestial.maxY < tiles[1].midY-17,"between percentage and clock")
    expect(s.celestial.minX > tiles[1].midX,"away from beam entrance")
}

// Bound the brightness under white type even over a pure white light source.
func linear(_ component: Double) -> Double {
    let value = 1-Stage.litDensity*(1-component/255)
    return pow((value+0.055)/1.055,2.4)
}
let luminance = 0.2126*linear(5)+0.7152*linear(10)+0.0722*linear(34)
let contrast = 1.05/(0.05+luminance)
expect(contrast >= 4.5,"white type under the spotlight")
print("Clock, palette, motion, clearance and hover across 147 Dock configurations and both mixed side layouts. Lit plate contrast",contrast)
