
expectEqual(entities?.count, Optional(2125))
expectEqual(try? Format.html.convert("&Afr;&NotEqualTilde;", decode:true), Optional("𝔄≂̸"))
expectEqual(try? Format.html.convert("&#65;&#x1F600;", decode:true), Optional("A😀"))

for f in Format.allCases {
    for s in ["","abc","é✨ &<>\"' +/%\n","👋🏾","Hello, world!", String(repeating:"abc",count:2000)] {
        let roundTrip = try? f.convert(f.convert(s,decode:false),decode:true)
        expectEqual(roundTrip, Optional(s))
    }
    for reverse in [true,false] {
        let settings = RingModel.settings(f.rawValue + (reverse ? ":decode" : ":encode"))
        expect(settings == (f, reverse), "Settings round trip")
    }
}
let cases: [(Format,String,String?)] = [(.base,"YQ","a"),(.base,"Y Q==\n","a"),(.base,"abc!",nil),(.base,"====",nil),(.base,"/w==",nil),(.hex,"4a 6F","Jo"),(.hex,"1",nil),(.hex,"-0",nil),(.hex,"FF",nil),(.url,"%20+"," +"),(.url,"%zz",nil),(.url,"%FF",nil),(.html,"&copy;&#x1F600;&#65;","©😀A"),(.html,"&amp;lt;","&lt;"),(.html,"&#xD800;",nil),(.html,"&unknown;",nil),(.html,"&amp",nil)]
for (f,s,expected) in cases {
    let actual = try? f.convert(s,decode:true)
    expectEqual(actual, expected)
}

