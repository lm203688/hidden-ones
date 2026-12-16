import Foundation

// MARK: - Domains

public struct DyatlovPerson: Codable, Equatable, Hashable, Sendable {
    public let id: Int
    public let name: String
    public let role: String
    public let mark: String

    public init(id: Int, name: String, role: String, mark: String) {
        self.id = id
        self.name = name
        self.role = role
        self.mark = mark
    }
}

public struct DyatlovTimeSlot: Codable, Equatable, Hashable, Sendable {
    public let id: Int
    public let label: String
    public let detail: String

    public init(id: Int, label: String, detail: String) {
        self.id = id
        self.label = label
        self.detail = detail
    }
}

public struct DyatlovCause: Codable, Equatable, Hashable, Sendable {
    public let id: Int
    public let name: String
    public let detail: String

    public init(id: Int, name: String, detail: String) {
        self.id = id
        self.name = name
        self.detail = detail
    }
}

public enum DyatlovAxis: String, Codable, CaseIterable, Sendable {
    case who, time, why

    public var title: String {
        switch self {
        case .who: return "WHO"
        case .time: return "WHEN"
        case .why: return "WHY"
        }
    }

    public var prompt: String {
        switch self {
        case .who: return "Whose hand changed the scene?"
        case .time: return "At what moment did it turn?"
        case .why: return "What caused the nine to leave?"
        }
    }
}

public struct DyatlovSolution: Codable, Equatable, Hashable, Sendable {
    public let who: Int
    public let whenSlot: Int
    public let why: Int

    public init(who: Int, whenSlot: Int, why: Int) {
        self.who = who
        self.whenSlot = whenSlot
        self.why = why
    }

    public func value(for axis: DyatlovAxis) -> Int {
        switch axis {
        case .who: return who
        case .time: return whenSlot
        case .why: return why
        }
    }
}

public struct DyatlovElimination: Codable, Equatable, Hashable, Sendable {
    public let axis: DyatlovAxis
    public let index: Int

    public init(axis: DyatlovAxis, index: Int) {
        self.axis = axis
        self.index = index
    }
}

public enum DyatlovClueKind: String, Codable, Sendable {
    case evidence, testimony
}

public struct DyatlovClue: Codable, Equatable, Hashable, Sendable {
    public let id: String
    public let kind: DyatlovClueKind
    public let title: String
    public let detail: String
    public let source: String
    public let rulesOut: [DyatlovElimination]

    public init(id: String, kind: DyatlovClueKind, title: String, detail: String,
                source: String, rulesOut: [DyatlovElimination]) {
        self.id = id
        self.kind = kind
        self.title = title
        self.detail = detail
        self.source = source
        self.rulesOut = rulesOut
    }
}

public struct DyatlovCaseSpec: Codable, Equatable, Hashable, Sendable {
    public let id: Int
    public let chapter: Int
    public let label: String
    public let title: String
    public let location: String
    public let summary: String
    public let solution: DyatlovSolution
    public let clues: [DyatlovClue]
    public let epilogue: String
    public let synthesisRefs: [Int]

    public init(id: Int, chapter: Int, label: String, title: String, location: String,
                summary: String, solution: DyatlovSolution, clues: [DyatlovClue],
                epilogue: String, synthesisRefs: [Int]) {
        self.id = id
        self.chapter = chapter
        self.label = label
        self.title = title
        self.location = location
        self.summary = summary
        self.solution = solution
        self.clues = clues
        self.epilogue = epilogue
        self.synthesisRefs = synthesisRefs
    }

    public var isSynthesis: Bool { !synthesisRefs.isEmpty }

    public var evidenceClues: [DyatlovClue] { clues.filter { $0.kind == .evidence } }
    public var testimonyClues: [DyatlovClue] { clues.filter { $0.kind == .testimony } }

    public var allEliminations: [DyatlovElimination] {
        clues.flatMap { $0.rulesOut }
    }

    public func eliminatedIndices(for axis: DyatlovAxis) -> Set<Int> {
        Set(allEliminations.filter { $0.axis == axis }.map { $0.index })
    }

    /// Axis-by-axis unique-solution proof. Each wrong option is ruled out by at
    /// least one clue, and no clue ever rules out the true answer.
    public func validationIssues() -> [String] {
        var issues: [String] = []
        if whoOutOfRange { issues.append("case \(id): who out of range") }
        if whenSlotOutOfRange { issues.append("case \(id): when out of range") }
        if whyOutOfRange { issues.append("case \(id): why out of range") }
        if clues.count < 3 { issues.append("case \(id): too few clues") }
        for axis in DyatlovAxis.allCases {
            let count = DyatlovCatalog.optionCount(for: axis)
            let sol = solution.value(for: axis)
            guard sol >= 0 && sol < count else { continue }
            let eliminated = eliminatedIndices(for: axis)
            if eliminated.contains(sol) {
                issues.append("case \(id): \(axis.rawValue) solution is ruled out")
            }
            let expected = Set(0..<count).subtracting([sol])
            if !expected.isSubset(of: eliminated) {
                issues.append("case \(id): \(axis.rawValue) has \(expected.subtracting(eliminated).count) unresolved wrong options")
            }
        }
        let ids = clues.map { $0.id }
        if Set(ids).count != ids.count { issues.append("case \(id): duplicate clue id") }
        if !synthesisRefs.isEmpty && synthesisRefs != Array(0..<10) {
            issues.append("case \(id): synthesis must reference cases 0..<10")
        }
        if isSynthesis && clues.count < 4 {
            issues.append("case \(id): synthesis needs at least four clues")
        }
        return issues
    }

    private var whoOutOfRange: Bool {
        solution.who < 0 || solution.who >= DyatlovCatalog.people.count
    }
    private var whenSlotOutOfRange: Bool {
        solution.whenSlot < 0 || solution.whenSlot >= DyatlovCatalog.times.count
    }
    private var whyOutOfRange: Bool {
        solution.why < 0 || solution.why >= DyatlovCatalog.causes.count
    }
}

public struct DyatlovChapter: Codable, Equatable, Hashable, Sendable {
    public let id: Int
    public let numeral: String
    public let title: String
    public let subtitle: String

    public init(id: Int, numeral: String, title: String, subtitle: String) {
        self.id = id
        self.numeral = numeral
        self.title = title
        self.subtitle = subtitle
    }
}

// MARK: - Catalog

public enum DyatlovCatalog {
    public static let caseCount = 12
    public static let casesPerChapter = 4
    public static let chapterCount = 3

    public static let people: [DyatlovPerson] = [
        DyatlovPerson(id: 0, name: "Mara Voss", role: "Expedition lead", mark: "MV"),
        DyatlovPerson(id: 1, name: "Ilya Bren", role: "Radio operator", mark: "IB"),
        DyatlovPerson(id: 2, name: "Toma Kade", role: "Physician", mark: "TK"),
        DyatlovPerson(id: 3, name: "Sena Mor", role: "Cartographer", mark: "SM"),
        DyatlovPerson(id: 4, name: "Lira Penn", role: "Photographer", mark: "LP"),
        DyatlovPerson(id: 5, name: "Oren Vale", role: "Geologist", mark: "OV"),
        DyatlovPerson(id: 6, name: "Dax Hollow", role: "Guide", mark: "DH"),
        DyatlovPerson(id: 7, name: "Nika Sor", role: "Archivist", mark: "NS"),
        DyatlovPerson(id: 8, name: "Pavel Rusk", role: "Student", mark: "PR")
    ]

    public static let times: [DyatlovTimeSlot] = [
        DyatlovTimeSlot(id: 0, label: "20:10 · DUSK", detail: "Tent pitched, stove lit"),
        DyatlovTimeSlot(id: 1, label: "22:40 · FIRST WATCH", detail: "Wind turns north"),
        DyatlovTimeSlot(id: 2, label: "00:15 · MIDNIGHT", detail: "Slope begins to move"),
        DyatlovTimeSlot(id: 3, label: "02:05 · BEFORE DAWN", detail: "Return line crossed")
    ]

    public static let causes: [DyatlovCause] = [
        DyatlovCause(id: 0, name: "Slab fracture", detail: "A wind-loaded snow slab released above the tent."),
        DyatlovCause(id: 1, name: "Katabatic wind", detail: "A ground-hugging gust tore the ridge line open."),
        DyatlovCause(id: 2, name: "Stove monoxide", detail: "The choked stove filled the tent with carbon monoxide."),
        DyatlovCause(id: 3, name: "Cold exposure", detail: "The temperature fell faster than gear could compensate."),
        DyatlovCause(id: 4, name: "Staged evidence", detail: "Someone rearranged the camp to hide a human decision."),
        DyatlovCause(id: 5, name: "Signal burn", detail: "A sealed test coil discharged into the ravine.")
    ]

    public static let chapters: [DyatlovChapter] = [
        DyatlovChapter(id: 0, numeral: "I", title: "The Tent", subtitle: "Four scenes inside the canvas."),
        DyatlovChapter(id: 1, numeral: "II", title: "The Slope", subtitle: "Four trails down the ridge."),
        DyatlovChapter(id: 2, numeral: "III", title: "The Nine", subtitle: "Four reconstructions, two of them synthesis.")
    ]

    public static func optionCount(for axis: DyatlovAxis) -> Int {
        switch axis {
        case .who: return people.count
        case .time: return times.count
        case .why: return causes.count
        }
    }

    public static func label(axis: DyatlovAxis, index: Int) -> String {
        switch axis {
        case .who:
            guard index >= 0, index < people.count else { return "—" }
            return people[index].name
        case .time:
            guard index >= 0, index < times.count else { return "—" }
            return times[index].label
        case .why:
            guard index >= 0, index < causes.count else { return "—" }
            return causes[index].name
        }
    }

    public static func clueRuleLine(_ elimination: DyatlovElimination) -> String {
        let axisPrefix: String
        switch elimination.axis {
        case .who: axisPrefix = "WHO"
        case .time: axisPrefix = "WHEN"
        case .why: axisPrefix = "WHY"
        }
        return "\(axisPrefix) ≠ \(label(axis: elimination.axis, index: elimination.index))"
    }

    private static func buildClues(caseID: Int,
                                   solution: DyatlovSolution,
                                   evidence: [(String, String)],
                                   testimony: [(Int, String)]) -> [DyatlovClue] {
        var wrong: [DyatlovElimination] = []
        for i in 0..<people.count where i != solution.who {
            wrong.append(DyatlovElimination(axis: .who, index: i))
        }
        for i in 0..<times.count where i != solution.whenSlot {
            wrong.append(DyatlovElimination(axis: .time, index: i))
        }
        for i in 0..<causes.count where i != solution.why {
            wrong.append(DyatlovElimination(axis: .why, index: i))
        }

        let total = evidence.count + testimony.count
        var buckets = [[DyatlovElimination]](repeating: [], count: total)
        for (n, item) in wrong.enumerated() {
            buckets[n % total].append(item)
        }

        var clues: [DyatlovClue] = []
        for (i, pair) in evidence.enumerated() {
            clues.append(DyatlovClue(
                id: "c\(String(format: "%02d", caseID))-e\(i)",
                kind: .evidence,
                title: pair.0,
                detail: pair.1,
                source: "SCENE",
                rulesOut: sorted(buckets[i])
            ))
        }
        for (i, pair) in testimony.enumerated() {
            let person = people[min(max(pair.0, 0), people.count - 1)]
            clues.append(DyatlovClue(
                id: "c\(String(format: "%02d", caseID))-t\(i)",
                kind: .testimony,
                title: "\(person.name) — statement",
                detail: pair.1,
                source: person.name,
                rulesOut: sorted(buckets[evidence.count + i])
            ))
        }
        return clues
    }

    private static func sorted(_ items: [DyatlovElimination]) -> [DyatlovElimination] {
        let order: [DyatlovAxis: Int] = [.who: 0, .time: 1, .why: 2]
        return items.sorted {
            let a = order[$0.axis] ?? 0
            let b = order[$1.axis] ?? 0
            return a == b ? $0.index < $1.index : a < b
        }
    }

    public static let cases: [DyatlovCaseSpec] = {
        let solutions: [DyatlovSolution] = [
            DyatlovSolution(who: 2, whenSlot: 1, why: 2),
            DyatlovSolution(who: 4, whenSlot: 2, why: 1),
            DyatlovSolution(who: 0, whenSlot: 3, why: 3),
            DyatlovSolution(who: 6, whenSlot: 0, why: 4),
            DyatlovSolution(who: 5, whenSlot: 2, why: 0),
            DyatlovSolution(who: 8, whenSlot: 3, why: 5),
            DyatlovSolution(who: 1, whenSlot: 1, why: 4),
            DyatlovSolution(who: 3, whenSlot: 0, why: 5),
            DyatlovSolution(who: 7, whenSlot: 2, why: 2),
            DyatlovSolution(who: 4, whenSlot: 1, why: 4),
            DyatlovSolution(who: 0, whenSlot: 3, why: 0),
            DyatlovSolution(who: 5, whenSlot: 2, why: 1)
        ]

        let titles = [
            "The Empty Tent", "The Cut Canvas", "The Cold Stove", "The Missing Boots",
            "The Cedar Line", "The Ravine Lantern", "The Second Compass", "The Radio Silence",
            "The Snow Table", "The False Trail", "The Nine Shadows", "The Last Return"
        ]
        let locations = [
            "Kholat Ridge · Camp 1079", "Kholat Ridge · North Wall", "Kholat Ridge · Cache",
            "Kholat Ridge · Store Tent", "Cedar Valley · 4 km east", "Ravine · 6 km east",
            "Kholat Ridge · Radio Tent", "Kholat Ridge · Relay Shed",
            "Kholat Ridge · Archivist's Tent", "Kholat Ridge · Outer Track",
            "Kholat Ridge · full reconstruction", "Cedar Valley · final reconstruction"
        ]
        let summaries = [
            "The tent is open from inside, nine sets of prints run downhill, and the stove is still warm. Establish whose hand was last inside and when the air turned.",
            "A clean diagonal cut runs the length of the canvas, too straight for claws and too high for a fall. Identify whose hand held the blade and what brought the wall down.",
            "The stove went out before midnight and frost formed inside the cups. Reconstruct who gave the order to leave and why the cold won the tent.",
            "A pair of boots was carried into a neat row on the snow. Find who arranged the scene and when the first print was placed.",
            "Four bodies lie under the cedar branches and a fire nobody admits lighting. Reconstruct what brought the party down from the ridge.",
            "A lantern burns under a snow bridge and a sealed coil hums beside it. Identify whose experiment discharged and when.",
            "Two compasses disagree by forty degrees and the radio log has been neatly rewritten. Find who edited the record and when.",
            "The emergency relay was switched off at dusk and a coil was left warm. Determine whose order silenced it and why.",
            "A table of snow cores has been arranged to prove the storm came from the north. Check who built the table and when the midnight row was set.",
            "A third trail appears downhill, made by boots belonging to someone still inside the tent. Find who walked it and when.",
            "Ten scenes collapse into one: the stove, the cut canvas, the staged boots, the trigger. Synthesize the previous ten files to name who held the expedition together and when it broke.",
            "Ten scenes, one surviving line of footprints. Complete the synthesis: who read the wind first, and at what moment?"
        ]
        let epilogues = [
            "The stove's sweet air was the first warning. Toma Kade smelled it at first watch and kicked the tent open; everything after that was flight.",
            "The wall did not fall inward by itself. Lira Penn cut the canvas at midnight to let the ridge wind pass through, and the camp read the cut as an attack.",
            "Mara Voss called the leave before dawn, when the cups had frozen to the floor. The cold was not an accident of weather; it was the clock she was racing.",
            "Dax Hollow built the neat boot row at dusk to hide how many had already gone. The guide's knot gave him away.",
            "Oren Vale had marked the loaded slab that afternoon. At midnight it cracked along the line he had drawn, and the cedar took the first impact.",
            "Pavel Rusk carried the coil for a graduation experiment. At before-dawn it discharged under the snow bridge, and the blue flash sent the party running.",
            "Ilya Bren rewrote the first-watch log at 22:40 to cover a test call. The hard-graphite shavings betrayed the edit.",
            "Sena Mor ordered the relay dark at dusk so her signal table would not be interrupted. The silence was a choice, not a failure.",
            "Nika Sor set the midnight row while the choked stove fed its exhaust into the table tent. The soot in the cores proved the monoxide.",
            "Lira Penn walked the false trail at first watch with a lantern and a spare pair of boots. She was staging a scene she had already photographed.",
            "Mara Voss gave the order before dawn, the moment the loaded slab let go above the ridge. Every earlier scene was someone trying to outrun that decision.",
            "Oren Vale read the ground-hugging gust at midnight before anyone else named it. The cut canvas, the staged trail, the lantern: all of it unfolded under that wind."
        ]

        let evidence: [[(String, String)]] = [
            [
                ("Tent stove", "The stove holds a full load of dry fuel. The flue damper is closed almost shut."),
                ("Canvas flap", "The inner tie is snapped outward. No slush was tracked back in."),
                ("Boot line", "Nine prints leave the threshold at a run; one pair turns uphill first."),
                ("Pocket watch", "Stopped at 22:43, crystal warm when recovered at dawn.")
            ],
            [
                ("Cut edge", "One stroke, made by a right hand leaning uphill. A lens cap lay beside it."),
                ("Tent stake", "The north peg was pulled clean and re-seated by hand after the wind changed."),
                ("Snow fan", "A ground-hugging gust pattern fans east, not down the slope."),
                ("Camera strap", "Cut at the buckle, not torn. The film canister is gone.")
            ],
            [
                ("Thermos", "Still hot at 02:00. Someone poured tea and left the lid on the snow."),
                ("Ice rime", "Forms on the inner canvas only after two hours below minus thirty."),
                ("Stove door", "Opened from outside with a tent peg; the latch was frozen, not forced."),
                ("First aid tin", "Bandages and a rescue blanket are missing. Two strips were cut neatly.")
            ],
            [
                ("Boot row", "Three pairs, aligned toe-out and brushed clean. A fourth pair was left inside."),
                ("Snow crust", "Undisturbed until 20:10; the prints above it were placed after the crust hardened."),
                ("Twine knot", "A guide's hitch, tied slowly and without panic."),
                ("Supply ledger", "One line is struck through and rewritten in a different pen.")
            ],
            [
                ("Cedar crown", "Shattered from above by a slab edge; the debris lies under fresh snow."),
                ("Fire pit", "Warm ash but no matches. A torn map edge is caught in the bark."),
                ("Slope profile", "A wind-loaded slab sits above the tree line, its crown cracked at midnight."),
                ("Felt boot", "Printed twice at the tree line, then once in drag marks.")
            ],
            [
                ("Sealed device", "A porcelain coil in a grounded case; the school's inventory tag is still on the lid."),
                ("Lantern", "Refilled at 02:05. The wick was trimmed with precision."),
                ("Snow bridge", "Scorch marks radiate upward from the ravine floor, not down from the ridge."),
                ("Test notes", "A page of hand-drawn discharge curves, signed with a student's initials.")
            ],
            [
                ("Compass pair", "One needle is bent around a magnet; the other points true."),
                ("Radio log", "The first-watch entry is clean; the earlier ink has been scraped away."),
                ("Battery bank", "Warm at 22:40. The set was keyed from the tent, not from the slope."),
                ("Pencil shavings", "Hard graphite on the logbook; a soft pencil rests in the nearby cup.")
            ],
            [
                ("Relay switch", "Thrown by hand at 20:10; the safety pin was never pulled."),
                ("Coil", "Warm for an hour after dusk. The case sits beside the radio, not on the ridge."),
                ("Logbook", "One line reads TEST BLACKOUT. The hand matches the map table."),
                ("Signal sheet", "A coordinate table tuned to a discharge coil, not to a rescue channel.")
            ],
            [
                ("Snow table", "Cores are stacked in a grid, each tagged with a time. The midnight row is fresh."),
                ("Stove funnel", "The flue dumps exhaust into the roof of the table tent; the snow cores are soot-stained."),
                ("Archive key", "Held by the archivist. It opens the sample cabinet at midnight."),
                ("Clean gloves", "One pair lies by the table, fingertips still damp.")
            ],
            [
                ("Track spacing", "Even pace, no drag. The walker carried a lantern in the right hand."),
                ("Boot print", "Matches the photographer's spare pair. The left sole has a carved notch."),
                ("Rope marker", "Tied at first watch; the knot is loose and recent."),
                ("Film frame", "A discarded film frame shows the photographer on the ridge while the tent is behind her.")
            ],
            [
                ("Synthesis A", "Files 01-04 place the first warning at the tent, before the slope moved."),
                ("Synthesis B", "Files 05-09 tie every departure to a command made before the ridge cleared."),
                ("Synthesis C", "The lead's route notes stop at before-dawn, then resume in another hand."),
                ("Synthesis D", "The stove test, the cut canvas, and the false trail all serve one decision: leave the ridge.")
            ],
            [
                ("Synthesis E", "Ten files converge on one hour: midnight, when the north wall turned inward."),
                ("Synthesis F", "The geologist's first notes describe a ground-hugging gust, not a slab."),
                ("Synthesis G", "The cut canvas was a shelter decision under that gust."),
                ("Synthesis H", "The staged trail kept the others looking downslope while the wind came across.")
            ]
        ]

        let testimony: [[(Int, String)]] = [
            [
                (1, "I heard the flue rattle twice, then someone kicked the stove door shut."),
                (2, "Mara called the sweep at dusk. By first watch the air tasted sweet.")
            ],
            [
                (5, "At midnight the whole wall breathed inward. Lira was still awake with her camera."),
                (3, "The wind turned north at first watch. It screamed along the ridge, not down it.")
            ],
            [
                (6, "Mara checked the ridge line before dawn. She knew the cold had won the tent."),
                (7, "At dusk the stove was lit. By before-dawn the cups had frozen to the floor.")
            ],
            [
                (8, "Dax asked for a count of boots at dusk. He said the record had to match."),
                (2, "At 20:10 the camp was still calm. I saw Dax carry something to the snow.")
            ],
            [
                (5, "I told the lead the slab above the ridge was loaded. At midnight the slope answered."),
                (4, "The cedar was the only shelter. Someone had already cleared the branches.")
            ],
            [
                (0, "Pavel carried a test case from the university. He would not leave it behind."),
                (1, "At before dawn we saw a blue flash from the ravine. It lasted one second.")
            ],
            [
                (3, "Ilya never let anyone touch the radio. He logged the wind at first watch."),
                (7, "At first watch the antenna hummed. The entry they read back did not match.")
            ],
            [
                (1, "Sena asked me to hold the relay until she finished her table at dusk."),
                (4, "At 20:10 Sena folded the map and said the test came first.")
            ],
            [
                (6, "Nika was still moving jars at midnight. She said the table had to be right."),
                (2, "By midnight the tent smelled of a city chimney. The stove was choked down.")
            ],
            [
                (3, "At first watch Lira said she needed one more frame for the record."),
                (1, "The north wind was already rising. She walked alone, as if playing a part.")
            ],
            [
                (6, "Mara gave the order before dawn. No one argued. We only tried to follow it."),
                (2, "By before-dawn she had the compass and the map. The cold was already in the tent.")
            ],
            [
                (3, "Oren called the wind at midnight before the canvas split."),
                (4, "I cut the canvas at midnight; Oren had already warned us.")
            ]
        ]

        var out: [DyatlovCaseSpec] = []
        for i in 0..<caseCount {
            let sol = solutions[i]
            let clues = buildClues(caseID: i, solution: sol, evidence: evidence[i], testimony: testimony[i])
            out.append(DyatlovCaseSpec(
                id: i,
                chapter: i / casesPerChapter,
                label: String(format: "CASE %02d", i + 1),
                title: titles[i],
                location: locations[i],
                summary: summaries[i],
                solution: sol,
                clues: clues,
                epilogue: epilogues[i],
                synthesisRefs: i >= 10 ? Array(0..<10) : []
            ))
        }
        return out
    }()

    public static func caseSpec(_ id: Int) -> DyatlovCaseSpec? {
        guard id >= 0 && id < cases.count else { return nil }
        return cases[id]
    }

    /// Full data-level consistency report; empty means every case has one and
    /// only one valid solution under its clue set.
    public static func validationIssues() -> [String] {
        var issues: [String] = []
        if cases.count != caseCount { issues.append("expected 12 cases, found \(cases.count)") }
        if people.count != 9 { issues.append("expected 9 people, found \(people.count)") }
        if times.count != 4 { issues.append("expected 4 time slots, found \(times.count)") }
        if causes.count != 6 { issues.append("expected 6 causes, found \(causes.count)") }
        for chapter in 0..<chapterCount {
            let count = cases.filter { $0.chapter == chapter }.count
            if count != casesPerChapter { issues.append("chapter \(chapter) has \(count) cases") }
        }
        for item in cases {
            issues.append(contentsOf: item.validationIssues())
            if item.id < 10 && !item.synthesisRefs.isEmpty {
                issues.append("case \(item.id): unexpected synthesis refs")
            }
            if item.id >= 10 && item.synthesisRefs != Array(0..<10) {
                issues.append("case \(item.id): missing synthesis refs 0..<10")
            }
        }
        return issues
    }
}

// MARK: - Per-case progress

public struct CaseProgress: Codable, Equatable, Sendable {
    public let caseID: Int
    public var who: Int?
    public var timeSlot: Int?
    public var why: Int?
    public var ruledOutWho: [Int]
    public var ruledOutTime: [Int]
    public var ruledOutWhy: [Int]
    public var mistakes: Int
    public var hintsUsed: Int
    public var solved: Bool

    public init(caseID: Int, who: Int? = nil, timeSlot: Int? = nil, why: Int? = nil,
                ruledOutWho: [Int] = [], ruledOutTime: [Int] = [], ruledOutWhy: [Int] = [],
                mistakes: Int = 0, hintsUsed: Int = 0, solved: Bool = false) {
        self.caseID = caseID
        self.who = who
        self.timeSlot = timeSlot
        self.why = why
        self.ruledOutWho = ruledOutWho
        self.ruledOutTime = ruledOutTime
        self.ruledOutWhy = ruledOutWhy
        self.mistakes = mistakes
        self.hintsUsed = hintsUsed
        self.solved = solved
    }

    public func selection(for axis: DyatlovAxis) -> Int? {
        switch axis {
        case .who: return who
        case .time: return timeSlot
        case .why: return why
        }
    }

    public mutating func setSelection(_ value: Int?, for axis: DyatlovAxis) {
        switch axis {
        case .who: who = value
        case .time: timeSlot = value
        case .why: why = value
        }
    }

    public func ruledOut(for axis: DyatlovAxis) -> [Int] {
        switch axis {
        case .who: return ruledOutWho
        case .time: return ruledOutTime
        case .why: return ruledOutWhy
        }
    }

    public mutating func addRuledOut(_ value: Int, for axis: DyatlovAxis) {
        switch axis {
        case .who: if !ruledOutWho.contains(value) { ruledOutWho.append(value) }
        case .time: if !ruledOutTime.contains(value) { ruledOutTime.append(value) }
        case .why: if !ruledOutWhy.contains(value) { ruledOutWhy.append(value) }
        }
    }

    public var allFilled: Bool { who != nil && timeSlot != nil && why != nil }
    public var mistakeCount: Int { mistakes }
}

// MARK: - Hints & results

public struct DyatlovHint: Equatable, Sendable {
    public let caseID: Int
    public let axis: DyatlovAxis
    public let valueIndex: Int
    public let label: String
    public let text: String

    public init(caseID: Int, axis: DyatlovAxis, valueIndex: Int, label: String, text: String) {
        self.caseID = caseID
        self.axis = axis
        self.valueIndex = valueIndex
        self.label = label
        self.text = text
    }
}

public enum DyatlovSubmitResult: Equatable, Sendable {
    case locked(caseID: Int)
    case incomplete(caseID: Int)
    case mistake(caseID: Int, mistakes: Int)
    case solved(caseID: Int, nextCase: Int?)
}

/// Pure game state. Every submit is local to the selected case; mistakes are
/// recorded but never block or penalise progress.
public struct DyatlovState: Codable, Equatable, Sendable {
    public var progress: [CaseProgress]
    public var selectedCase: Int
    public var totalMistakes: Int
    public var solvedOrder: [Int]

    public init() {
        progress = (0..<DyatlovCatalog.caseCount).map { CaseProgress(caseID: $0) }
        selectedCase = 0
        totalMistakes = 0
        solvedOrder = []
    }

    public mutating func normalize() {
        var fixed: [CaseProgress] = []
        for i in 0..<DyatlovCatalog.caseCount {
            if let existing = progress.first(where: { $0.caseID == i }) {
                fixed.append(existing)
            } else {
                fixed.append(CaseProgress(caseID: i))
            }
        }
        progress = fixed
        selectedCase = min(max(selectedCase, 0), DyatlovCatalog.caseCount - 1)
        solvedOrder = Array(Set(solvedOrder)).sorted()
        totalMistakes = progress.reduce(0) { $0 + $1.mistakes }
    }

    public var solvedCount: Int { progress.filter { $0.solved }.count }

    public func isSolved(_ caseID: Int) -> Bool {
        guard caseID >= 0, caseID < progress.count else { return false }
        return progress[caseID].solved
    }

    /// Case 0 is always available. Cases 1–9 unlock sequentially. The two
    /// synthesis cases (10, 11) unlock once all ten field files are closed.
    public func isUnlocked(_ caseID: Int) -> Bool {
        guard caseID >= 0, caseID < DyatlovCatalog.caseCount else { return false }
        if caseID == 0 { return true }
        if caseID >= 10 {
            return (0..<10).allSatisfy { isSolved($0) }
        }
        return isSolved(caseID - 1)
    }

    public func progress(for caseID: Int) -> CaseProgress? {
        guard caseID >= 0, caseID < progress.count else { return nil }
        return progress[caseID]
    }

    public func nextUnlockedUnsolvedCase() -> Int? {
        (0..<DyatlovCatalog.caseCount).first { !isSolved($0) && isUnlocked($0) }
    }

    @discardableResult
    public mutating func selectCase(_ caseID: Int) -> Bool {
        guard isUnlocked(caseID) else { return false }
        selectedCase = caseID
        return true
    }

    @discardableResult
    public mutating func setSelection(_ value: Int?, axis: DyatlovAxis, caseID: Int? = nil) -> Bool {
        let c = caseID ?? selectedCase
        guard isUnlocked(c), !isSolved(c), c >= 0, c < progress.count else { return false }
        if let value {
            guard value >= 0, value < DyatlovCatalog.optionCount(for: axis) else { return false }
        }
        progress[c].setSelection(value, for: axis)
        return true
    }

    @discardableResult
    public mutating func submitSelectedCase(caseID: Int? = nil) -> DyatlovSubmitResult {
        let c = caseID ?? selectedCase
        guard c >= 0, c < DyatlovCatalog.caseCount, isUnlocked(c) else { return .locked(caseID: c) }
        if isSolved(c) { return .solved(caseID: c, nextCase: nextUnlockedUnsolvedCase()) }
        guard progress[c].allFilled, let spec = DyatlovCatalog.caseSpec(c) else {
            return .incomplete(caseID: c)
        }
        let p = progress[c]
        if p.who == spec.solution.who && p.timeSlot == spec.solution.whenSlot && p.why == spec.solution.why {
            progress[c].solved = true
            if !solvedOrder.contains(c) {
                solvedOrder.append(c)
                solvedOrder.sort()
            }
            let next = nextUnlockedUnsolvedCase()
            return .solved(caseID: c, nextCase: next)
        }
        progress[c].mistakes += 1
        totalMistakes += 1
        return .mistake(caseID: c, mistakes: progress[c].mistakes)
    }

    /// Reveals one guaranteed-wrong cell value (never the answer). Uses rotating
    /// axes so repeated hints spread across WHO / WHEN / WHY.
    public mutating func hintForSelectedCase(caseID: Int? = nil) -> DyatlovHint? {
        let c = caseID ?? selectedCase
        guard c >= 0, c < DyatlovCatalog.caseCount, isUnlocked(c), !isSolved(c),
              let spec = DyatlovCatalog.caseSpec(c) else { return nil }
        let rotation = progress[c].hintsUsed % 3
        let axes: [DyatlovAxis] = rotation == 0 ? [.who, .time, .why]
            : rotation == 1 ? [.time, .why, .who]
            : [.why, .who, .time]
        for axis in axes {
            let count = DyatlovCatalog.optionCount(for: axis)
            let solutionIndex = spec.solution.value(for: axis)
            let excluded = Set(progress[c].ruledOut(for: axis))
            if let wrong = (0..<count).first(where: { $0 != solutionIndex && !excluded.contains($0) }) {
                progress[c].addRuledOut(wrong, for: axis)
                progress[c].hintsUsed += 1
                let name = DyatlovCatalog.label(axis: axis, index: wrong)
                return DyatlovHint(
                    caseID: c,
                    axis: axis,
                    valueIndex: wrong,
                    label: name,
                    text: "CERTAINLY WRONG — \(axis.title): \(name)"
                )
            }
        }
        return nil
    }

    public func totalHintsUsed() -> Int {
        progress.reduce(0) { $0 + $1.hintsUsed }
    }
}