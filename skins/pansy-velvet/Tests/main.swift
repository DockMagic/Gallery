import SwiftUI

for height in [32.0,40,51,72,96] {
    for ratio in [0.75,1,1.5,3,5] {
        let size = CGSize(width:height*ratio,height:height)
        for progress in [0.0,0.38,0.7,1.0] {
            let tip = Ruffle.reach(size.width,progress)
            expect(tip >= 0 && tip < size.width/2,"Veins stop before centre")
            for phase in [0.0,1.6,3.2,4.8] {
                let layers = Ruffle.contours(size,progress,phase)
                expectEqual(layers.count,5)
                let bounds = CGRect(origin:.zero,size:size)
                expect(bounds.contains(layers[2].boundingRect),"Gold stays inside tile")
                expect(layers[4].contains(CGPoint(x:size.width/2,y:size.height/2)),"Solid centre")
                expect(layers[4].boundingRect.width > size.width*0.78,"Content width")
            }
        }
    }
}

for width in [128.0,172,220] {
    for phase in 0..<16 {
        let panels = Ruffle.contours(CGSize(width:width+6,height:40),1,Double(phase)*0.4)
        for y in 11...29 {
            for x in [4.0,width-4] {
                expect(panels[4].contains(CGPoint(x:x+3,y:Double(y))),"Clock and caption stay on velvet")
            }
        }
        expect(abs(panels[0].boundingRect.width - panels[4].boundingRect.width - 4) < 0.1,"Two point edge")
    }
}
