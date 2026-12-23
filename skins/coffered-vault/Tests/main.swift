import Foundation

func near(_ x: CGFloat,_ y: CGFloat) -> Bool { abs(x-y)<0.0001 }
for side in [false,true] {
    for h: CGFloat in [32,45,46.816,55,65,76,98] {
        for factor: CGFloat in [1,2,3,5] {
            let frame = CGRect(x:12,y:6,width:side ? h+16 : h*factor,height:h)
            let bay = Recess(frame,side:side)
            var preceding = bay.lip
            var count = 0
            let wide = !side && factor>1
            bay.steps { outer,inner,k in
                expect(outer.contains(inner) && inner.width>0 && inner.height>0,"Nested stone")
                expect(outer==preceding,"Joint continuity")
                expect(bay.rim(inner).allSatisfy { $0.x.isFinite && $0.y.isFinite },"Finite cuts")
                if wide {
                    expect(inner.minX-outer.minX>=1.8,"Readable return at either end")
                }
                count += 1
                preceding = inner
            }
            expect(count==3,"Three ledges")
            expect(near(preceding.width,bay.floor.width),"Ends at floor")
            if wide {
                expect(bay.floor.minX-frame.minX<=2,"Four points clear with six points of padding")
                expect(near(bay.floor.minX-bay.lip.minX,bay.lip.maxX-bay.floor.maxX),"Symmetric returns")
            }
            let goal = Sun.focus(frame,side:side,pressed:false)
            let press = Sun.focus(frame,side:side,pressed:true)
            expect(goal.slant>0 && press.slant<0 && goal.center-press.center>7,"Visible press response")
            if wide {
                expect(goal.radius*2 < frame.width*0.35,"Smaller than 35% of width")
                expect(goal.axis(h/2,tier:1)-goal.axis(-h/2,tier:1)>h,"Slanted projection")
                expect(goal.axis(0,tier:4)-goal.axis(0,tier:1)>6,"Displaced step lighting")
            }
            guard let entry = Passage.glide(from:nil,to:goal,at:0) else {
                expect(false,"Entry exists")
                continue
            }
            let mid = entry.sample(entry.duration/2)
            expect(mid.center-entry.from.center>25 && mid.center<goal.center,"Mid-glide preview")
            expect(near(entry.sample(entry.duration).center,goal.center),"Settles on target")
            let rest = RestingLight(target:goal,began:entry.duration)
            expect(near(rest.sample(entry.duration).center,goal.center),"No jump on settling")
            let creep = rest.sample(entry.duration+14)
            expect(near(creep.center,goal.center+5),"Five points of drift in 14 seconds")
            expect(near(rest.sample(entry.duration+28).center,goal.center),"Continues smoothly")
            var previous = goal.center
            for tick in 1...112 {
                let pos = rest.sample(entry.duration+Double(tick)/4).center
                expect(pos>=goal.center && pos<=goal.center+5.001 && abs(pos-previous)<0.15,"Slow creep")
                previous = pos
            }
            for direction: CGFloat in [-1,1] {
                let next = Sun.focus(frame.offsetBy(dx:direction*(frame.width+10),dy:direction*(h+6)),side:side,pressed:false)
                if let trip = Passage.glide(from:creep,to:next,at:0) {
                    expect(trip.sample(0)==creep,"Continue from current position")
                    var last = creep.center
                    for tick in 1...Int(trip.duration*30) {
                        let pos = trip.sample(Double(tick)/30).center
                        expect((pos-last)*direction>0 && (next.center-pos)*direction >= -0.001,"Monotone glide")
                        last = pos
                    }
                }
            }
            if let exit = Passage.glide(from:mid,to:nil,at:0) {
                expect(exit.to.center-mid.center>=29 && exit.sample(exit.duration).strength<0.001,"Drift out")
            }
            if h==45 && !side {
                print(frame.size,"end depth",bay.floor.minX-bay.lip.minX,"beam width",2*goal.radius,"motion",goal.center-entry.from.center,"seconds",entry.duration)
            }
        }
    }
}

func luminance(_ hex:Int) -> Double {
    func channel(_ x:Int) -> Double {
        let v = Double(x & 255)/255
        return v < 0.04045 ? v/12.92 : pow((v+0.055)/1.055,2.4)
    }
    return 0.2126*channel(hex>>16)+0.7152*channel(hex>>8)+0.0722*channel(hex)
}
for fg in [0xfff5dc,0xeadfc9] {
    for bg in [0x242323,0x443d36] {
        let contrast = (luminance(fg)+0.05)/(luminance(bg)+0.05)
        expect(contrast>4.5,"Ivory contrast")
    }
}
