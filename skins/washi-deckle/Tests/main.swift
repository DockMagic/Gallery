import SwiftUI
expect(Wash.bloom > 0.2 && Wash.dry > Wash.bloom && Wash.dry < 1,"brief bloom with slower drying")
for side in [false,true] {
    for count in [1,3,6,24] {
        let length = CGFloat(count)*80+78
        let s = side ? CGSize(width:72,height:length) : CGSize(width:length,height:72)
        func rect(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat)->CGRect {
            side ? CGRect(x:y,y:x,width:h,height:w) : CGRect(x:x,y:y,width:w,height:h)
        }
        let tiles = (0..<count).map { rect(24+CGFloat($0)*80,6,72,60) }
        let buttons = [rect(4,30,16,12),rect(length-36,10,26,24),rect(length-36,38,26,24)]
        let obstacles = tiles+buttons+[rect(length-44,6,1,60)]
        let sheet = Sheet(size:s,side:side,tiles:tiles,obstacles:obstacles,buttons:buttons,active:0,control:nil,down:false)
        let outline = sheet.deckle(s)
        expect(CGRect(origin:.zero,size:s).insetBy(dx:0.6,dy:0.6).contains(outline.boundingRect),"transparent perimeter")
        let sites = sheet.flowerSites()
        expect(!sites.isEmpty && sites.count <= 4,"sparse flowers")
        for site in sites {
            expect(site.width >= 7.5 && !obstacles.contains(where:{$0.intersects(site)}),"whole flowers off controls")
            for x in [site.minX,site.maxX] {
                for y in [site.minY,site.maxY] { expect(outline.contains(CGPoint(x:x,y:y)),"inside paper") }
            }
        }
    }
}
// Conservative composite of all pigment layers and both rims on the darker ivory.
let transmission = pow(0.945,5.0)*pow(0.973,7.0)*pow(0.895,2.0)
func linear(_ paper:Double,_ ink:Double)->Double {
    pow((paper*transmission+ink*(1-transmission)+0.055)/1.055,2.4)
}
let luminance = 0.2126*linear(0.964,0.105)+0.7152*linear(0.92,0.185)+0.0722*linear(0.825,0.49)
expect((luminance+0.05)/0.05 > 4.5,"black on deepest pigment")
