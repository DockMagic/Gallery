import Foundation

for width: CGFloat in [37,45,90,225] {
    let b = CGRect(x:6,y:6,width:width,height:36)
    let t = Track(box:b,r:15)
    let start = t.point(0,5)
    let end = t.point(t.length,5)
    expect(hypot(start.x-end.x,start.y-end.y)<0.001,"closed seam")
    for i in 0...500 {
        let p = t.point(t.length*CGFloat(i)/500,5)
        let dx = max(0,abs(p.x-b.midX)-t.x/2)
        let dy = max(0,abs(p.y-b.midY)-t.y/2)
        expect(abs(hypot(dx,dy)-20)<0.001,"concentric offset")
    }
    for side in [false,true] {
        let h: CGFloat = side ? 56 : 48
        let scale = h/48
        let tile = CGRect(x:0,y:4,width:width,height:h-8)
        let track = Track.panel(tile,h,side)
        expect(track.x >= 0 && track.y >= 0,"radius fits")
        expect(track.box.midX == tile.midX && track.box.midY == tile.midY,"centred panel")
        for i in 0...100 {
            let f = CGFloat(i)/100
            let a = track.bands(f,1.6,false,scale)
            let b = track.bands(f,1.6+Double.pi/0.85,false,scale)
            let down = track.bands(f,1.6,true,scale)
            expect(a[0] > 2.05*scale && down[0] > a[0],"hover and press")
            for j in 1...3 {
                expect(a[j]-a[j-1] > 1.69*scale,"separate bands")
                expect(abs((a[j]-b[j])-(a[0]-b[0]))<0.001,"parallel movement")
            }
        }
        let low = track.bands(0.5,0,false,scale)[0]
        let high = track.bands(0,0,false,scale)[0]
        expect(high-low >= 2.49*scale,"visible travel")
    }
}
for side in [false,true] {
    let h: CGFloat = side ? 56 : 48
    let gauge = Track.panel(CGRect(x:0,y:4,width:40,height:h-8),h,side)
    let clearance = min(gauge.box.height,gauge.box.width)/2 - 15
    print("Gauge to ochre centre",clearance)
    expect(clearance >= 7.5,"gauge clearance")
    expect(gauge.box.minY > 0.675 && gauge.box.maxY < h-0.675,"full rim")
}
