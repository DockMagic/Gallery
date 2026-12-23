import SwiftUI

struct Portrait: View {
    let index: Int
    var body: some View {
        Canvas { g,s in
            let i = (0...5).contains(index) ? index : 0
            let skin = Color([0xfcc79b,0xbd734e,0xf1ac79,0x975438,0xffc89d,0xd88f5f][i])
            let hair = Color([0x48201b,0x231b20,0x80311d,0x18191b,0xe8ddd1,0x41241b][i])
            let suit = Color([0xd95139,0x498995,0x25877d,0x94374b,0x715287,0xb17b34][i])
            let lady = i % 2 == 0
            g.scaleBy(x:s.width/44,y:s.height/44)
            g.paint(circle(22,22,22))
            g.paint(circle(22,22,20.5),[Color(0xffe6ab),Color(0xad722e)],across:false)
            g.clip(to:circle(22,22,20.5))
            func oval(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ c:Color) {
                g.fill(Path(ellipseIn:CGRect(x:x,y:y,width:w,height:h)), with:.color(c))
            }
            func piece(_ p:[CGPoint],_ c:Color) { g.fill(polygon(p),with:.color(c)) }
            if lady {
                oval(10,9,25,23,hair)
                for x in [11.0,14,29,32] { g.dot(x,26,4,hair) }
            }
            g.fill(panel(18,24,8,13),with:.color(skin))
            oval(4,31,36,23,suit)
            piece([pt(14,31),pt(22,43),pt(30,31),pt(26,30),pt(22,33),pt(18,30)],cream)
            for side in [-1.0,1] {
                piece([pt(22+side*4,30),pt(22+side*12,34),pt(22+side*8,35),pt(22+side*10,37),pt(22,45)],ink.opacity(0.54))
                if !lady { piece([pt(22,34),pt(22+side*4,32),pt(22+side*4,36)], ink) }
                g.dot(22+side*8,20,2.3,skin)
            }
            oval(13,9,18,20,hair)
            oval(14,11,16,18,skin)
            piece([pt(14,18),pt(14,11),pt(26,10),pt(30,17),pt(22,14)],hair)
            for x in [18.5,25.5] {
                g.dot(x,20,1.15,ink)
                if i == 1 || i == 4 { g.stroke(circle(x,20,3.1),with:.color(ink),lineWidth:0.85) }
                if lady { g.dot(x,23,1.5,coral.opacity(0.65)) }
            }
            g.line([pt(20,24),pt(22,25),pt(24,24)],lady ? Color(0x932435):ink,1.2)
            if i == 3 || i == 5 { oval(17,22,10,3,hair) }
            if lady { for x in [13.0,31] { g.dot(x,24,1.6,cream) } }
            if i == 2 || i == 4 {
                g.line([pt(12,15),pt(21,11),pt(32,12)],suit,3)
                g.dot(30,12,3,cream)
                g.dot(30,12,1.6,coral)
            } else {
                let hat = i == 0 ? suit : ink
                g.fill(panel(12, i == 3 ? 2 : 5,20,i == 3 ? 12 : 10, lady ? 7 : 2),with:.color(hat))
                g.line([pt(12,11),pt(32,11)],lady ? cream : suit,2.4)
                oval(7,12,30,4,hat)
            }
        }.frame(width:40,height:40).accessibilityHidden(true)
    }
}
