import AppKit
import ImageIO

private let ink = NSColor(srgbRed: 0.25, green: 0.15, blue: 0.21, alpha: 1)
private let navy = NSColor(srgbRed: 0.09, green: 0.17, blue: 0.28, alpha: 1)
private let cream = NSColor(srgbRed: 1, green: 0.97, blue: 0.88, alpha: 1)
private let mint = NSColor(srgbRed: 0.39, green: 0.87, blue: 0.80, alpha: 1)
private let gold = NSColor(srgbRed: 1, green: 0.82, blue: 0.32, alpha: 1)
private let rose = NSColor(srgbRed: 1, green: 0.52, blue: 0.59, alpha: 1)

func clamped(_ v: CGFloat) -> CGFloat { min(1, max(0, v)) }
private func arc(_ v: CGFloat) -> CGFloat { sin(CGFloat.pi * clamped(v)) }
private func smooth(_ v: CGFloat) -> CGFloat {
    let x = clamped(v)
    return x*x*(3-2*x)
}
private func envelope(_ t: CGFloat, _ length: CGFloat, _ edge: CGFloat = 0.38) -> CGFloat {
    smooth(t/edge) * smooth((length-t)/edge)
}
private func radians(_ degrees: CGFloat) -> CGFloat { degrees * .pi / 180 }
private func around(_ x: CGFloat, _ y: CGFloat, _ a: CGFloat, _ sx: CGFloat = 1, _ sy: CGFloat = 1) -> CGAffineTransform {
    CGAffineTransform(translationX: x, y: y).rotated(by: radians(a)).scaledBy(x: sx, y: sy).translatedBy(x: -x, y: -y)
}
private func layer(_ t: CGAffineTransform, _ draw: () -> Void) {
    guard let c = NSGraphicsContext.current?.cgContext else { return }
    c.saveGState()
    c.concatenate(t)
    draw()
    c.restoreGState()
}
private func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
private func stroke(_ a: CGPoint, _ b: CGPoint, _ width: CGFloat = 2, _ color: NSColor = ink) {
    let path = NSBezierPath()
    path.move(to: a); path.line(to: b); path.lineWidth = width; path.lineCapStyle = .round
    color.setStroke(); path.stroke()
}
private func pill(_ rect: CGRect, _ fill: NSColor, _ radius: CGFloat = 12) {
    let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
    fill.setFill(); path.fill(); ink.setStroke(); path.lineWidth = 2.4; path.stroke()
}
private func text(_ word: String, _ x: CGFloat, _ y: CGFloat, size: CGFloat = 15, maxWidth: CGFloat = 294) {
    var attrs: [NSAttributedString.Key:Any] = [.font:NSFont.systemFont(ofSize:size, weight:.semibold), .foregroundColor:ink]
    let str = word as NSString
    let w = str.size(withAttributes:attrs).width
    if w > maxWidth { attrs[.font] = NSFont.systemFont(ofSize:size * maxWidth / w, weight:.semibold) }
    let s = str.size(withAttributes:attrs)
    str.draw(at: point(x - s.width/2, y - s.height/2), withAttributes:attrs)
}
struct Atlas {
    struct Part { let image: NSImage; let frame: CGRect }
    let parts: [String:Part]
    init(_ dir: URL) throws {
        let data = try Data(contentsOf: dir.appendingPathComponent("parts.json"))
        let map = try JSONDecoder().decode([String:[Int]].self,from:data)
        guard let src = CGImageSourceCreateWithURL(dir.appendingPathComponent("atlas.png") as CFURL,nil),
              let image = CGImageSourceCreateImageAtIndex(src,0,nil) else { throw CocoaError(.fileReadCorruptFile) }
        let names = "earL earR head eyeL eyeR mouth smile wink lick teeth yawn curious closed nap torso legs sitting arm pawL pawR desk box plane bubble heart spark spinner berry ring flower".split(separator:" ").map(String.init)
        var all = [String:Part]()
        for name in names {
            guard let r = map[name], r.count == 8, r[0] >= 0, r[1] >= 0, r[2] > 0, r[3] > 0,
                  r[0] + r[2] <= image.width, r[1] + r[3] <= image.height,
                  let clip = image.cropping(to:CGRect(x:r[0],y:r[1],width:r[2],height:r[3])) else { throw CocoaError(.fileReadCorruptFile) }
            let frame = CGRect(x:r[4],y:r[5],width:r[6],height:r[7])
            all[name] = Part(image:NSImage(cgImage:clip,size:frame.size),frame:frame)
        }
        parts = all
    }
    func draw(_ name: String, opacity: CGFloat = 1, rect: CGRect? = nil) {
        guard let part = parts[name], opacity > 0 else { return }
        part.image.draw(in:rect ?? part.frame, from:.zero, operation:.sourceOver, fraction:clamped(opacity), respectFlipped:true, hints:nil)
    }
    func put(_ name: String, _ x: CGFloat, _ y: CGFloat, _ scale: CGFloat = 1, _ angle: CGFloat = 0) {
        guard scale > 0.001 else { return }
        layer(CGAffineTransform(translationX:x,y:y).rotated(by:radians(angle)).scaledBy(x:scale,y:scale)) { draw(name) }
    }
}

private func earPose(_ i: Int, _ pose: Pose, _ t: CGFloat, _ clock: CGFloat, _ rate: Int, _ feet: CGFloat) -> CGAffineTransform {
    let x: CGFloat = i == 0 ? 284 : 668, y: CGFloat = i == 0 ? 437 : 400
    let k: CGFloat = i == 0 ? 1 : -1
    var lift: CGFloat = pose == .sleep ? -8 : pose == .dance ? 9 : CGFloat(rate)*1.2
    if pose.isReaction {
        let droop: CGFloat = pose == .reunion ? 5 : pose == .determined ? 1 : -7
        lift += (droop + 2.4*sin(t*6+k)) * envelope(t,CGFloat(pose.duration))
    }
    let fold = (pose == .flip || pose == .rocket) ? feet : 0
    let squish: CGFloat = pose == .sleep ? 0.79 : 1-0.17*fold
    return around(x,y,k*(lift+1.7*sin(2.25*clock+k)),1-0.16*fold,squish)
}

// Conservative outer contour of earL, measured in the atlas's logical coordinates.
private let leftEarEdge = [point(105,60),point(76,86),point(50,126),point(34,172),
                           point(29,267),point(29,291),point(40,343),point(72,408),
                           point(132,471),point(211,507),point(286,514)]

struct Rig {
    let world: CGAffineTransform, head: CGAffineTransform, root: CGAffineTransform
    let feet: CGFloat, sitting: Bool
    let t: CGFloat, time: CGFloat, rate: Int
    init(_ pet: Pet) {
        let desk = pet.p.desk, pose = pet.pose, age = CGFloat(pet.age), clock = CGFloat(pet.now)
        let rate = pose == .determined ? 4 : pet.tempo, beat = sin(age * .pi / 0.3), press = arc(age / 0.24)
        self.t = age; self.time = clock; self.rate = rate
        let unit: CGFloat = desk ? 0.304 : 0.29
        let ox: CGFloat = desk ? 12 : 29, oy: CGFloat = desk ? -12 : 5
        let base = CGAffineTransform(translationX:ox,y:oy).scaledBy(x:unit,y:unit)
        root = base
        var angle: CGFloat = 0, dx: CGFloat = 0, dy: CGFloat = 1.8 * sin(clock * 2.25), scale: CGFloat = 1, squeeze: CGFloat = 0
        let f: CGFloat = pose == .flip ? arc(age / 0.94) : (pose == .rocket ? arc(age / 3.2) : 0)
        feet = desk ? min(1, f * 3.2) : 1
        sitting = !desk && [Pose.idle,.sleep,.stars,.sneeze,.land,.bubble,.plane,.mouse,.pop].contains(pose)
        let amount = pose.isReaction ? envelope(age, CGFloat(pose.duration)) : 0
        var headRoll: CGFloat = 0, chin: CGFloat = 0
        switch pose {
        case .determined:
            dy += 2.7*sin(age*29)
            angle = 3.7*sin(age*15)
        case .flustered:
            let panic = amount * (1 - smooth((age-1.05)/0.5))
            dx = 4*sin(age*26)*panic
            chin = 30*panic
            headRoll = -8*amount + 15*panic
        case .coffee:
            let offer = arc((age-0.35)/2.1)
            scale += 0.035*offer
            headRoll = -6*amount + 3*offer
            dy -= 5*offer
        case .sleepy:
            chin = (24 - 9*cos(age*2.6))*amount
            headRoll = (9 + 2*sin(age*2.6))*amount
        case .reunion:
            let jump = arc((age-0.19)/0.76)
            let cuddle = envelope(age-0.76, 2.34)
            scale += 0.11*jump + 0.059*cuddle
            // The forward scale already lifts the tips of the ears by about 24 pt.
            dy += 6*arc(age/0.22) - 10*jump - 6*cuddle
            squeeze = 0.09*(arc(age/0.22) + arc((age-0.91)/0.26))
            headRoll = 6*sin(age*6)*amount
        case .shy:
            let rub = sin(age*5.6)*amount
            headRoll = 8*rub
            dx = 5*rub
            chin = (17 + 8*cos(age*11.2))*amount
        case .left, .right:
            dy += press * 5 + (rate == 1 ? 4 : 0) - (rate >= 3 ? 4 : 0)
            angle = (pose == .left ? -1 : 1) * press * (rate == 1 ? 7 : 3)
        case .mouse: dx = desk ? 26 : 6; angle = 5 + pet.gazeX * 2
        case .peek: dx = 15 * arc(age/1.75); dy += 14 * arc(age/1.75); angle = -7 * arc(age/1.75)
        case .sleep: dy = 8 + 2 * sin(clock * 1.7); angle = 4
        case .dizzy:
            let slump = envelope(age-1.04,1.81,0.47)
            let spin = CGFloat(pet.feelings.spin)
            angle = spin*(9*sin(age*10)*(amount-slump) + 5*slump)
            dy += 9*slump
            scale -= 0.05*amount
            chin = 75*slump
            headRoll = spin*13*slump
        case .happy: dy -= 16 * abs(sin(.pi * age / 0.6)); angle = -7 * sin(age * 5.24)
        case .lean: scale += 0.035 * arc(age / 2.2); angle = 8 * sin(age * 6) * arc(age / 2.2)
        case .dance: dx = 14 * beat; angle = 14 * beat; dy -= 18 * beat * beat; scale -= 0.09 * abs(beat)
        case .flip:
            let u = clamped((age - 0.08) / 0.7)
            angle = 360 * u * u * (3 - 2 * u)
            dy -= 44 * arc(u) + 18 * f; scale -= 0.23 * f
            squeeze = 0.18 * (arc(age / 0.1) + arc((age - 0.78) / 0.16))
        case .carry: angle = 9 * sin(age * 7.8); dy -= 13
        case .land: squeeze = 0.2 * sin(age * 17) * exp(-4 * age)
        case .sneeze: angle = -9 * arc(age / 0.55) + 14 * arc((age - 0.55)/0.36)
        case .snack: dy += age < 0.75 ? -6 * arc(age / 0.75) : 4 * sin(17 * age)
        case .cheer, .wake: dy -= 20 * arc(age/0.6)
        case .throwHand: angle = 6 * sin(3 * .pi * clamped(age/0.82))
        case .rocket: dy -= 55 * f; scale -= 0.12 * f; angle = 12 * sin(3.92 * age)
        case .swim: dx = 9 * sin(4 * age); dy -= 10 + 8 * cos(8 * age); scale = 0.96
        default: break
        }
        let size = around(163,235,0,scale * (1 + squeeze * 0.57),scale * (1 - squeeze))
        var m = size.concatenating(around(163,151,angle)).concatenating(CGAffineTransform(translationX:dx,y:dy))
        if !desk || f > 0.001 {
            // Constrain the transformed feet, not just the center of the body.
            let lower = point(m.b > 0 ? 865 : 83, m.d > 0 ? 908 : 623)
            let bottom = lower.applying(base).applying(m).y
            m.ty -= max(0, bottom - (desk ? 268 : 282))
        }
        let tilt: CGFloat = headRoll + (pose == .sleep ? 5 : 0) + 1.6 * pet.gazeX + 1.1 * sin(1.61 * clock)
        let nod: CGFloat = chin + (pose == .sleep ? 16.0 : 0) + 3.8 * sin(clock * 2.25 - 0.6)
        head = CGAffineTransform(translationX:0,y:nod).concatenating(around(480,511,tilt)).concatenating(base)
        if pose.isReaction {
            let projection = earPose(0,pose,age,clock,rate,feet).concatenating(head).concatenating(m)
            let edge = leftEarEdge.reduce(CGFloat.greatestFiniteMagnitude) { min($0,$1.applying(projection).x) }
            m.tx += max(0, 4 - edge)
        }
        world = m
    }
}

struct Wrist {
    var origin: CGPoint
    var center: CGPoint
    var angle: CGFloat
}
final class Renderer {
    let atlas: Atlas
    private var previous: [Wrist] = []
    private var last: Double = -1
    private(set) var centers: [CGPoint] = []
    init(_ atlas: Atlas) { self.atlas = atlas }
    private func wrist(_ i: Int, _ p: Pet, _ r: Rig) -> Wrist {
        let left = i == 0, side: CGFloat = left ? -1 : 1
        let shoulder = point(left ? 393 : 586,605).applying(r.root)
        let t = r.t, beat = sin(t * .pi / 0.3)
        let inv = r.world.inverted()
        var dest = p.p.desk ? point(left ? 108 : 185,211).applying(inv) : point(left ? 414 : 555,842).applying(r.root)
        var a = side * 4
        let wave = sin(10 * t + CGFloat(i) * 0.6)
        func reach(_ across: CGFloat, _ down: CGFloat) -> CGPoint {
            point(shoulder.x + side * across, shoulder.y + down)
        }
        let chest = point(488,605).applying(r.root)
        let amount = p.pose.isReaction ? envelope(t, CGFloat(p.pose.duration)) : 0
        switch p.pose {
        case .determined:
            dest = point(chest.x + side*39,214+side*9*sin(t*18))
        case .flustered:
            let peek = smooth((t-1.04)/0.55)
            let uncover = left ? 0.22*peek : peek
            let eye = point(left ? 335 : 638,left ? 440 : 400).applying(r.head)
            dest = point(eye.x+side*(4+20*uncover),eye.y+3+33*uncover)
            a = -side*(161-60*uncover+5*wave)
        case .coffee, .sleepy:
            let prop = heldItem(p.pose,r)
            dest = point(prop.x+side*(p.pose == .coffee ? 33 : 45),prop.y+5+side*2)
            a = side * 24
        case .reunion:
            let open = arc((t-0.12)/0.88)
            let hug = envelope(t-0.79,2.31)
            dest = reach(24 + 40*open - 41*hug, 22 - 42*open + 5*sin(6*t))
            a = -side*(52 + 78*open - 73*hug)
        case .shy:
            let cheek = point(left ? 308 : 676,left ? 517 : 480).applying(r.head)
            dest = point(cheek.x+side*(10+4*sin(t*5.6)*amount),cheek.y+6+3*wave)
            a = -side*(122+7*wave)
        case .dizzy:
            dest = reach(27 + 9*wave*amount, 33 + 6*wave*amount)
            a = -side*29
        case .mouse where !left && p.p.desk: dest = point(283,222).applying(inv); a = -14
        case .happy:
            dest = reach(47 + 4 * wave, -6 + 9 * wave)
            a = -side * (113 - 15 * wave)
        case .cheer:
            dest = reach(53 + 5 * wave, -19 + 12 * wave)
            a = -side * (140 + 12 * wave)
        case .wake:
            let stretch = arc(t / 0.92)
            dest = reach(33 + 18 * stretch, 18 - 42 * stretch)
            a = -side * (52 + 85 * stretch)
        case .carry:
            dest = reach(15 + 6 * wave, 43 + 7 * wave)
            a = -side * 13
        case .dance:
            dest = reach(47 + 5 * beat, 5 + side * beat * 27)
            a = -side * 86 + 35 * beat
        case .flip, .rocket: dest = reach(33,28); a = -side * 40
        case .snack, .lean:
            let center = point(488,605).applying(r.root)
            dest = point(center.x + side * (p.pose == .lean ? 22 : 19),center.y + (p.pose == .lean ? 29 : 19) + 3 * wave)
            a = side * 19
        case .bouquet: dest = point(162 + side * 37,218 + side * 3 * sin(5*t)).applying(inv); a = side * 14
        case .ocean, .spinner:
            if !left { dest = point(235,211 + 3 * sin(t*4)).applying(inv); a = 14 }
        case .throwHand where !left: dest = reach(41,28 - 43 * abs(sin(3 * .pi * clamped(t/0.82)))); a = -58
        case .peek: dest = reach(16,29); a = side * 10
        case .swim: dest = point(164 + side * 84 + 16 * sin(t*4),213 + 8 * cos(t*8) - 6 * sin(t*8+side)).applying(inv); a = side * 23
        default: break
        }
        if previous.count == 2 && p.now >= last && p.now - last < 0.22 {
            let factor = CGFloat(exp(-34 * (p.now - last)))
            let old = previous[i]
            dest.x += (old.center.x - dest.x) * factor
            dest.y += (old.center.y - dest.y) * factor
            a += (old.angle - a) * factor
        }
        return Wrist(origin:shoulder,center:dest,angle:a)
    }
    private func arm(_ w: Wrist, _ i: Int) {
        let dx = w.center.x - w.origin.x, dy = w.center.y - w.origin.y
        let length = max(1,hypot(dx,dy) - 8)
        let side: CGFloat = i == 0 ? -1 : 1
        let outward = clamped((side * dx - 0.62 * dy + 8) / 45)
        let slack = clamped((90 - length) / 53)
        let bend = side * (1 - 2 * outward) * min(6 + 7 * slack, length * length / 160)
        layer(CGAffineTransform(translationX:w.origin.x,y:w.origin.y).rotated(by:atan2(-dx,dy))) {
            let axis = CGMutablePath()
            axis.move(to: .zero)
            axis.addQuadCurve(to: point(0,length), control: point(2*bend,length/2))
            let outline = axis.copy(strokingWithWidth: 32, lineCap: .round, lineJoin: .round, miterLimit: 1)
            guard let context = NSGraphicsContext.current?.cgContext else { return }
            context.addPath(outline)
            context.clip()
            atlas.draw("arm",rect:outline.boundingBoxOfPath.insetBy(dx:-1,dy:-1))
        }
    }
    private func face(_ pet: Pet, _ r: Rig) {
        let pose = pet.pose, rate = r.rate
        if pet.rushing { atlas.draw("teeth"); return }
        switch pose {
        case .flustered: atlas.draw(r.t < 1.25 ? "nap" : "curious"); return
        case .coffee: atlas.draw(r.t > 1.05 && r.t < 1.85 ? "wink" : "closed"); return
        case .sleepy: atlas.draw(r.t < 1.7 ? "yawn" : "nap"); return
        case .reunion: atlas.draw(r.t < 0.33 ? "curious" : r.t < 1.05 ? "smile" : "closed"); return
        case .shy: atlas.draw(r.t < 0.35 ? "wink" : "closed"); return
        case .dizzy where r.t > 1.22: atlas.draw(r.t < 2.52 ? "nap" : "curious"); return
        case .sleep: atlas.draw("nap"); return
        case .carry, .peek: atlas.draw("curious"); return
        case .throwHand, .pop: atlas.draw("wink"); return
        case .spinner where r.t < 0.95: atlas.draw("wink"); return
        case .happy, .dance, .sneeze: atlas.draw("smile"); return
        case .cheer, .lean, .bouquet: atlas.draw("closed"); return
        case .wake where r.t < 0.76: atlas.draw("yawn"); return
        case .snack where r.t > 1.04 && r.t < 1.73: atlas.draw("lick"); return
        case .snack where r.t > 1.73: atlas.draw("closed"); return
        default: break
        }
        if rate == 3 { atlas.draw("teeth"); return }
        atlas.draw("head")
        let phase = r.time.truncatingRemainder(dividingBy:5.35)
        let close = arc((phase - 3.5)/0.19)
        let gaze: CGFloat = rate > 0 ? (pose == .left ? -0.85 : 0.85) : pet.gazeX
        for i in 0..<2 {
            let x: CGFloat = i == 0 ? 357 : 616, y: CGFloat = i == 0 ? 434 : 393
            if pose == .dizzy {
                layer(around(x,y,CGFloat(pet.feelings.spin)*r.t*360)) {
                    let path = NSBezierPath()
                    path.move(to:point(x,y))
                    for j in 1...46 {
                        let a = CGFloat(j) * 0.25
                        path.line(to:point(x+3.5*a*cos(a),y+3.5*a*sin(a)))
                    }
                    navy.setStroke(); path.lineWidth = 8; path.stroke()
                }
            } else if close < 0.92 {
                let sy = (1-close) * (rate == 4 ? 1.08 : 1.0)
                let shift = CGAffineTransform(translationX:gaze*7,y:(rate == 0 ? pet.gazeY : 0.72)*7)
                layer(around(x,y,0,1,sy).concatenating(shift)) { atlas.draw(i == 0 ? "eyeL" : "eyeR") }
            } else {
                let path = NSBezierPath()
                path.move(to:point(x-44,y+7))
                path.curve(to:point(x+44,y+2),controlPoint1:point(x-25,y+20),controlPoint2:point(x+20,y+19))
                path.lineWidth = 9; path.lineCapStyle = .round; navy.setStroke(); path.stroke()
            }
            if rate >= 3 {
                stroke(point(x-31,y-(i == 0 ? 102 : 84)), point(x+31,y-(i == 0 ? 84 : 102)), 8, navy)
            }
        }
        if rate == 4 || pose == .flip || (pose == .snack && r.t > 0.44 && r.t < 1.1) {
            atlas.put("mouth",495,518,0.55,-8.5)
        }
    }
    private func details(_ pet: Pet, _ r: Rig) {
        if pet.pose == .shy {
            let glow = envelope(r.t,3,0.52)
            for side: CGFloat in [-1,1] {
                let x: CGFloat = side < 0 ? 353 : 615, y: CGFloat = side < 0 ? 499 : 464
                for n in 0...7 {
                    let radius = 54-CGFloat(n)*4
                    rose.withAlphaComponent(0.13*glow).setFill()
                    NSBezierPath(ovalIn:CGRect(x:x-radius, y:y-radius*0.47, width:radius*2, height:radius*0.94)).fill()
                }
                for j in -1...1 {
                    let a = x+CGFloat(j)*14
                    stroke(point(a-4,y+6),point(a+3,y-5),4,cream.withAlphaComponent(0.82*glow))
                }
            }
        }
        guard pet.rushing else { return }
        for j in 0...2 {
            let u = (r.time*1.85+CGFloat(j)*0.33).truncatingRemainder(dividingBy:1)
            let side: CGFloat = j == 1 ? -1 : 1
            let x = 485 + side*(190+55*u)
            let y = (j == 2 ? CGFloat(278) : 237) + 148*u*u
            let size = 0.45+0.65*arc(u)
            let shift = CGAffineTransform(translationX:x,y:y).rotated(by:side*0.42).scaledBy(x:size,y:size)
            layer(shift) {
                let drop = NSBezierPath()
                drop.move(to:point(0,-29))
                drop.curve(to:point(0,18),controlPoint1:point(-5,-18),controlPoint2:point(-35,17))
                drop.curve(to:point(0,-29),controlPoint1:point(35,17),controlPoint2:point(5,-18))
                drop.close()
                NSColor(srgbRed:0.36,green:0.85,blue:1,alpha:1).setFill()
                drop.fill(); navy.setStroke(); drop.lineWidth = 4; drop.stroke()
                stroke(point(-5,4),point(-6,0),5,.white)
            }
        }
    }
    private func heldItem(_ pose: Pose, _ r: Rig) -> CGPoint {
        let t = r.t
        let lift = envelope(t,CGFloat(pose.duration),0.55)
        let x = point(488,605).applying(r.root).x
        if pose == .coffee { return point(x,222-24*lift-9*arc((t-0.32)/2.1)+1.4*sin(t*3.1)) }
        return point(x+4*lift,218-33*lift+2*sin(t*2.6))
    }
    private func gift(_ pose: Pose, _ r: Rig) {
        let t = r.t, center = heldItem(pose,r)
        let size = envelope(t,CGFloat(pose.duration),0.34)
        guard size > 0.01 else { return }
        let angle: CGFloat = pose == .coffee ? 0.025*sin(t*3.1) : 0.075*cos(t*2.6)
        let transform = CGAffineTransform(translationX:center.x,y:center.y).rotated(by:angle).scaledBy(x:size,y:size)
        layer(transform) {
            if pose == .coffee {
                let handle = NSBezierPath(ovalIn:CGRect(x:15,y:-13,width:23,height:25))
                ink.setStroke(); handle.lineWidth = 9; handle.stroke()
                mint.setStroke(); handle.lineWidth = 4; handle.stroke()
                pill(CGRect(x:-26,y:-20,width:52,height:43),mint,13)
                let rim = NSBezierPath(ovalIn:CGRect(x:-26,y:-25,width:52,height:13))
                cream.setFill(); rim.fill(); ink.setStroke(); rim.lineWidth = 2.3; rim.stroke()
                NSColor(srgbRed:0.49,green:0.25,blue:0.17,alpha:1).setFill()
                NSBezierPath(ovalIn:CGRect(x:-21,y:-22,width:42,height:8)).fill()
                stroke(point(-20,-8),point(-20,3),2.5,cream)
                atlas.put("heart",0,4,0.54)
                for j in -1...1 {
                    let u = (t*0.68+CGFloat(j+1)*0.32).truncatingRemainder(dividingBy:1)
                    let x = CGFloat(j)*11, y = -25-u*18
                    let steam = NSBezierPath()
                    steam.move(to:point(x,y))
                    steam.curve(to:point(x+3,y-22),controlPoint1:point(x+8,y-8),controlPoint2:point(x-6,y-15))
                    steam.lineCapStyle = .round
                    navy.withAlphaComponent(0.32*arc(u)).setStroke(); steam.lineWidth = 4; steam.stroke()
                    cream.withAlphaComponent(0.94*arc(u)).setStroke(); steam.lineWidth = 2.4; steam.stroke()
                }
            } else {
                let lilac = NSColor(srgbRed:0.69,green:0.61,blue:0.97,alpha:1)
                let trim = NSColor(srgbRed:0.87,green:0.82,blue:1,alpha:1)
                let pillow = NSBezierPath()
                pillow.move(to:point(-50,-29))
                for k in 0...3 {
                    let a: CGFloat = k%2 == 0 ? 1 : -1
                    let b: CGFloat = k < 2 ? 1 : -1
                    if k%2 == 0 {
                        pillow.curve(to:point(50*b,-29*b),controlPoint1:point(-16*b,-24*b),controlPoint2:point(16*b,-24*b))
                    } else {
                        pillow.curve(to:point(50*b,29*b),controlPoint1:point(44*b,12*a*b),controlPoint2:point(44*b,12*b))
                    }
                }
                pillow.close(); lilac.setFill(); pillow.fill()
                ink.setStroke(); pillow.lineWidth = 2.6; pillow.stroke()
                layer(CGAffineTransform(scaleX:0.88,y:0.82)) {
                    trim.setStroke(); pillow.lineWidth = 1.6; pillow.stroke()
                }
                gold.setFill(); NSBezierPath(ovalIn:CGRect(x:-17,y:-15,width:30,height:30)).fill()
                lilac.setFill(); NSBezierPath(ovalIn:CGRect(x:-7,y:-18,width:25,height:25)).fill()
                atlas.put("spark",13,-6,0.43,6)
                atlas.put("spark",-27,8,0.27,-8)
            }
        }
        if pose == .sleepy {
            for j in 0...2 {
                let u = (t*0.43+CGFloat(j)/3).truncatingRemainder(dividingBy:1)
                text("z",247+25*u,102-66*u,size:4+20*arc(u)*size)
            }
        }
    }
    static func captionY(_ p: Pet) -> CGFloat {
        p.pose.isReaction || !p.choices.isEmpty ? 21 : 61
    }
    static func button(_ i: Int, _ n: Int) -> CGRect {
        let w: CGFloat = n == 3 ? 103 : n == 2 ? 144 : 129
        return CGRect(x:180 - (w+6)*CGFloat(n)/2 + CGFloat(i)*(w+6)+3,y:44,width:w,height:35)
    }
    func draw(_ p: Pet) {
        let r = Rig(p), t = r.t, pose = p.pose
        NSGraphicsContext.current?.imageInterpolation = .high
        let shift = CGAffineTransform(translationX:0,y:96)
        layer(shift) {
            if p.away {
                atlas.put("box",180,176 + 4*sin(r.time*4),1.12)
                if !p.ready {
                    atlas.put("plane",180+82*sin(r.time*2),105+8*cos(r.time*2),0.75)
                    pill(CGRect(x:98,y:218,width:164,height:35),cream)
                    text(Pet.places[p.p.destination]+" · \(max(0,Int(ceil(p.p.returnTime-p.now)))) 秒",180,235)
                }
                return
            }
            NSColor.black.withAlphaComponent(0.16).setFill()
            NSBezierPath(ovalIn:CGRect(x:31,y:249,width:284,height:24)).fill()
            var hands = [wrist(0,p,r),wrist(1,p,r)]
            previous = hands; last = p.now
            for i in 0...1 {
                if pose.isReaction { break }
                let strike = arc(CGFloat(p.now - p.pawTime[i])/0.22)
                hands[i].center.y += (p.p.desk ? 11 : 5) * strike
            }
            centers = hands.map { $0.center.applying(r.world) }
            layer(r.world) {
                layer(r.root) {
                    if r.sitting { atlas.draw("sitting") }
                    else {
                        atlas.draw("legs",opacity:r.feet)
                        atlas.draw("torso")
                    }
                }
                layer(r.head) {
                    for i in 0...1 {
                        layer(earPose(i,pose,t,r.time,r.rate,r.feet)) { atlas.draw(i == 0 ? "earL" : "earR") }
                    }
                }
            }
            if p.p.desk {
                atlas.draw("desk")
                for i in 0...1 where p.now-p.pawTime[i] < 0.17 {
                    pill(CGRect(x:i == 0 ? 101 : 177,y:230,width:15,height:8),gold,3)
                }
            }
            layer(r.world) {
                let covering = pose == .flustered
                if !r.sitting && !covering { for i in 0...1 { arm(hands[i],i) } }
                layer(r.head) {
                    face(p,r)
                    details(p,r)
                }
                if covering { for i in 0...1 { arm(hands[i],i) } }
                if pose == .coffee || pose == .sleepy { gift(pose,r) }
            }
            // The rim and stems are held between sleeve and paw.
            let right = centers[1]
            switch pose {
            case .swim: atlas.put("ring",164+16*sin(t*4),218+8*cos(t*8))
            case .spinner:
                stroke(right,point(286,104),7); stroke(right,point(286,104),3,cream)
                atlas.put("spinner",286,104,0.82,570*t)
            case .ocean: text("🐚",right.x+14,right.y-23,size:43)
            case .bouquet: atlas.put("flower",(centers[0].x+right.x)/2,(centers[0].y+right.y)/2+10,1,5*sin(5*t))
            case .snack:
                let u = clamped(t/0.78), lip = point(498,518).applying(r.head).applying(r.world)
                atlas.put("berry",303+(lip.x-303)*u*u,220+(lip.y-220)*u-28*arc(u),(1-0.46*u)*(1-clamped((t-0.76)/0.32)),20-50*u)
            default: break
            }
            if !r.sitting {
                layer(r.world) {
                    for i in 0...1 {
                        let w = hands[i]
                        // Never cross-fade the foreground into the keyboard.
                        atlas.put(i == 0 ? "pawL" : "pawR",w.center.x,w.center.y,1,w.angle)
                    }
                }
            }
            if [.happy,.lean,.bouquet,.reunion,.shy].contains(pose) {
                for i in 0...3 {
                    let u = (t*0.85+CGFloat(i)/4).truncatingRemainder(dividingBy:1)
                    atlas.put("heart",(i%2 == 0 ? 53 : 283)+16*sin(5*u),150-115*u,1.1*arc(u))
                }
            }
            if pose == .dizzy {
                for j in 0...2 {
                    let u = t*5 + CGFloat(j)*2.094
                    let y: CGFloat = 33 + 12*sin(u) + 32*envelope(t-1.04,1.81,0.47)
                    atlas.put("spark",161+62*cos(u),y,0.63+0.17*sin(u),t*130)
                }
            }
            if [.stars,.flip,.cheer,.land].contains(pose) || (r.rate >= 3 && !p.rushing) {
                for i in 0...3 { atlas.put("spark",i%2 == 0 ? 32 : 290,192-CGFloat(i)*33,0.84+0.3*sin(r.time*15+CGFloat(i)),t*60) }
            }
            switch pose {
            case .plane: atlas.put("plane",176-129*cos(t*2.94),82-49*abs(sin(t*2.94)),0.86,22*sin(t*3))
            case .rocket: text("🚀",296,212-(t*124).truncatingRemainder(dividingBy:160),size:44)
            case .bubble: atlas.put("bubble",72,171-24*min(t,3),1.16*arc(t/4.2))
            case .sleep: text("Z z",291,68+7*sin(t*2),size:23)
            case .dance: text("♫",42,131+32*sin(4*t),size:40); text("♪",297,131-32*sin(4*t),size:40)
            case .peek: text("?",280,86,size:32)
            case .throwHand: text(Pet.hands[p.revealAt == nil ? p.hand : (Int(t*5)%3)],286,110,size:19)
            case .pop, .sneeze: for i in 0...4 { atlas.put("spark",182+49*t,122+CGFloat(i)*18,0.6) }
            default: break
            }
        }
        if let end = p.gameEnd {
            atlas.put("bubble",p.bubblePoint.x,p.bubblePoint.y)
            pill(CGRect(x:65,y:42,width:230,height:35),mint)
            text("戳泡泡  \(p.score) 个 · \(max(0,Int(ceil(end-p.now)))) 秒",180,60)
        } else if !p.line.isEmpty {
            let cy = Self.captionY(p)
            pill(CGRect(x:16,y:cy-17,width:328,height:34),cream)
            text(p.line,180,cy)
            for i in p.choices.indices {
                let rect = Self.button(i,p.choices.count)
                pill(rect,[mint,gold,rose][i%3]); text(p.choices[i].0,rect.midX,rect.midY,size:14,maxWidth:rect.width-10)
            }
        } else if let end = p.focusEnd {
            let sec = Int(ceil(max(0,end-p.now)))
            pill(CGRect(x:92,y:44,width:176,height:34),cream)
            text((p.resting ? "休息 " : "专注 ") + String(format:"%02d:%02d",sec/60,sec%60),180,61)
        }
    }
}
