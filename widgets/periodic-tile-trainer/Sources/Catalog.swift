import Foundation

struct Element: Identifiable {
    let id: Int
    let symbol, name, weight, fact: String
    init(_ id: Int, _ symbol: String, _ name: String, _ weight: String, _ fact: String) {
        self.id = id
        self.symbol = symbol
        self.name = name
        self.weight = weight
        self.fact = fact
    }

    // Detached series occupy a single gap in the main table.
    var row: Int {
        switch id {
        case 1...2: 1
        case 3...10: 2
        case 11...18: 3
        case 19...36: 4
        case 37...54: 5
        case 57...71: 8
        case 89...103: 9
        case 55...86: 6
        default: 7
        }
    }
    var period: Int { row > 7 ? row - 2 : row }
    var column: Int {
        switch id {
        case 1, 3...4: id == 1 ? 1 : id - 2
        case 2: 18
        case 5...10: id + 8
        case 11...12: id - 10
        case 13...18: id
        case 19...36: id - 18
        case 37...54: id - 36
        case 55...56: id - 54
        case 57...71: id - 53
        case 72...86: id - 68
        case 87...88: id - 86
        case 89...103: id - 85
        default: id - 100
        }
    }
    var family: String {
        if row == 8 { return "Lanthanide" }
        if row == 9 { return "Actinide" }
        if [1,6,7,8,15,16,34].contains(id) { return "Nonmetal" }
        if [5,14,32,33,51,52].contains(id) { return "Metalloid" }
        switch column {
        case 1: return "Alkali metal"
        case 2: return "Alkaline earth metal"
        case 3...12: return "Transition metal"
        case 17: return "Halogen"
        case 18: return "Noble gas"
        default: return "Post-transition metal"
        }
    }
    enum Sample { case gas, liquid, crystal, metal }
    var sample: Sample {
        switch id {
        case 1,2,7...10,17,18,36,54,86: .gas
        case 35,80: .liquid
        case 5,6,14...16,32...34,51...53,83,85,117,118: .crystal
        default: .metal
        }
    }

    static func daily(_ date: Date, zone: TimeZone = .current) -> Element {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let epoch = calendar.date(from: DateComponents(year: 2001, month: 1, day: 1))!
        let day = calendar.dateComponents([.day], from: epoch, to: calendar.startOfDay(for: date)).day ?? 0
        // 37 and 118 are coprime, so every specimen gets a turn.
        return all[((day % 118) * 37 % 118 + 118) % 118]
    }
    // Abridged weights https://ciaaw.org/abridged-atomic-weights.htm
    // Brackets denote a representative isotope's mass number.
    // https://ciaaw.org/radioactive-elements.htm
    static let all = [
        Element(1, "H", "Hydrogen", "1.0080", "The Sun shines by fusing hydrogen nuclei into helium."),
        Element(2, "He", "Helium", "4.0026", "Astronomers spotted helium in sunlight before anyone found it on Earth."),
        Element(3, "Li", "Lithium", "6.94", "Lithium is the lightest metal. Its name comes from the Greek word for stone."),
        Element(4, "Be", "Beryllium", "9.0122", "Emerald and aquamarine are both varieties of the beryllium mineral beryl."),
        Element(5, "B", "Boron", "10.81", "Boron helps laboratory glass withstand sudden changes in temperature."),
        Element(6, "C", "Carbon", "12.011", "Diamond and pencil graphite are carbon atoms stacked in different patterns."),
        Element(7, "N", "Nitrogen", "14.007", "Nearly four out of every five molecules in dry air are nitrogen."),
        Element(8, "O", "Oxygen", "15.999", "Liquid oxygen has a pale blue color and is attracted to a magnet."),
        Element(9, "F", "Fluorine", "18.998", "No other element pulls more strongly on shared electrons in a bond."),
        Element(10, "Ne", "Neon", "20.180", "Pure neon in a glowing sign gives off a fiery red-orange light."),
        Element(11, "Na", "Sodium", "22.990", "A trace of sodium can turn a flame brilliant yellow."),
        Element(12, "Mg", "Magnesium", "24.305", "A magnesium atom sits at the heart of each chlorophyll molecule in a leaf."),
        Element(13, "Al", "Aluminum", "26.982", "A nearly invisible oxide film protects aluminum from further corrosion."),
        Element(14, "Si", "Silicon", "28.085", "Silicon and oxygen form quartz, a major ingredient of beach sand."),
        Element(15, "P", "Phosphorus", "30.974", "Phosphate groups link the sugars along each backbone of DNA."),
        Element(16, "S", "Sulfur", "32.06", "Bright yellow sulfur burns with a blue flame."),
        Element(17, "Cl", "Chlorine", "35.45", "Table salt is a crystal lattice of alternating sodium and chloride ions."),
        Element(18, "Ar", "Argon", "39.95", "The name argon comes from a Greek word for idle. It rarely forms bonds."),
        Element(19, "K", "Potassium", "39.098", "The symbol K comes from kalium, an old name linked to plant ashes."),
        Element(20, "Ca", "Calcium", "40.078", "Eggshells, pearls and chalk are all made mostly of calcium carbonate."),
        Element(21, "Sc", "Scandium", "44.956", "A gap in the periodic table predicted scandium a decade before its discovery."),
        Element(22, "Ti", "Titanium", "47.867", "Titanium dioxide scatters light so well that it makes paint brilliantly white."),
        Element(23, "V", "Vanadium", "50.942", "Vanadium ions in four oxidation states can turn a solution violet, green, blue or yellow."),
        Element(24, "Cr", "Chromium", "51.996", "Traces of chromium make rubies red and many emeralds green."),
        Element(25, "Mn", "Manganese", "54.938", "A cluster of four manganese atoms helps plants split water during photosynthesis."),
        Element(26, "Fe", "Iron", "55.845", "Iron atoms in hemoglobin bind the oxygen that red blood cells carry."),
        Element(27, "Co", "Cobalt", "58.933", "Cobalt gives blue glass its color and vitamin B12 its central atom."),
        Element(28, "Ni", "Nickel", "58.693", "Many iron meteorites are natural alloys of iron and nickel."),
        Element(29, "Cu", "Copper", "63.546", "Copper in the oxygen carrier of an octopus turns its blood blue."),
        Element(30, "Zn", "Zinc", "65.38", "Zinc protects coated steel by corroding first, even around a scratch."),
        Element(31, "Ga", "Gallium", "69.723", "Gallium melts at about 30 °C, below normal human body temperature."),
        Element(32, "Ge", "Germanium", "72.630", "The first working transistor used a tiny piece of germanium."),
        Element(33, "As", "Arsenic", "74.922", "The vivid green of some nineteenth-century wallpapers came from arsenic pigments."),
        Element(34, "Se", "Selenium", "78.971", "Light makes gray selenium conduct electricity better, a trick used in early copiers."),
        Element(35, "Br", "Bromine", "79.904", "Bromine is the only nonmetal that is liquid at ordinary room temperature."),
        Element(36, "Kr", "Krypton", "83.798", "From 1960 to 1983, an orange-red line of krypton light defined the meter."),
        Element(37, "Rb", "Rubidium", "85.468", "Two deep red lines in its spectrum gave rubidium its name."),
        Element(38, "Sr", "Strontium", "87.62", "Strontium salts give fireworks their vivid red color."),
        Element(39, "Y", "Yttrium", "88.906", "Yttrium is one of four elements named for the Swedish village of Ytterby."),
        Element(40, "Zr", "Zirconium", "91.222", "Some zircon crystals in Australia are more than four billion years old."),
        Element(41, "Nb", "Niobium", "92.906", "An oxide film just nanometers thick can give niobium jewelry rainbow colors."),
        Element(42, "Mo", "Molybdenum", "95.95", "Many bacteria use a molybdenum enzyme to turn nitrogen gas into ammonia."),
        Element(43, "Tc", "Technetium", "[97]", "Technetium was the first element discovered by making it artificially."),
        Element(44, "Ru", "Ruthenium", "101.07", "A thin layer of ruthenium can help hard disks pack more data into less space."),
        Element(45, "Rh", "Rhodium", "102.91", "Rhodium takes its name from the rose color of some of its salts."),
        Element(46, "Pd", "Palladium", "106.42", "Palladium can absorb hundreds of times its own volume of hydrogen gas."),
        Element(47, "Ag", "Silver", "107.87", "Silver conducts electricity better than any other metal at room temperature."),
        Element(48, "Cd", "Cadmium", "112.41", "Cadmium sulfide gives the pigment cadmium yellow its sunny color."),
        Element(49, "In", "Indium", "114.82", "An indigo line in a spectrum revealed indium and inspired its name."),
        Element(50, "Sn", "Tin", "118.71", "Bending a bar of pure tin can make its crystals creak. This is called tin cry."),
        Element(51, "Sb", "Antimony", "121.76", "The symbol Sb comes from stibium, a Latin name for an ancient eye cosmetic."),
        Element(52, "Te", "Tellurium", "127.60", "Tellurium is named for Earth and its neighbor selenium for the Moon."),
        Element(53, "I", "Iodine", "126.90", "Dark iodine crystals release a striking violet vapor."),
        Element(54, "Xe", "Xenon", "131.29", "Ion engines accelerate charged xenon atoms to propel spacecraft."),
        Element(55, "Cs", "Cesium", "132.91", "Exactly 9,192,631,770 cycles of a cesium-133 transition define one second."),
        Element(56, "Ba", "Barium", "137.33", "Barium salts can color fireworks apple green."),
        Element(57, "La", "Lanthanum", "138.91", "Lanthanum oxide helps camera lenses bend light more strongly."),
        Element(58, "Ce", "Cerium", "140.12", "Cerium-rich alloys make the shower of sparks in a lighter."),
        Element(59, "Pr", "Praseodymium", "140.91", "Praseodymium and neodymium were once thought to be a single element, didymium."),
        Element(60, "Nd", "Neodymium", "144.24", "Neodymium magnets help tiny earphones move enough air to play music."),
        Element(61, "Pm", "Promethium", "[145]", "Promethium is the only lanthanide with no stable isotopes."),
        Element(62, "Sm", "Samarium", "150.36", "Samarium-cobalt magnets keep their strength even in hot motors."),
        Element(63, "Eu", "Europium", "151.96", "Europium compounds made vivid reds possible in color television tubes."),
        Element(64, "Gd", "Gadolinium", "157.25", "Gadolinium loses its ferromagnetism near room temperature."),
        Element(65, "Tb", "Terbium", "158.93", "Terbium compounds make the green light in many fluorescent lamps."),
        Element(66, "Dy", "Dysprosium", "162.50", "Its name comes from the Greek for hard to get. Separating it took many attempts."),
        Element(67, "Ho", "Holmium", "164.93", "Holmium is named for Stockholm, known in Latin as Holmia."),
        Element(68, "Er", "Erbium", "167.26", "Erbium atoms amplify pulses of light as they travel through optical fibers."),
        Element(69, "Tm", "Thulium", "168.93", "Thulium is named for Thule, a far northern land on ancient maps."),
        Element(70, "Yb", "Ytterbium", "173.05", "Optical clocks can count the vibrations of light absorbed by ytterbium atoms."),
        Element(71, "Lu", "Lutetium", "174.97", "Lutetium takes its name from Lutetia, the Roman name for Paris."),
        Element(72, "Hf", "Hafnium", "178.49", "Hafnium is named for Copenhagen, where X-rays revealed it in zircon."),
        Element(73, "Ta", "Tantalum", "180.95", "A thin tantalum oxide layer lets tiny capacitors store electric charge."),
        Element(74, "W", "Tungsten", "183.84", "Tungsten has the highest melting point of any pure metal, above 3,400 °C."),
        Element(75, "Re", "Rhenium", "186.21", "Rhenium helps turbine blades keep their strength in the heat of a jet engine."),
        Element(76, "Os", "Osmium", "190.23", "A sugar cube’s volume of osmium weighs about twice as much as the same volume of lead."),
        Element(77, "Ir", "Iridium", "192.22", "A global layer rich in iridium helped reveal the impact that ended the age of dinosaurs."),
        Element(78, "Pt", "Platinum", "195.08", "A platinum-iridium cylinder once defined the kilogram."),
        Element(79, "Au", "Gold", "196.97", "Gold leaf can be beaten so thin that light shines through it with a green tint."),
        Element(80, "Hg", "Mercury", "200.59", "Mercury is the only metal that stays liquid at 20 °C under ordinary pressure."),
        Element(81, "Tl", "Thallium", "204.38", "A bright green spectral line inspired its name, Greek for a young green shoot."),
        Element(82, "Pb", "Lead", "207.2", "The symbol Pb and the word plumbing both come from plumbum, Latin for lead."),
        Element(83, "Bi", "Bismuth", "208.98", "A thin oxide film makes stair-stepped bismuth crystals shimmer in rainbow colors."),
        Element(84, "Po", "Polonium", "[209]", "Marie Curie named polonium after her homeland, Poland."),
        Element(85, "At", "Astatine", "[210]", "Its name comes from the Greek for unstable. No known isotope lasts a day on average."),
        Element(86, "Rn", "Radon", "[222]", "Radon is a gas born when solid radium atoms decay."),
        Element(87, "Fr", "Francium", "[223]", "The longest-lived known francium isotope has a half-life of about 22 minutes."),
        Element(88, "Ra", "Radium", "[226]", "Early luminous dials used radiation from radium to make zinc sulfide glow."),
        Element(89, "Ac", "Actinium", "[227]", "Actinium takes its name from the Greek word for a ray of light."),
        Element(90, "Th", "Thorium", "232.04", "Thorium is named after Thor, the Norse god of thunder."),
        Element(91, "Pa", "Protactinium", "231.04", "Its name means before actinium. Protactinium-231 decays into actinium-227."),
        Element(92, "U", "Uranium", "238.03", "A little uranium in glass makes it glow bright green under ultraviolet light."),
        Element(93, "Np", "Neptunium", "[237]", "Just as Neptune follows Uranus, neptunium follows uranium."),
        Element(94, "Pu", "Plutonium", "[244]", "Heat from decaying plutonium-238 powers rovers on Mars."),
        Element(95, "Am", "Americium", "[243]", "Many smoke detectors use a tiny speck of americium to ionize the air."),
        Element(96, "Cm", "Curium", "[247]", "Curium sources have helped rovers identify elements in Martian rocks."),
        Element(97, "Bk", "Berkelium", "[247]", "Berkelium is named for the California city where it was first made."),
        Element(98, "Cf", "Californium", "[251]", "Californium-252 releases neutrons that can help locate water underground."),
        Element(99, "Es", "Einsteinium", "[252]", "Einsteinium was first found in debris from a thermonuclear test in 1952."),
        Element(100, "Fm", "Fermium", "[257]", "Fermium honors Enrico Fermi, who led the team behind the first nuclear reactor."),
        Element(101, "Md", "Mendelevium", "[258]", "The first mendelevium experiment identified just 17 atoms of the new element."),
        Element(102, "No", "Nobelium", "[259]", "Unlike most of its actinide neighbors, nobelium favors a charge of plus two in solution."),
        Element(103, "Lr", "Lawrencium", "[266]", "Lawrencium honors the inventor of the cyclotron, a circular particle accelerator."),
        Element(104, "Rf", "Rutherfordium", "[267]", "Rutherfordium honors the physicist whose team uncovered the atomic nucleus."),
        Element(105, "Db", "Dubnium", "[268]", "Dubnium is named for Dubna, a center for the discovery of heavy elements."),
        Element(106, "Sg", "Seaborgium", "[269]", "Glenn Seaborg was still alive when element 106 officially took his name."),
        Element(107, "Bh", "Bohrium", "[270]", "Bohrium honors Niels Bohr, who proposed distinct energy levels for electrons."),
        Element(108, "Hs", "Hassium", "[269]", "Hassium can form a volatile oxide much like its lighter neighbor osmium."),
        Element(109, "Mt", "Meitnerium", "[278]", "Meitnerium honors Lise Meitner, who helped explain nuclear fission."),
        Element(110, "Ds", "Darmstadtium", "[281]", "This element takes its name from Darmstadt, where its first atom was detected."),
        Element(111, "Rg", "Roentgenium", "[282]", "Roentgenium honors the physicist who discovered X-rays."),
        Element(112, "Cn", "Copernicium", "[285]", "Copernicium was made by firing zinc nuclei at lead. Their proton counts add up to 112."),
        Element(113, "Nh", "Nihonium", "[286]", "Nihonium was the first element whose discovery was credited to a team in Asia."),
        Element(114, "Fl", "Flerovium", "[290]", "Flerovium was first made by combining calcium and plutonium nuclei."),
        Element(115, "Mc", "Moscovium", "[290]", "The first nihonium atoms seen in Dubna appeared when moscovium decayed."),
        Element(116, "Lv", "Livermorium", "[293]", "A livermorium nucleus can lose an alpha particle and become flerovium."),
        Element(117, "Ts", "Tennessine", "[294]", "Tennessine was made by combining berkelium and calcium, with 97 and 20 protons."),
        Element(118, "Og", "Oganesson", "[294]", "Oganesson completes the seventh row with 118 protons in its nucleus.")
    ]
}
