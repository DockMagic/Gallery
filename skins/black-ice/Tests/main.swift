import SwiftUI
for side in [true,false] {
    for width:CGFloat in [45,70,110,225,280,360] {
        let box=CGRect(x:0,y:4,width:width,height:side ? 80 : 69)
        for press in [false,true] {
            let wave=Break(box,side:side,press:press)
            expect((6...9).contains(wave.start.length),"Launch distance")
            expect(wave.branches.count==2,"Two directions")
            for route in wave.branches {
                expect(route.length >= width+box.height-9,"Half perimeter")
                expect(route.slice(0,route.length).currentPoint == route.points.last,"Meets far seam")
                expect(route.slice(0,0).isEmpty,"No initial trace")
            }
            let lead=press ? 0.1 : 0.2
            let heal=press ? 0.7 : 2.0
            let full=lead+wave.duration
            expect(abs(wave.progress(-1,press:press).1-0.68)<0.001,"Preview")
            expect(abs(wave.progress(full,press:press).1-1)<0.001,"Full circuit")
            expect(abs(wave.progress(full+heal/2,press:press).2-0.5)<0.001,"Half frozen")
            expect(wave.progress(full+heal+0.01,press:press).2==1,"Completely frozen")
            if !press { print(width,side,wave.start.length,wave.branches.map{$0.length},wave.duration) }
        }
    }
    let r=CGRect(x:0,y:0,width:63,height:side ? 82 : 65)
    expect(ringClearance(r,side ? 88 : 77)-22.68>=8,"Ring buffer")
}
for count in 5...7 {
    for direction:CGFloat in [-1,1] {
        let air=AirColumn(origin:.zero,diameter:9,count:count,direction:direction,slant:3)
        expect(air.discs.count==count,"Stack count")
        for (a,b) in zip(air.discs,air.discs.dropFirst()) {
            expect(a.width==a.height && b.width==b.height,"Round air discs")
            expect(a.width>b.width && direction*(b.midX-a.midX)>0,"Deeper bubbles shrink")
        }
    }
}
for press in [false,true] {
    let wave=Break(CGRect(x:0,y:4,width:280,height:69),side:false,press:press)
    var strength=1.0
    for i in 0...30 {
        let t=wave.duration+(press ? 0.1 : 0.2)+(press ? 0.7 : 2.0)*Double(i)/30
        let (_,travel,frozen)=wave.progress(t,press:press)
        expect(travel>0.9999,"Entire fracture stays in place during freezing")
        let next=wave.frostStrength(frozen)
        expect(next<=strength && next>=0,"Frost dulls steadily")
        strength=next
    }
    expect(strength<0.0001,"No remaining glow")
}
for i in 0...20 {
    expect(abs(IceRoute.tipWidth(CGFloat(i))-0.06*CGFloat(i))<0.0001,"Needle width by distance")
}
for count in 5...7 {
    let stack=AirColumn(origin:P(x:24,y:8),diameter:8,count:count,direction:1,slant:1.5)
    for (a,b) in zip(stack.discs,stack.discs.dropFirst()) {
        let gap=hypot(a.midX-b.midX,a.midY-b.midY)-(a.width+b.width)/2
        expect(gap>=1 && gap<=2,"Air gap")
    }
}
for side in [false,true] {
    let height:CGFloat=side ? 88 : 77
    for width:CGFloat in [70,86,123,205,281,361] {
        let size:CGFloat=side ? 6.8 : 8.6
        let stack=AirColumn(origin:P(x:width-14,y:3.9+size/2),diameter:size,count:5,direction:-1,slant:size*0.19)
        for press in [false,true] {
            let cut=Break(CGRect(x:0,y:3.8,width:width,height:height-7.6),side:side,press:press,columns:[stack])
            for route in cut.branches {
                for (a,b) in zip(route.points,route.points.dropFirst()) {
                    let dx=b.x-a.x, dy=b.y-a.y
                    let length=hypot(dx,dy)
                    expect(length<25.5,"Short segments")
                    for disc in stack.discs {
                        let projection=((disc.midX-a.x)*dx+(disc.midY-a.y)*dy)/(length*length)
                        let t=min(1,max(0,projection))
                        let distance=hypot(a.x+t*dx-disc.midX,a.y+t*dy-disc.midY)
                        expect(distance>disc.width/2+0.6,"Crack avoids bubble at width \(width)")
                    }
                }
            }
        }
    }
}
