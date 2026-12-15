import Foundation

extension Pose {
    static let reactions: [(Pose, String)] = [
        (.determined, "咬牙赶工"), (.flustered, "抱头偷看"), (.dizzy, "转晕了"),
        (.coffee, "送杯咖啡"), (.sleepy, "抱枕犯困"), (.reunion, "飞扑欢迎"), (.shy, "害羞蹭蹭")
    ]
    var isReaction: Bool {
        switch self {
        case .determined, .flustered, .dizzy, .coffee, .sleepy, .reunion, .shy: return true
        default: return false
        }
    }
    var caption: String {
        switch self {
        case .determined: return "键盘要冒烟啦！我跟得上！"
        case .flustered: return "咦，又删掉了？我偷偷看一眼……"
        case .dizzy: return "等、等一下……地板在转！"
        case .coffee: return "咖啡给你。我们起来伸个懒腰吧？"
        case .sleepy: return "枕头分你一半。明天再继续吧……"
        case .reunion: return "你回来啦！我攒了好久的抱抱！"
        case .shy: return "嘿嘿……再摸一下，就一下。"
        default: return ""
        }
    }
}

// Only short-lived motion summaries are needed, never a pointer trail.
private struct Turns {
    var last = -1.0, start = 0.0, dx = 0.0, dy = 0.0
    var angle = 0.0, distance = 0.0, reverse = 0.0
    var sign = 1.0
    mutating func add(_ x: Double, _ y: Double, at now: Double) -> Bool {
        let length = hypot(x, y)
        guard length >= 1.5 else { return false }
        defer { dx = x; dy = y; last = now }
        if last < 0 || now - last > 0.16 || now - start > 1.8 || now < last {
            self = Turns(); start = now
            return false
        }
        let turn = atan2(dx*y - dy*x, dx*x + dy*y)
        // A sharp reversal is a shake, even if the distance is large.
        if abs(turn) > 1.85 {
            self = Turns(); start = now
            return false
        }
        if abs(angle) > 0.4 && turn * angle < 0 { reverse += abs(turn) }
        if reverse > 1.8 { self = Turns(); start = now; return false }
        angle += turn
        distance += length
        sign = angle < 0 ? -1 : 1
        return abs(angle) >= 3 * Double.pi && distance > 240
    }
}

struct Emotions {
    static let awayInterval = 6.0 * 3600
    private var turns = Turns()
    private var lastInput: Double?, workStart: Double?, nightStart: Double?
    private var heldSince: Double?, lastDelete: Double?
    private var deletes = 0
    private var pats: [Double] = []
    private var next: [Pose:Double] = [:]
    private(set) var spin = 1.0

    mutating func reset() {
        turns = Turns()
        lastInput = nil; workStart = nil; nightStart = nil
        clearDelete(); pats.removeAll()
    }
    mutating func clearDelete() {
        deletes = 0; heldSince = nil; lastDelete = nil
    }
    mutating func pat(at now: Double) -> Bool {
        pats.removeAll { now - $0 > 4 || now < $0 }
        pats.append(now)
        guard pats.count >= 3 else { return false }
        pats.removeAll()
        return allow(.shy, now, 7)
    }
    mutating func clearPats() { pats.removeAll() }
    private mutating func allow(_ action: Pose, _ now: Double, _ delay: Double) -> Bool {
        guard now >= (next[action] ?? -.infinity) else { return false }
        next[action] = now + delay
        return true
    }
    private mutating func erased(_ down: Bool, _ otherKey: Bool, _ now: Double) -> Bool {
        if down {
            if heldSince == nil {
                if let previous = lastDelete, now - previous > 0.65 { deletes = 0 }
                heldSince = now; lastDelete = now; deletes += 1
            }
            if deletes >= 4 || now - (heldSince ?? now) >= 0.85 {
                clearDelete()
                return allow(.flustered, now, 12)
            }
        } else {
            heldSince = nil
            if otherKey { clearDelete() }
        }
        return false
    }
    mutating func sense(at now: Double, keys: Int, deleting: Bool, dx: Double, dy: Double,
                        hour: Int, returning: Bool) -> Pose? {
        let moving = dx != 0 || dy != 0
        guard moving || keys > 0 || deleting else { heldSince = nil; return nil }
        if let last = lastInput, now < last || now - last >= 300 { reset() }
        lastInput = now
        if workStart == nil { workStart = now }
        let night = hour >= 23 || hour < 6
        if !night { nightStart = nil }
        else if nightStart == nil { nightStart = now }

        if returning && allow(.reunion, now, 3600) { return .reunion }
        if erased(deleting, keys > 0, now) { return .flustered }
        if keys > 0 || deleting { turns = Turns() }
        else if moving && turns.add(dx, dy, at:now) {
            spin = turns.sign; turns = Turns()
            if allow(.dizzy, now, 9) { return .dizzy }
        }
        if let began = nightStart, now - began >= 90 && allow(.sleepy, now, 3600) {
            workStart = now
            return .sleepy
        }
        if !night, let began = workStart, now - began >= 2700 {
            workStart = now
            return .coffee
        }
        return nil
    }
}
