import Foundation

enum Pose: String, CaseIterable {
    case idle, mouse, left, right, peek, dizzy, happy, flip, carry, land, snack, dance
    case bubble, pop, cheer, sneeze, sleep, wake, lean, throwHand, plane, spinner, ocean, swim, stars, rocket, bouquet
    case determined, flustered, coffee, sleepy, reunion, shy
    var duration: Double {
        switch self {
        case .idle: return 0
        case .mouse: return 0.36
        case .left, .right: return 0.54
        case .carry, .sleep: return .infinity
        case .peek: return 1.75
        case .dizzy: return 2.85
        case .determined: return 2.3
        case .flustered: return 2.6
        case .coffee: return 5.4
        case .sleepy: return 5.6
        case .reunion: return 3.1
        case .shy: return 3.0
        case .happy: return 1.2
        case .flip: return 0.94
        case .land: return 0.62
        case .snack: return 2.35
        case .dance: return 4.8
        case .bubble: return 4.2
        case .pop: return 0.48
        case .cheer: return 2.8
        case .sneeze: return 1.25
        case .wake: return 1.05
        case .lean: return 2.2
        case .throwHand: return 1.6
        case .plane, .rocket: return 3.2
        default: return 3.6
        }
    }
}
struct Profile: Codable {
    var affection = 0, wins = 0, losses = 0, draws = 0, best = 0, focusCount = 0, finds = 0
    var destination = -1, returnTime = 0.0
    var desk = true, linked = true, pinned = true, active = true, muted = true
    var scale = 0.83
    var x: Double?, y: Double?
    // Optional additions keep 1.0 profiles decodable.
    var emotions: Bool?, reactToDelete: Bool?, lastSeen: Double?

    static func load(_ url: URL) -> Profile {
        guard let raw = try? Data(contentsOf: url), var p = try? JSONDecoder().decode(Profile.self, from: raw) else { return Profile() }
        p.scale = min(1.63, max(0.55, p.scale))
        if !(-1...2).contains(p.destination) || p.returnTime <= 0 { p.destination = -1 }
        return p
    }
    func save(_ url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(self).write(to: url, options: .atomic)
    }
}
final class Pet {
    static let places = ["天台", "海边", "月球"]
    static let items = ["纸飞机", "小风车", "回声贝壳", "游泳圈", "流星瓶", "迷你火箭", "一束小花"]
    static let tricks: [Pose] = [.plane, .spinner, .ocean, .swim, .stars, .rocket, .bouquet]
    static let hands = ["石头", "剪刀", "布"]
    var p: Profile { didSet { dirty = true } }
    var dirty = false, now: Double, since: Double, lastActivity: Double
    var pose: Pose = .idle
    var age: Double { max(0, now - since) }
    var line = "", choices: [(String, () -> Void)] = []
    var lineUntil = 0.0
    var taps = [Double](), nextPaw = 0, lastTap = -100.0, pawTime = [-100.0, -100.0]
    var pinnedSleep = false, peekDue = false
    var nextTrick = 0.0, lastMove = -100.0
    var feelings = Emotions()
    var enabled: Bool { p.emotions != false && p.active && focusEnd == nil && !away && !playing && revealAt == nil && !pinnedSleep }
    var rushing: Bool { pose == .determined || (enabled && p.linked && tempo >= 3) }
    private var inConversation = false
    var lastReward = -100.0
    var focusEnd: Double?, resting = false, gameEnd: Double?, score = 0
    var ball = CGPoint.zero, ballStart = 0.0
    var revealAt: Double?, userHand = 0, hand = 0
    var gazeX: CGFloat = 0, gazeY: CGFloat = 0
    var chime: ((String) -> Void)?
    var away: Bool { p.destination >= 0 }
    var ready: Bool { away && now >= p.returnTime }
    var playing: Bool { gameEnd != nil }
    var focusing: Bool { focusEnd != nil && !resting }
    var tempo: Int {
        guard now - lastTap < 0.55 && (pose == .left || pose == .right) else { return 0 }
        switch taps.count { case 0...3: return 1; case 4...8: return 2; case 9...14: return 3; default: return 4 }
    }
    init(_ profile: Profile, now: Double) {
        p = profile; self.now = now; since = now; lastActivity = now; nextTrick = now + 24
        if enabled, let seen = p.lastSeen, now - seen >= Emotions.awayInterval {
            react(.reunion)
        } else if !away { home(p.affection > 0 ? "又见面啦，要一起玩吗？" : "摸摸我，双击看我翻跟头！") }
    }
    func sound(_ name: String) { if !p.muted && !focusing { chime?(name) } }
    func say(_ text: String, _ seconds: Double = 6, _ buttons: [(String, () -> Void)] = []) {
        line = text; choices = buttons; lineUntil = now + seconds; inConversation = !buttons.isEmpty
    }
    func home(_ text: String) {
        say(text, 12, [("聊天", { [weak self] in self?.chat() }), ("猜拳", { [weak self] in self?.rps() }), ("探险", { [weak self] in self?.map() })])
        inConversation = false
    }
    func show(_ action: Pose) {
        pose = action; since = now; pinnedSleep = false
    }
    func act(_ action: Pose) {
        guard !away && !playing && revealAt == nil else { return }
        lastActivity = now; nextTrick = now + 22; peekDue = false
        say(""); show(action); pinnedSleep = action == .sleep
        if action == .snack { p.affection += 2; say("最后一口留给你……咦？没了。", 3); sound("Pop") }
        if action == .happy && now - lastReward >= 2 {
            p.affection += 1; lastReward = now; sound("Purr")
            home(p.affection == 15 ? "送你一束花，去收藏柜看看！" : "今天的好运分你一半！")
        }
    }
    func react(_ action: Pose) {
        guard enabled && action.isReaction else { return }
        resetKeys(keepingSession:true)
        act(action)
        say(action.caption, action.duration)
    }
    func stopReactions() {
        feelings.reset()
        if pose.isReaction { show(.idle); say("") }
    }
    func tap(_ double: Bool, onHead: Bool = true) {
        if double || !onHead { feelings.clearPats() }
        if away { if ready { unwrap() } else { recallOptions() }; return }
        if pose == .sleep { act(.wake) }
        else if pose == .bubble { act(.pop); sound("Pop") }
        else if !double && onHead && enabled && feelings.pat(at:now) { react(.shy) }
        else { act(double ? .flip : .happy) }
    }
    func resetKeys(keepingSession: Bool = false) {
        if !keepingSession { stopReactions() } else { feelings.clearDelete() }
        taps.removeAll(); lastTap = -100; nextPaw = 0; pawTime = [-100, -100]
        peekDue = false
        if pose == .left || pose == .right || pose == .mouse { show(.idle) }
    }
    func update(_ clock: Double, count: Int = 0, dx: CGFloat = 0, dy: CGFloat = 0,
                deleting: Bool = false, hour: Int = 12) {
        now = clock
        if now >= lineUntil && !line.isEmpty { say("") }
        if let end = focusEnd, now >= end {
            if resting {
                resting = false; focusEnd = nil
                if !away && !playing { home("休息结束，继续加油！") }
            } else {
                resting = true; focusEnd = now + 300; p.focusCount += 1; p.affection += 3
                if !away && !playing { say("辛苦啦！站起来伸个懒腰吧。", 12) }
            }
            sound("Glass")
        }
        if away {
            if ready && line.isEmpty { say("回来啦！看看带了什么？", .infinity, [("拆开礼物", { [weak self] in self?.unwrap() })]) }
            return
        }
        if let end = gameEnd {
            lastActivity = now
            if now >= end {
                gameEnd = nil; p.best = max(p.best, score); p.affection += 2; show(.cheer)
                say("接住了 \(score) 个，最高 \(p.best) 个！", 8, [("再来", { [weak self] in self?.game() })]); sound("Glass")
            } else if now - ballStart > 1.8 { spawn() }
            return
        }
        if let due = revealAt { if now >= due { reveal() }; return }
        taps.removeAll { now - $0 >= 2 || $0 > now }
        let erase = p.linked && p.reactToDelete == true && deleting
        let key = p.linked && count > 0, moving = p.linked && (dx != 0 || dy != 0)
        let returning = now - lastActivity >= Emotions.awayInterval
        if key || moving || erase { lastActivity = now }
        if pose == .sleep {
            guard !pinnedSleep && (key || moving || erase) else { return }
            show(.wake)
        }
        let responsive = [Pose.idle,.mouse,.left,.right,.peek,.wake].contains(pose)
        if !responsive && age < pose.duration { return }
        if enabled && p.linked && !inConversation,
           let mood = feelings.sense(at:now, keys:count, deleting:erase, dx:dx, dy:dy, hour:hour, returning:returning) {
            react(mood)
            return
        }
        if key {
            if now - lastTap > 0.8 { nextPaw = 0 }
            taps.append(contentsOf: repeatElement(now, count: min(count, 32)))
            lastTap = now; pawTime[nextPaw] = now
            if count > 1 { pawTime[1-nextPaw] = now }
            show(nextPaw == 0 ? .left : .right); nextPaw = 1-nextPaw; peekDue = tempo >= 3
            return
        }
        if moving && now - lastTap > 0.18 {
            lastMove = now; peekDue = false
            if pose != .mouse { show(.mouse) }
            return
        }
        if pose == .mouse && now - lastMove < 0.36 { return }
        if age >= pose.duration && pose != .idle {
            if peekDue { show(.peek); peekDue = false } else { show(.idle) }
        }
        if pose == .idle && now - lastActivity > 65 { show(.sleep) }
        if p.active && !focusing && pose == .idle && now - lastActivity > 8 && now >= nextTrick {
            show([Pose.bubble,.sneeze,.peek,.dance].randomElement() ?? .peek); nextTrick = now + 27
        }
    }

    func chat() {
        act(.idle)
        say("今天过得怎么样？", 22, [
            ("想摸鱼", { [weak self] in self?.act(.peek); self?.say("我望风！来戳几个泡泡吧。", 12, [("开始", { [weak self] in self?.game() })]) }),
            ("有点累", { [weak self] in self?.act(.lean); self?.say("靠一会儿吧，今天不用一直厉害。") }),
            ("超开心", { [weak self] in self?.act(.dance); self?.say("好消息得配一段庆祝舞！") })])
    }
    func rps(_ text: String = "一局定胜负，输家负责卖萌！") {
        guard !away, !playing, revealAt == nil else { return }
        say(text, 22, Self.hands.enumerated().map { i, title in
            (title, { [weak self] in self?.choose(i, Int.random(in: 0..<3)) })
        })
    }
    func choose(_ player: Int, _ cpu: Int) {
        guard revealAt == nil else { return }
        act(.throwHand); userHand = player; hand = cpu; revealAt = now + 0.82
        say("石头……剪刀……", 1)
    }
    func reveal() {
        revealAt = nil; p.affection += 1
        let result: String
        if userHand == hand { p.draws += 1; result = "平手！再来？" }
        else if (userHand + 1) % 3 == hand { p.wins += 1; result = "你赢了！" }
        else { p.losses += 1; result = "我赢啦！" }
        rps("我出" + Self.hands[hand] + "，" + result)
    }
    func map() {
        guard !away, !playing, revealAt == nil else { return }
        say("去哪里找宝贝？", 25, ["天台 20 秒", "海边 1 分", "月球 3 分"].enumerated().map { i, title in
            (title, { [weak self] in self?.leave(i) })
        })
    }
    func leave(_ i: Int) {
        guard !away, (0...2).contains(i) else { return }
        act(.idle); p.destination = i; p.returnTime = now + [20.0,60,180][i]
    }
    func recallOptions() {
        say("我还在找，叫我回来吗？", 7, [("再找找", { [weak self] in self?.say("") }), ("回来吧", { [weak self] in self?.recall() })])
    }
    func recall() { p.destination = -1; act(.land); say("听见你叫我，马上回来！") }
    func has(_ i: Int) -> Bool { i == 6 ? p.affection >= 15 : (p.finds & (1 << i)) != 0 }
    func unwrap() {
        guard ready else { return }
        let i = p.destination * 2
        let prize = has(i) && (!has(i+1) || Bool.random()) ? i+1 : i
        p.finds |= 1 << prize; p.destination = -1; p.affection += 3
        act(Self.tricks[prize]); say("找到" + Self.items[prize] + "啦！"); sound("Glass")
    }
    func clock() {
        stopReactions()
        if focusEnd == nil { focusEnd = now + 1500; resting = false; say("我陪你专注 25 分钟。") }
        else { focusEnd = nil; resting = false; say("计时已结束。") }
    }
    func spawn() {
        ballStart = now
        ball = CGPoint(x: CGFloat.random(in: 42...318), y: CGFloat.random(in: 212...322))
    }
    var bubblePoint: CGPoint { CGPoint(x: ball.x, y: ball.y - CGFloat(max(0, now - ballStart)) * 38) }
    func game() {
        guard !away, !playing, revealAt == nil else { return }
        act(.idle); score = 0; gameEnd = now + 15; spawn()
    }
    func pop(_ pt: CGPoint) {
        let b = bubblePoint
        if playing && hypot(pt.x - b.x, pt.y - b.y) <= 33 { score += 1; sound("Pop"); spawn() }
    }
}
