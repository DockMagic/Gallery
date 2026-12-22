import Foundation

struct Claim: Codable {
    var topic: String
    var title: String
    var fact: Bool
    var why: String

    init(_ topic: String = "My deck", _ title: String = "", _ fact: Bool = true, _ why: String = "") {
        self.topic = topic
        self.title = title
        self.fact = fact
        self.why = why
    }

    static let deck = [
        Claim("Animals","An octopus has three hearts.",true,"Two pump blood through the gills. The third sends oxygen-rich blood around the rest of the body."),
        Claim("Science","Lightning never strikes the same place twice.",false,"Tall objects often get hit repeatedly. A skyscraper can take many strikes in a single storm."),
        Claim("History","Cleopatra lived closer to the Moon landing than to the building of the Great Pyramid.",true,"The pyramid dates to around 2560 BCE. Cleopatra died in 30 BCE, less than 2,000 years before the 1969 landing."),
        Claim("Science","Venus takes longer to spin once than to orbit the Sun.",true,"One rotation takes about 243 Earth days. A trip around the Sun takes only about 225."),
        Claim("Animals","Bats are blind.",false,"Bats have working eyes. Many combine sight with a second way to navigate, listening for echoes."),
        Claim("History","Viking warriors usually wore horned helmets.",false,"Surviving Viking helmets lack horns. The famous silhouette owes much to 19th-century opera costumes."),
        Claim("Science","Glass in old windows slowly flows downhill.",false,"At room temperature glass behaves as a solid. Early glassmaking produced uneven panes from the start."),
        Claim("Animals","A blue whale breathes through two blowholes.",true,"Baleen whales such as blue whales have paired blowholes. Toothed whales have just one."),
        Claim("History","Rome was the first capital of a united Italy.",false,"Turin became the capital in 1861. Florence followed, then Rome in 1871."),
        Claim("Science","The Sun emits only yellow light.",false,"Sunlight mixes visible colors into white. Our atmosphere can scatter away enough blue light to give the Sun a warmer tint."),
        Claim("Animals","Penguins live wild north of the equator.",true,"The Galápagos penguin lives on islands that straddle the equator. Some swim just north of it."),
        Claim("History","Abraham Lincoln held a patent.",true,"In 1849 he patented a system of inflatable chambers to lift stranded boats over shoals."),
        Claim("Science","A year on Mercury lasts less than 90 Earth days.",true,"Mercury races around the Sun in about 88 Earth days. Its short orbit and high speed both help."),
        Claim("Animals","An ostrich hides from danger by burying its head.",false,"Ostriches lower their heads to tend eggs in shallow nests. From a distance the head can seem to disappear."),
        Claim("History","The Great Wall is visible to the naked eye from the Moon.",false,"For all its length, the wall is only a few meters wide in many places. At lunar distance it is far too narrow to resolve."),
        Claim("Science","Water can boil and freeze at the same time.",true,"At a precise low pressure and temperature called the triple point, ice, liquid water and vapor can coexist."),
        Claim("Animals","All sharks must swim nonstop to breathe.",false,"Some sharks can pump water over their gills while resting on the seabed."),
        Claim("History","People taught at Oxford before the Aztec Empire began.",true,"Teaching at Oxford goes back to at least 1096. The alliance that founded the Aztec Empire formed in 1428."),
        Claim("Science","There is no gravity on the space station in Earth orbit.",false,"Gravity keeps the station in orbit. Astronauts float because they and the station fall together around Earth."),
        Claim("Animals","A dolphin is more closely related to a cow than to a shark.",true,"Dolphins and cows share a mammalian ancestor. Sharks split from their family tree much earlier."),
        Claim("History","Ancient Romans used concrete.",true,"Roman builders mixed lime and volcanic ash with rubble. The dome of the Pantheon in Rome still shows what they could build."),
        Claim("Science","The far side of the Moon is always dark.",false,"The Moon keeps one face toward Earth as it orbits. At new moon, sunlight lights up the far side."),
        Claim("Animals","A butterfly can taste with its feet.",true,"Taste receptors on the legs help a female butterfly check whether a leaf will feed her young."),
        Claim("History","The printing press reached Europe before paper did.",false,"European mills made paper centuries before movable metal type transformed printing in Europe in the 1400s."),
        Claim("Science","A diamond and a pencil’s graphite are made of the same element.",true,"Both are carbon. Diamond has a rigid three-dimensional network while graphite has layers that slide apart."),
        Claim("Animals","A camel stores water in its hump.",false,"The hump stores fat. Camels conserve water in other ways, including producing very concentrated urine."),
        Claim("History","The Eiffel Tower opened before the first powered airplane flight by the Wright brothers.",true,"The tower opened in 1889. The brothers flew at Kitty Hawk in 1903, fourteen years later."),
        Claim("Science","Sound travels faster through water than through air.",true,"Water resists compression strongly. Sound travels through it at roughly 1,500 meters per second, over four times its speed in air."),
        Claim("Animals","A bull charges because the cape is red.",false,"Cattle have limited red-green color vision. The moving cape draws the charge."),
        Claim("History","The Titanic sank on its second Atlantic crossing.",false,"The ship struck an iceberg on its maiden voyage from Southampton to New York in April 1912."),
        Claim("Science","Summer happens because Earth is closer to the Sun.",false,"Earth’s tilt gives each hemisphere longer days and more direct sunlight in its summer. The two hemispheres have opposite seasons."),
        Claim("Animals","Some mammals lay eggs.",true,"Platypuses and echidnas hatch from eggs. Like other mammals, they feed their young milk."),
        Claim("History","The first artificial satellite orbited Earth before humans reached the South Pole.",false,"An expedition reached the pole in 1911. The first artificial Earth satellite launched in 1957."),
        Claim("Science","A compass needle points exactly to the geographic North Pole everywhere.",false,"A compass aligns with the local magnetic field. Its angle from true north varies with location and time."),
        Claim("Animals","A starfish can move using hundreds of tiny feet.",true,"Rows of tube feet line the undersides of its arms. A hydraulic system helps extend them."),
        Claim("History","The first Moon walkers left a mirror device on the Moon.",true,"In 1969 astronauts set up an array of reflectors. Scientists time returning laser pulses to measure the distance to the Moon.")
    ]
}
