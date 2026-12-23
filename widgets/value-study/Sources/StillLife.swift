import CoreGraphics
import Foundation

// A studio setup for the picker and layout proofs only.
enum StillLife {
    static let photo: Photo? = make()
    static func make() -> Photo? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let g = CGContext(data: nil, width: 840, height: 440, bitsPerComponent: 8, bytesPerRow: 3360,
                                space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        g.translateBy(x: 0, y: 440)
        g.scaleBy(x: 1, y: -1)
        func color(_ code: Int) -> CGColor {
            CGColor(red: CGFloat(code >> 16)/255, green: CGFloat((code >> 8)&255)/255, blue: CGFloat(code&255)/255, alpha: 1)
        }
        func wash(_ colors: [Int], _ x: CGFloat, _ y: CGFloat, _ a: CGFloat, _ b: CGFloat) {
            guard let grad = CGGradient(colorsSpace: space, colors: colors.map(color) as CFArray, locations: nil) else { return }
            g.drawLinearGradient(grad,start: CGPoint(x:x,y:y),end: CGPoint(x:a,y:b),options:[.drawsBeforeStartLocation,.drawsAfterEndLocation])
        }
        func oval(_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat,_ c: Int) {
            g.setFillColor(color(c))
            g.fillEllipse(in: CGRect(x:x,y:y,width:w,height:h))
        }
        func line(_ x: CGFloat,_ y: CGFloat,_ a: CGFloat,_ b: CGFloat,_ w: CGFloat,_ c: Int) {
            g.setStrokeColor(color(c))
            g.setLineWidth(w)
            g.move(to: CGPoint(x:x,y:y))
            g.addLine(to: CGPoint(x:a,y:b))
            g.strokePath()
        }
        func start(_ x: CGFloat,_ y: CGFloat) { g.move(to: CGPoint(x:x,y:y)) }
        func curve(_ a: CGFloat,_ b: CGFloat,_ c: CGFloat,_ d: CGFloat,_ e: CGFloat,_ f: CGFloat) {
            g.addCurve(to: CGPoint(x:e,y:f), control1: CGPoint(x:a,y:b), control2: CGPoint(x:c,y:d))
        }
        wash([0xbca682,0x776952,0x414136,0x2b2e29],0,0,720,270)
        g.saveGState()
        g.clip(to: CGRect(x:0,y:277,width:840,height:163))
        wash([0xffe6b5,0xb58b66,0x956d56],100,290,795,410)
        g.restoreGState()
        oval(320,292,471,47,0x433326)
        oval(162,318,349,48,0x5b3921)
        oval(434,352,327,34,0x493124)
        // Handle, body, lip and reflected light on the stoneware.
        start(514,118)
        curve(643,21,661,206,552,246)
        g.setStrokeColor(color(0x957d61))
        g.setLineWidth(31)
        g.strokePath()
        start(522,105)
        curve(620,34,652,177,559,220)
        g.setStrokeColor(color(0xdac59d))
        g.setLineWidth(9)
        g.strokePath()
        g.saveGState()
        start(338,67)
        curve(411,102,324,127,319,212)
        curve(315,248,329,289,359,315)
        curve(395,340,500,333,529,310)
        curve(634,200,497,154,536,67)
        g.closePath()
        g.clip()
        wash([0xbd9e76,0xfffdda,0xf7e9c6,0xb8ab8c,0x584c38,0x413628,0x8f7758],313,188,564,207)
        oval(357,151,21,42,0xfffef0)
        oval(381,151,8,24,0xfffef0)
        g.restoreGState()
        oval(338,41,198,52,0xede2c4)
        oval(352,48,174,38,0x403b33)
        oval(420,54,102,27,0x857560)
        func pear(_ x: CGFloat,_ y: CGFloat,_ angle: CGFloat,_ size: CGFloat,_ warm: Bool) {
            g.saveGState()
            g.translateBy(x:x,y:y)
            g.rotate(by:angle)
            g.scaleBy(x:size,y:size)
            line(0,-149,10,-206,8,0x35281c)
            start(4,-177)
            curve(-15,-234,-57,-199,-100,-211)
            curve(-75,-167,-48,-156,4,-177)
            g.setFillColor(color(0x28341b))
            g.fillPath()
            start(-4,-162)
            curve(-39,-167,-31,-111,-76,-75)
            curve(-135,-16,-91,46,-36,48)
            curve(-1,47,12,54,39,44)
            curve(138,17,69,-79,46,-101)
            curve(25,-123,31,-172,-4,-162)
            g.clip()
            let shades = warm ? [0xffeb86,0xf9bb39,0xac481c,0x512210,0x2f2114,0xb45622] : [0xfff8aa,0xdfce58,0xb09921,0x625615,0x27220e,0xa27824]
            if let grad = CGGradient(colorsSpace: space, colors: shades.map(color) as CFArray, locations:nil) {
                g.drawRadialGradient(grad, startCenter:CGPoint(x:-55,y:-90),startRadius:2,
                                     endCenter:CGPoint(x:-47,y:-86),endRadius:168,options:.drawsAfterEndLocation)
            }
            oval(-65,-72,15,24,0xffeba1)
            g.restoreGState()
        }
        pear(228,304,0.19,1.06,false)
        pear(535,322,1.23,0.79,true)
        guard let image = g.makeImage() else { return nil }
        return try? Photo.normalized(image,id:"preview")
    }
}
