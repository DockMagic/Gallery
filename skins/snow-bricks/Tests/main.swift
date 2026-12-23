typealias Joint = SnowJoint
expectEqual(Joint.rise, 0.9)
expectEqual(Joint.cool, 1.2)
expectEqual(Joint.intensity(0, height: 0), 0)
expectEqual(Joint.intensity(0.5, height: 0), 1)
expectEqual(Joint.intensity(0.5, height: 1), 0)
expect(Joint.intensity(1, height: 1) > 0.999, "Rise reaches the upper seam")
expectEqual(Joint.gold(1), 0)
expect(Joint.gold(0.45) > 0.99, "Gold before the lower seam cools")
expectEqual(Joint.width, 2)
expectEqual(Joint.spill(0), 1)
expectEqual(Joint.spill(10), 1)
expectEqual(Joint.spill(18), 1)
expect(Joint.spill(20) > 0.6, "Amber reaches adjacent joints")
expectEqual(Joint.inset(side:true).width, 11)
for side in [false,true] {
    let pad = Joint.inset(side:side)
    let gap = side ? 3.0 : 6.0
    let between = gap + 2*(side ? pad.height : pad.width)
    expect(between - 2*Joint.width >= 5, "Visible brick between two seams")
    let edge = (side ? 2.5 : 4) + (side ? pad.width : pad.height)
    expect(edge - Joint.width >= 7, "Exposed outer course")
    for length in [45.0,225.0] {
        let width = (side ? 51 : length) - 2*pad.width
        let height = (side ? length : 40) - 2*pad.height
        expect(min(width,height) >= 28, "Carved block has room for content")
    }
}
