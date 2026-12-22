import SwiftUI

// Each little vignette occupies a 36 by 28 drawing, with its baseline at 26.
struct Vignette {
    let g: GraphicsContext
    let pen = ink(0x5f351c)

    func shape(_ coords: [CGFloat], _ fill: Int, _ width: CGFloat = 1.15) {
        let p = line(coords,closed:true)
        g.fill(p,with:.color(ink(fill)))
        if width > 0 { stroke(p,width) }
    }
    func stroke(_ p: Path, _ width: CGFloat = 1) {
        g.stroke(p,with:.color(pen),style:StrokeStyle(lineWidth:width,lineCap:.round,lineJoin:.round))
    }
    func pine(_ x: CGFloat, _ y: CGFloat, _ h: CGFloat, _ light: Bool) {
        var tree = g
        tree.translateBy(x:x,y:y)
        tree.scaleBy(x:h/20,y:h/20)
        let t = Vignette(g:tree)
        t.stroke(line([0,0,0,-6]),1.8)
        t.shape([-6,-3,-2.5,-9,-4.2,-8.5,-1.8,-13,-3.1,-13,0,-20,
                 3.6,-12.5,2,-13,5,-7.5,3.1,-8.1,6.3,-3],light ? 0x95a453 : 0x4a7452)
        t.shape([-4.4,-4,0,-6.6,0,-17,-1.8,-14,-0.5,-14,-3,-10,-1,-10.6],0xcad17b,0)
        t.stroke(line([0,-3,0,-10]),0.85)
    }
    func mountain(_ x: CGFloat, _ y: CGFloat, _ h: CGFloat) {
        var peak = g
        peak.translateBy(x:x,y:y)
        peak.scaleBy(x:h/24,y:h/24)
        let m = Vignette(g:peak)
        m.shape([-14,0,-8,-9,-6.8,-13,-5,-14,0,-24,3,-18,4,-17,7,-10,14,0],0xe8b96d)
        m.shape([0,-22,6,-10,13,0,4,-1,1,-7,2,-8,-1,-12],0xb87338,0)
        m.shape([-6.8,-13,-5,-14,0,-24,3,-18,4,-17,6.5,-11,-0.8,-15,-2,-11,-3.4,-14],0xfff3c5,0.95)
        for i in 0..<4 {
            let v = CGFloat(i)*2.3
            m.stroke(line([1+v*0.46,-12+v,4+v*0.8,-7+v]),0.95)
        }
        m.stroke(line([-8,-3,-4,-9,-4.6,-6]),0.95)
    }
    func tower() {
        shape([-15,25,-10,15,-7,16,-3,13,4,16,10,15,13,23,17,26],0x98a460)
        shape([-7,25,-5,12,5,12,7,25],0xffda87)
        shape([2,13,5,13,7,25,2,25],0xb87639,0)
        shape([-7,11,-7,14,-5,16,5,16,7,14,7,11],0xffecae)
        stroke(line([0,9,0,1]),1.25)
        shape([0,1,5,2,11,1,8,4,11,5,5,6,0,5],0xca3120,0.9)
        shape([-8,12,0,5,8,12],0xb5391f)
        shape([-6,11,0,6,-1,11],0xf87b3c,0)
        stroke(line([-3,13,-3,14, -3,14]),1.6)
        stroke(line([3,13,3,14]),1.6)
        g.fill(Path(roundedRect:CGRect(x:-2.1,y:19,width:4.2,height:7.4),cornerRadius:2.1),with:.color(pen))
        stroke(line([-4.8,18,-3,18]))
        stroke(line([3,21,5,21]))
        pine(-10,26,15,false)
        pine(11.5,26,11,true)
    }
    func draw(_ kind: Int) {
        switch kind {
        case 0:
            mountain(7,24,15)
            mountain(-3,25,23)
            pine(10,26,11,false)
        case 1:
            pine(-9,23,16,true)
            pine(9,24,19,false)
            pine(0,26,24,false)
        default: tower()
        }
        stroke(line([-15,25,-9,26,2,25.7,8,26.3,15,25.4]),1.1)
    }
}

func landmark(_ g: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ h: CGFloat, _ kind: Int) {
    var local = g
    local.translateBy(x:x,y:y)
    local.scaleBy(x:h/28,y:h/28)
    Vignette(g:local).draw(kind)
}
