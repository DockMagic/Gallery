for gauge: CGFloat in [4.6,5.2,6.5,9] {
    for multiple in 1...5 {
        for vertical in [false,true] {
            let w = CGFloat(multiple)*45
            let r = CGRect(x:0,y:0,width:vertical ? 45 : w,height:vertical ? w : 45)
            let dx = r.width > r.height*1.45 ? 0.95 : gauge*0.46
            let course = Course(r.insetBy(dx:dx,dy:gauge*0.5),gauge:gauge*0.37)
            for rows in [3,5] {
                expect(course.count % 18 == 0,"Whole colour and rib repeats")
                var valid = true
                for i in 0..<course.count {
                    let (p,_) = course.sample(i)
                    let next = (i+1)%course.count
                    let (q,_) = course.sample(next)
                    let d = hypot(p.x-q.x,p.y-q.y)
                    valid = valid && d > course.pitch*0.9 && d <= course.pitch+0.001
                    for step in 0..<18 {
                        for j in 0..<rows {
                            valid = valid && motif(i,row:j,rows:rows,step:step) == motif(next,row:j,rows:rows,step:step+1)
                        }
                    }
                }
                expect(valid,"Spacing and clockwise travel through the join")
            }
        }
    }
}
for rows in [3,5] {
    for colour in 0..<3 {
        let chart = rows == 5 ? ["..X...",".XXX..","XXOXX.",".XXX..","..X..."] : ["..X...","XXOXX.","..X..."]
        for (j,line) in chart.enumerated() {
            let expected = line.map { $0 == "X" ? colour : ($0 == "O" ? 4 : 3) }
            let actual = (0..<6).map { motif($0+colour*6,row:j,rows:rows,step:0) }
            expect(actual == expected,"Five-wide lozenge with cream centre and spacer")
        }
    }
}
