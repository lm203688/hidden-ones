import Foundation

// MARK: - RNG

/// SplitMix64 kept local to the rules module. Order and narrative tables are
/// fixed; the RNG is here for deterministic board tests and future events.
public struct MemoryRNG: Sendable {
    private var state: UInt64

    public init(seed: UInt64) {
        state = seed &+ 0x9E37_79B9_7F4A_7C15
    }

    public mutating func next() -> UInt64 {
        state = state &+ 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    public mutating func int(_ n: Int) -> Int {
        guard n > 0 else { return 0 }
        return Int(next() % UInt64(n))
    }
}

// MARK: - Fragments

public struct MemoryFragmentSpec: Codable, Equatable, Hashable, Sendable {
    public let tier: Int
    public let code: String
    public let name: String
    public let note: String
    public let depth: Double

    public init(tier: Int, code: String, name: String, note: String, depth: Double) {
        self.tier = tier
        self.code = code
        self.name = name
        self.note = note
        self.depth = depth
    }
}

// MARK: - Chapters & narratives

public struct MemoryChapter: Codable, Equatable, Hashable, Sendable {
    public let id: Int
    public let numeral: String
    public let title: String
    public let subtitle: String
    public let prompt: String

    public init(id: Int, numeral: String, title: String, subtitle: String, prompt: String) {
        self.id = id
        self.numeral = numeral
        self.title = title
        self.subtitle = subtitle
        self.prompt = prompt
    }
}

public struct MemoryNarrative: Codable, Equatable, Hashable, Sendable {
    public let id: Int
    public let chapter: Int
    public let title: String
    public let body: String

    public init(id: Int, chapter: Int, title: String, body: String) {
        self.id = id
        self.chapter = chapter
        self.title = title
        self.body = body
    }
}

// MARK: - Orders

public struct MemoryRequirement: Codable, Equatable, Hashable, Sendable {
    public let tier: Int
    public let count: Int

    public init(tier: Int, count: Int) {
        self.tier = tier
        self.count = count
    }
}

public struct MemoryOrder: Codable, Equatable, Hashable, Sendable {
    public let id: Int
    public let chapter: Int
    public let position: Int
    public let client: String
    public let title: String
    public let requirements: [MemoryRequirement]
    public let reward: Int
    public let narrativeID: Int

    public init(id: Int, chapter: Int, position: Int, client: String, title: String,
                requirements: [MemoryRequirement], reward: Int, narrativeID: Int) {
        self.id = id
        self.chapter = chapter
        self.position = position
        self.client = client
        self.title = title
        self.requirements = requirements
        self.reward = reward
        self.narrativeID = narrativeID
    }
}

// MARK: - Catalog

public enum MemoryCatalog {
    public static let columns = 5
    public static let rows = 6
    public static let cellCount = columns * rows
    public static let fragmentCount = 60
    public static let chapterCount = 5
    public static let ordersPerChapter = 24
    public static let orderCount = 120
    public static let narrativeCount = 40

    public static let chapters: [MemoryChapter] = [
        MemoryChapter(id: 0, numeral: "I", title: "Shallow Water", subtitle: "The things that float back first.",
                      prompt: "Every fragment carries a date someone tried to wash out."),
        MemoryChapter(id: 1, numeral: "II", title: "The Reed Bed", subtitle: "Small revisions, hidden in plain sight.",
                      prompt: "The fine print changed between Tuesday and Wednesday."),
        MemoryChapter(id: 2, numeral: "III", title: "The Drowned Archive", subtitle: "A room that was never on the plan.",
                      prompt: "Shelves of a building no surveyor ever recorded."),
        MemoryChapter(id: 3, numeral: "IV", title: "The Reading Room", subtitle: "Someone kept notes on the edits.",
                      prompt: "Every memory has a hinge. Find who oiled it."),
        MemoryChapter(id: 4, numeral: "V", title: "The Tide Remembers", subtitle: "Put the order back in the water.",
                      prompt: "The sea keeps what the editors could not erase.")
    ]

    /// Sixty distinct fragment names, twelve families of five.
    public static let fragments: [MemoryFragmentSpec] = {
        let families = ["Silt", "Brine", "Tide", "Reed", "Shell", "Pearl",
                        "Coral", "Anchor", "Lumen", "Mist", "Echo", "Abyss"]
        let cuts = ["Trace", "Note", "Echo", "Memory", "Page"]
        let notes = [
            "the corner was burnt before the ink dried",
            "handwriting leans left, as if written on a train",
            "the date has been altered once",
            "this one smells of salt and pencil shavings",
            "the margin says: do not trust the second Tuesday",
            "a pressed reed is folded between the lines",
            "the paper is warmer than the room",
            "someone underlined the same word twice",
            "the watermark is not from any local mill",
            "the note was folded inward to hide a crease",
            "a tide line runs through the middle of the page",
            "this fragment hums when the room is quiet"
        ]
        var out: [MemoryFragmentSpec] = []
        out.reserveCapacity(fragmentCount)
        for tier in 0..<fragmentCount {
            let family = families[tier / 5]
            let cut = cuts[tier % 5]
            let code = "F-" + String(format: "%02d", tier)
            let note = notes[(tier / 5 + tier % 5) % notes.count]
            out.append(MemoryFragmentSpec(tier: tier, code: code, name: "\(family) \(cut)",
                                          note: note, depth: Double(tier) / Double(fragmentCount - 1)))
        }
        return out
    }()

    public static let narratives: [MemoryNarrative] = {
        let rows: [[(String, String)]] = [
            [
                ("The First Tuesday", "You remember rain on the window. The forecast says clear. Both can be true only if someone changed the sky, or the day."),
                ("A Receipt in the Coat", "The client has kept a receipt for a book they never bought. The signature is theirs. The date is three years before they were born."),
                ("The Color of the Door", "The door was green. Three people swear it was green. The fourth says green and means blue, and cannot explain why."),
                ("Small Correction", "The tide does not edit. It only reorders. The fragments you are handed are the pieces that refused to stay under."),
                ("The Neighbor's Cat", "A woman remembers feeding a cat that never existed. The bowl is still on her step, full of clean water."),
                ("One Minute Missing", "Between the kettle boiling and the clock striking nine, the whole street loses a minute. Only the children notice."),
                ("Handwriting Under Ink", "Hold the page to the lamp. Under the correction there is an older hand, and it is yours."),
                ("First Order", "The first client just wanted a memory back. They did not expect to learn it had been borrowed.")
            ],
            [
                ("Thin Paper", "The reed bed is where the archive dries its pages. Every sheet that was too waterlogged to burn was left here."),
                ("The Second Date", "It is always the second date that fails. The first is easy to paint over; the second has witnesses."),
                ("A Clerk with a Sponge", "No one remembers his face. Everyone remembers the small wet sound of the sponge on paper."),
                ("What Tuesday Means", "Tuesdays were collection days. The editors chose them because nothing important was supposed to happen then."),
                ("The Folded Corner", "A folded corner is a bookmark. Forty of them point to the same missing afternoon."),
                ("Salt on the Sill", "The window was opened from the inside during a storm. That means someone wanted the room to forget the rain."),
                ("The Order of Small Things", "Keys before coat. Coat before door. When the order changes, the person has been edited."),
                ("A Voice on the Line", "The caller says: you already solved this. You check your notes. You have not.")
            ],
            [
                ("The Drowned Archive", "Under the third chapter is a building that appears on no survey. Its shelves hold jars of weather."),
                ("Blue Index", "The blue index cards are revision notes. The black cards are the memories they replaced."),
                ("A Room with Nine Walls", "The room has nine walls. Nine people have stood inside it. None can agree on which wall was the door."),
                ("The Curator's Chair", "The curator did not sit in the chair. He stood behind it and moved the names like chess pieces."),
                ("Weather in a Jar", "Open a jar and it rains in the room for eleven seconds. The client remembers a picnic that never happened."),
                ("Ink That Refuses", "Some ink refuses to fade. Those are the fragments you can still carry out."),
                ("The Weight of a Page", "A corrected page weighs less. The archive has a scale that proves it."),
                ("What the Flood Kept", "The flood copied everything. That was the mistake. The sea does not understand erasure.")
            ],
            [
                ("The Reading Room", "One reader left notes in the margins of every edited memory. She signed herself only as M."),
                ("The Tin of Pencils", "M. used hard pencils. The editors used soft ones. On the page, the difference is a matter of pressure."),
                ("A Hinge", "Every changed memory needs something unchanged beside it: a hinge the eye slides past."),
                ("The Ledger of Small Repairs", "One thousand repairs. The ledger counts them in tides, not in hours."),
                ("Who Oil the Hinge", "Not the curator. Not the clerk. Someone who read every proof before it went to press."),
                ("The Second Reader", "You have seen this handwriting before, in the margins of your own case notes."),
                ("Margin Note 17", "Do not restore the order alone. Restore the person who first noticed the change."),
                ("A Lamp Left On", "The reading room has been empty for years. The lamp is still warm.")
            ],
            [
                ("The Tide Remembers", "Memory is not a warehouse. It is a current. You cannot empty it; you can only change its direction."),
                ("Forty Pages", "The forty narrative segments form a single case file. It was split so the editors could not find it all at once."),
                ("The Last Client", "The final client is the one who first reported the change. They have been waiting on the pier since the first order."),
                ("The Green Door Again", "The door was green. It is green now. The town has stopped arguing and started looking for the painter."),
                ("No More Edits", "You cannot seal the archive. You can leave its index open, where everyone can read it."),
                ("The Waterline", "When the tide goes out, the original order is written on the mud. It is the simplest order: remember."),
                ("A Boat Without an Editor", "The last delivery is not a fragment. It is the address of the reading room, sent back to its owner."),
                ("High Water", "The sea does not keep secrets. It only keeps them longer than anyone expected.")
            ]
        ]
        var out: [MemoryNarrative] = []
        out.reserveCapacity(narrativeCount)
        var id = 0
        for chapter in 0..<rows.count {
            for pair in rows[chapter] {
                out.append(MemoryNarrative(id: id, chapter: chapter, title: pair.0, body: pair.1))
                id += 1
            }
        }
        return out
    }()

    public static let clients: [String] = [
        "Mara Vell", "Oren Pike", "Sena Ru", "Toma Ives", "Lira Nook", "Dax Orr",
        "Nika Venn", "Pavel Sku", "Iris Lane", "Cato Mote", "Bryn Sol", "Ansel Wray"
    ]

    public static let orderTitles: [String] = [
        "The Second Tuesday", "A Green Door", "Missing Minute", "Cat That Wasn't",
        "Receipt in the Coat", "The Folded Corner", "Salt on the Sill", "Kettle at Nine",
        "Unsent Letter", "Wrong Playground", "The Blue Cup", "A Borrowed Birthday",
        "The Long Hallway", "Stair That Wasn't", "The Other Station", "A Quiet Neighbor",
        "Rain on the Roof", "The Third Ring", "Window Left Open", "The Yellow Coat",
        "A Missing Step", "The Last Ferry", "A Familiar Song", "One Clean Page"
    ]

    public static let orders: [MemoryOrder] = {
        var out: [MemoryOrder] = []
        out.reserveCapacity(orderCount)
        for chapter in 0..<chapterCount {
            for pos in 0..<ordersPerChapter {
                let id = chapter * ordersPerChapter + pos
                let base = chapter * 4
                let tierA = min(fragmentCount - 1, base + (pos % 4))
                let countA = (pos % 6 == 5) ? 2 : 1
                var reqs = [MemoryRequirement(tier: tierA, count: countA)]
                if pos % 7 == 3 {
                    let tierB = min(fragmentCount - 1, base + ((pos + 1) % 4))
                    if tierB != tierA {
                        reqs.append(MemoryRequirement(tier: tierB, count: 1))
                    }
                }
                out.append(MemoryOrder(
                    id: id,
                    chapter: chapter,
                    position: pos,
                    client: clients[(id * 5 + chapter) % clients.count],
                    title: orderTitles[pos % orderTitles.count],
                    requirements: reqs,
                    reward: 12 + chapter * 6 + (pos % 4),
                    narrativeID: id / 3
                ))
            }
        }
        return out
    }()

    /// Base fragment tier from the unlimited Tidal Draw action. Later chapters
    /// draw richer water so targets stay reachable without timers or energy.
    public static func spawnTier(forChapter chapter: Int) -> Int {
        let c = min(max(chapter, 0), chapterCount - 1)
        return min(fragmentCount - 1, c * 4)
    }

    public static func fragment(_ tier: Int) -> MemoryFragmentSpec {
        let t = min(max(tier, 0), fragmentCount - 1)
        return fragments[t]
    }

    public static func narrative(_ id: Int) -> MemoryNarrative? {
        guard id >= 0 && id < narratives.count else { return nil }
        return narratives[id]
    }

    public static func chapter(_ id: Int) -> MemoryChapter {
        let c = min(max(id, 0), chapterCount - 1)
        return chapters[c]
    }
}

// MARK: - Delivery result

public struct MemoryDelivery: Codable, Equatable, Sendable {
    public let orderID: Int
    public let narrativeID: Int?
    public let chapterCompleted: Bool
    public let reward: Int
    public let unlockedChapter: Int?

    public init(orderID: Int, narrativeID: Int?, chapterCompleted: Bool, reward: Int, unlockedChapter: Int?) {
        self.orderID = orderID
        self.narrativeID = narrativeID
        self.chapterCompleted = chapterCompleted
        self.reward = reward
        self.unlockedChapter = unlockedChapter
    }
}

// MARK: - Game state / rules

/// Pure value-type board state. The board is a flat array of 30 optional tiers
/// (row-major). No timers, energy or consumable currency exist by design.
public struct MemorySeaState: Codable, Equatable, Sendable {
    public var cells: [Int?]
    public var completedOrders: [Int]
    public var unlockedNarratives: [Int]
    public var totalMerges: Int
    public var totalDraws: Int
    public var totalDelivered: Int

    public init(cells: [Int?]? = nil,
                completedOrders: [Int] = [],
                unlockedNarratives: [Int] = [],
                totalMerges: Int = 0,
                totalDraws: Int = 0,
                totalDelivered: Int = 0) {
        if let cells {
            var padded = Array(cells.prefix(MemoryCatalog.cellCount))
            while padded.count < MemoryCatalog.cellCount { padded.append(nil) }
            self.cells = padded
        } else {
            self.cells = [Int?](repeating: nil, count: MemoryCatalog.cellCount)
        }
        self.completedOrders = completedOrders
        self.unlockedNarratives = unlockedNarratives
        self.totalMerges = totalMerges
        self.totalDraws = totalDraws
        self.totalDelivered = totalDelivered
    }

    /// Fresh board: ten shallow fragments and plenty of open water.
    public static func fresh() -> MemorySeaState {
        var cells = [Int?](repeating: nil, count: MemoryCatalog.cellCount)
        let seed: [Int?] = [0, 0, 1, 0, 1, 2, 0, 1, 2, 3]
        for (i, v) in seed.enumerated() { cells[i] = v }
        return MemorySeaState(cells: cells)
    }

    public mutating func normalize() {
        if cells.count != MemoryCatalog.cellCount {
            var padded = Array(cells.prefix(MemoryCatalog.cellCount))
            while padded.count < MemoryCatalog.cellCount { padded.append(nil) }
            cells = padded
        }
        cells = cells.map { value in
            guard let value else { return nil }
            return min(max(value, 0), MemoryCatalog.fragmentCount - 1)
        }
        completedOrders = Array(Set(completedOrders)).sorted()
        unlockedNarratives = Array(Set(unlockedNarratives)).sorted()
    }

    // MARK: Progress

    public var completedCount: Int { completedOrders.count }

    /// The next uncompleted order in the fixed 120-order sequence.
    public var currentOrderIndex: Int? {
        var idx = 0
        while completedOrders.contains(idx) {
            idx += 1
            if idx >= MemoryCatalog.orderCount { return nil }
        }
        return idx
    }

    public var currentOrder: MemoryOrder? {
        guard let index = currentOrderIndex else { return nil }
        return MemoryCatalog.orders[index]
    }

    public var currentChapter: Int {
        currentOrder?.chapter ?? (MemoryCatalog.chapterCount - 1)
    }

    public var unlockedChapterCount: Int {
        guard completedCount < MemoryCatalog.orderCount else { return MemoryCatalog.chapterCount }
        return min(MemoryCatalog.chapterCount, completedCount / MemoryCatalog.ordersPerChapter + 1)
    }

    public var unlockedNarrativeCount: Int { unlockedNarratives.count }

    public var chapterCompletedOrders: Int {
        let c = currentChapter
        return min(MemoryCatalog.ordersPerChapter, max(0, completedCount - c * MemoryCatalog.ordersPerChapter))
    }

    public func completedOrders(inChapter chapter: Int) -> Int {
        let lower = chapter * MemoryCatalog.ordersPerChapter
        let upper = lower + MemoryCatalog.ordersPerChapter
        return completedOrders.filter { $0 >= lower && $0 < upper }.count
    }

    // MARK: Board queries

    public func haveCount(tier: Int) -> Int {
        cells.reduce(0) { partial, value in partial + (value == tier ? 1 : 0) }
    }

    public var emptyCellCount: Int { cells.reduce(0) { $0 + ($1 == nil ? 1 : 0) } }

    public var firstEmptyIndex: Int? { cells.firstIndex(where: { $0 == nil }) }

    public var fragmentTiersOnBoard: [Int] {
        cells.compactMap { $0 }
    }

    public var highestTier: Int { fragmentTiersOnBoard.max() ?? -1 }

    public func canMerge(_ a: Int, _ b: Int) -> Bool {
        guard a >= 0, a < cells.count, b >= 0, b < cells.count, a != b else { return false }
        guard let ta = cells[a], let tb = cells[b], ta == tb else { return false }
        return ta < MemoryCatalog.fragmentCount - 1
    }

    public var hasAnyMerge: Bool {
        var seen = Set<Int>()
        for value in cells {
            guard let value, value < MemoryCatalog.fragmentCount - 1 else { continue }
            if seen.contains(value) { return true }
            seen.insert(value)
        }
        return false
    }

    /// A full board with no legal merge and no deliverable order. The player can
    /// always Release one fragment to reopen space, so this is never a hard lock.
    public var isStuck: Bool {
        guard emptyCellCount == 0, !hasAnyMerge else { return false }
        guard let order = currentOrder else { return true }
        return !canDeliver(order)
    }

    // MARK: Board actions

    /// Unlimited draw: fills the first empty cell with this chapter's base tier.
    /// Returns the filled cell index, or nil when the board is full.
    @discardableResult
    public mutating func tideDraw() -> Int? {
        guard let index = firstEmptyIndex else { return nil }
        cells[index] = MemoryCatalog.spawnTier(forChapter: currentChapter)
        totalDraws += 1
        return index
    }

    /// Removes a fragment. Always available on a non-empty cell, which guarantees
    /// the board can never be permanently locked.
    @discardableResult
    public mutating func release(at index: Int) -> Bool {
        guard index >= 0, index < cells.count, cells[index] != nil else { return false }
        cells[index] = nil
        return true
    }

    /// Merges matching tiers. `b` receives the merged tier+1 and `a` becomes empty.
    @discardableResult
    public mutating func merge(_ a: Int, _ b: Int) -> Int? {
        guard canMerge(a, b), let tier = cells[a] else { return nil }
        cells[a] = nil
        cells[b] = tier + 1
        totalMerges += 1
        return tier + 1
    }

    // MARK: Orders

    public func canDeliver(_ order: MemoryOrder) -> Bool {
        for req in order.requirements where haveCount(tier: req.tier) < req.count {
            return false
        }
        return true
    }

    /// Delivers the current order, consuming its fragments. Narrative unlock is
    /// driven only by the completed-order counter, never by board geometry.
    @discardableResult
    public mutating func deliver(_ order: MemoryOrder) -> MemoryDelivery? {
        guard order.id == currentOrderIndex, canDeliver(order) else { return nil }
        for req in order.requirements {
            var remaining = req.count
            for i in stride(from: cells.count - 1, through: 0, by: -1) {
                if remaining == 0 { break }
                if cells[i] == req.tier {
                    cells[i] = nil
                    remaining -= 1
                }
            }
        }
        completedOrders.append(order.id)
        completedOrders.sort()
        totalDelivered += 1

        var narrativeID: Int?
        if completedOrders.count % 3 == 0 {
            let nid = completedOrders.count / 3 - 1
            if nid >= 0 && nid < MemoryCatalog.narrativeCount && !unlockedNarratives.contains(nid) {
                unlockedNarratives.append(nid)
                unlockedNarratives.sort()
                narrativeID = nid
            }
        }
        let chapterCompleted = completedOrders.count % MemoryCatalog.ordersPerChapter == 0
        var unlockedChapter: Int?
        if chapterCompleted && completedOrders.count < MemoryCatalog.orderCount {
            unlockedChapter = completedOrders.count / MemoryCatalog.ordersPerChapter
        }
        return MemoryDelivery(orderID: order.id,
                              narrativeID: narrativeID,
                              chapterCompleted: chapterCompleted,
                              reward: order.reward,
                              unlockedChapter: unlockedChapter)
    }

    /// Test/helper: deliver the current order after forcing its requirements
    /// onto a fresh board. Never used by the UI.
    @discardableResult
    public mutating func grantAndDeliverCurrent() -> MemoryDelivery? {
        guard let order = currentOrder else { return nil }
        for req in order.requirements {
            var need = req.count - haveCount(tier: req.tier)
            while need > 0 {
                if let i = firstEmptyIndex {
                    cells[i] = req.tier
                } else {
                    // Replace the lowest-tier non-required fragment to keep room.
                    if let victim = cells.enumerated()
                        .filter({ entry in !order.requirements.contains(where: { $0.tier == entry.element }) })
                        .min(by: { ($0.element ?? 999) < ($1.element ?? 999) })?.offset {
                        cells[victim] = req.tier
                    } else { return nil }
                }
                need -= 1
            }
        }
        return deliver(order)
    }
}