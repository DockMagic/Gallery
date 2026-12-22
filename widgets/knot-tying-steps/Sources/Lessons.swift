import SwiftUI

struct Node {
    var x,y,z: Double
    var step: Int
    init(_ x:Double,_ y:Double,_ z:Double,_ step:Int) {
        self.x=x; self.y=y; self.z=z; self.step=step
    }
}
struct Lesson {
    let name, use:String
    let lines:[String]
    let cords:[[Node]]
    var pole:Bool = false
    var post:Bool = false
}
let lessons = [
 Lesson(name:"Bowline",use:"Make a fixed loop",lines:[
 "Cross the red end over the long part to make a small loop.",
 "Curve the end around to form the large loop.",
 "Pass under the right rim and up through the small loop.",
 "Wrap behind the long part, then bring the end back up.",
 "Go down through the small loop. Hold the tail and loop together and pull the long part."],
 cords:[[
 .init(16,104,1,0),.init(103,104,1,0),.init(165,104,1,0),.init(187,71,1,0),.init(163,37,1,0),.init(118,41,1,0),.init(103,78,1,0),.init(104,127,3,0),
 .init(146,165,2,1),.init(268,167,2,1),.init(330,126,2,1),.init(320,52,2,1),.init(257,32,2,1),.init(211,48,0,1),
 .init(157,62,0,2),.init(81,63,4,2),
 .init(51,82,0,3),.init(52,133,0,3),.init(97,151,0,3),.init(135,124,4,3),.init(144,84,4,3),
 .init(208,89,0,4),.init(257,104,0,4)
 ]]),
 Lesson(name:"Clove Hitch",use:"Wrap a rail",lines:[
 "Bring the end up across the front of the rail.",
 "Take it behind the rail and out below.",
 "Cross diagonally over the first turn.",
 "Wrap behind again. Tuck under the diagonal and pull both ends."],
 cords:[[
 .init(199,170,3,0),.init(165,120,3,0),.init(142,47,3,0),.init(131,22,3,0),
 .init(110,38,-1,1),.init(106,146,-1,1),.init(122,164,3,1),
 .init(160,133,5,2),.init(220,61,5,2),.init(252,26,5,2),
 .init(271,44,-1,3),.init(270,144,-1,3),.init(250,164,3,3),.init(230,139,3,3),.init(210,75,3,3),.init(194,20,3,3)
 ]],pole:true),
 Lesson(name:"Figure Eight",use:"Tie a stopper",lines:[
 "Make a loop by crossing the end over the long part.",
 "Sweep left and pass under the long part.",
 "Bring the end over the near side of the loop.",
 "Feed it down through the opening and pull both ends snug."],
 cords:[[
 .init(20,93,2,0),.init(110,92,2,0),.init(196,72,2,0),.init(267,34,2,0),.init(295,53,2,0),.init(295,114,2,0),.init(273,150,2,0),.init(218,124,2,0),.init(161,54,4,0),
 .init(103,30,0,1),.init(62,73,0,1),.init(76,143,0,1),.init(132,156,0,1),
 .init(190,119,4,2),.init(252,92,4,2),
 .init(341,88,0,3)
 ]]),
 Lesson(name:"Reef Knot",use:"Bind a bundle",lines:[
 "Start with red on the right. Cross red over green.",
 "Wrap red under green. Red is now on the left.",
 "Bring red up on the left. Cross it over green again.",
 "Tuck red under and back out. Pull the pairs apart."],
 cords:[[
 .init(337,124,3,0),.init(254,124,3,0),.init(168,147,0,1),
 .init(119,147,3,1),.init(91,96,3,1),
 .init(119,43,3,2),.init(181,40,0,3),
 .init(254,66,0,3),.init(337,66,3,3)
 ],[
 .init(23,115,1,0),.init(128,115,1,0),.init(175,111,1,0),.init(235,166,1,0),
 .init(281,130,1,1),.init(287,96,1,2),
 .init(268,32,1,2),.init(232,24,1,2),.init(175,79,1,2),
 .init(62,75,1,2),.init(23,75,1,3)
 ]]),
 Lesson(name:"Two Half Hitches",use:"Fasten to a post",lines:[
 "Take the red end around the post.",
 "Cross over the long part, then wrap behind it.",
 "Cross over the first turn and down through the gap beside the long part.",
 "Wrap behind again. Tuck under the diagonal and slide both hitches snug."],
 cords:[[
 .init(340,98,2,0),.init(141,98,2,0),.init(66,102,2,0),.init(25,74,2,0),.init(42,32,2,0),.init(157,23,3,0),
 .init(208,66,3,1),.init(206,140,3,1),.init(180,165,3,1),.init(155,144,0,1),.init(143,65,0,1),
 .init(163,47,5,2),.init(227,127,5,2),
 .init(291,165,5,3),.init(320,140,0,3),.init(320,56,0,3),.init(296,26,3,3),.init(263,50,3,3),.init(247,174,3,3)
 ]],post:true)
]
