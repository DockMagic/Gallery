import SwiftUI

extension Paint {
    static func crank(_ context: inout GraphicsContext, _ frame: CGRect, _ turn: Double) {
        guard frame.width > 0 else { return }
        var g = context
        g.place(frame.center,frame.width/40)
        g.pip(0,0,20,0x982338)
        g.enamel(Path(ellipseIn:CGRect(x:-18.7,y:-18.7,width:37.4,height:37.4)),
                 [0xFFFEE3,0xFFD65B,0xF49417])
        g.pip(0,0,15.6,0x753048)
        g.enamel(Path(ellipseIn:CGRect(x:-14,y:-14,width:28,height:28)),[0x46D8CF,0x006B85])
        // One moulded cross rotates as a unit. The coral grip marks one arm.
        g.rotate(by:.degrees(-18+turn))
        let horizontal = CGRect(x:-13,y:-3.65,width:26,height:7.3).rim(2.8)
        let vertical = CGRect(x:-3.65,y:-13,width:7.3,height:26).rim(2.8)
        for bar in [horizontal,vertical] { g.line(bar,0x08475A,2.6) }
        for bar in [horizontal,vertical] { g.fill(bar,with:.color(toy(0xFFF9EA))) }
        g.pip(0,-10,5,0xFFFFF2)
        g.pip(0,-10,3.7,red)
        g.pip(-1,-11,1.1,0xFFFFFF)
    }
}
