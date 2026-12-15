import AppKit

private func expect(_ assertion: @autoclosure () -> Bool, _ reason: String) throws {
    if !assertion() { throw NSError(domain:"TapMateChecks",code:1,userInfo:[NSLocalizedDescriptionKey:reason]) }
}

private func checkMoods(_ url: URL) throws {
    let old = """
    {"affection":37,"wins":6,"losses":2,"draws":1,"best":9,"focusCount":4,"finds":31,
     "destination":-1,"returnTime":0,"desk":false,"linked":true,"pinned":true,"active":true,
     "muted":true,"scale":1.15,"x":120,"y":50}
    """
    try Data(old.utf8).write(to:url)
    var profile = Profile.load(url)
    try expect(profile.affection == 37 && profile.finds == 31 && !profile.desk && profile.x == 120, "v1 saves")
    try expect(profile.emotions == nil && profile.reactToDelete != true, "default permissions")
    let fast = Pet(profile,now:0)
    fast.update(0.1,count:8)
    try expect(!fast.rushing, "slow")
    fast.update(0.2,count:1)
    try expect(fast.rushing && fast.pawTime[1] == 0.2, "fast paws")
    fast.update(1.1)
    try expect(!fast.rushing, "sweat clears")
    let quiet = Pet(profile,now:0)
    quiet.update(0.1,count:1,deleting:true)
    quiet.update(1.1,deleting:true)
    try expect(quiet.pose != .flustered, "deletion is opt-in")
    profile.reactToDelete = true
    let erase = Pet(profile,now:0)
    for i in 0...3 {
        let time = Double(i)*0.24
        erase.update(time,count:1,deleting:true)
        if i < 3 { try expect(erase.pose != .flustered, "premature fluster") }
        erase.update(time+0.09)
    }
    try expect(erase.pose == .flustered, "delete taps")
    erase.update(4,count:1,deleting:true)
    erase.update(5,deleting:true)
    try expect(erase.pose != .flustered, "cooldown")
    let held = Pet(profile,now:0)
    held.update(0.1,deleting:true)
    held.update(0.99,deleting:true)
    try expect(held.pose == .flustered, "held delete")
    for direction in [-1.0,1.0] {
        let loop = Pet(profile,now:0)
        for i in 0...37 {
            let a = direction*Double(i)*0.3
            loop.update(Double(i)*0.025,dx:15*cos(a),dy:15*sin(a))
        }
        try expect(loop.pose == .dizzy && loop.feelings.spin == direction,"circle direction")
        loop.update(4,count:1)
        try expect(loop.tempo == 1, "typing resumes")
    }
    let shake = Pet(profile,now:0)
    for i in 0...30 { shake.update(Double(i)*0.03, dx:i%2 == 0 ? -60 : 60) }
    try expect(shake.pose == .mouse,"reversals are not circles")
    let work = Pet(profile,now:0)
    for i in 0...44 { work.update(Double(i)*60,count:1) }
    try expect(work.pose != .coffee, "no early coffee")
    work.update(2700,count:1)
    try expect(work.pose == .coffee, "coffee")
    let paused = Pet(profile,now:0)
    for i in 0...45 where !(19...24).contains(i) { paused.update(Double(i)*60,dx:6) }
    try expect(paused.pose != .coffee,"idle resets work")
    let night = Pet(profile,now:0)
    night.update(0,count:1,hour:23); night.update(89,dx:1,hour:23)
    try expect(night.pose != .sleepy,"bedtime requires work")
    night.update(90,dx:2,hour:0)
    try expect(night.pose == .sleepy,"night across midnight")
    night.update(104,count:1,hour:0)
    try expect(night.pose != .sleepy,"night cooldown")
    let pats = Pet(profile,now:0)
    for i in 0...2 { pats.update(Double(i)); pats.tap(false,onHead:false) }
    try expect(pats.pose != .shy, "body taps")
    for i in 3...5 { pats.update(Double(i)); pats.tap(false) }
    try expect(pats.pose == .shy, "three pats")
    pats.tap(true)
    try expect(pats.pose == .flip, "double click takes priority")
    try expect(Pet(profile,now:30000).pose == .idle, "first launch")
    profile.lastSeen = 100
    try profile.save(url)
    try expect(Pet(Profile.load(url),now:21700).pose == .reunion,"return across restart")
    let back = Pet(profile,now:101)
    back.update(180); back.update(21800,dx:2)
    try expect(back.pose == .reunion, "return after sleep")
    for i in 0...7 {
        let q = Pet(profile,now:500)
        switch i {
        case 0: q.clock()
        case 1: q.act(.sleep)
        case 2: q.game()
        case 3: q.leave(0)
        case 4: q.p.active = false
        case 5: q.p.emotions = false
        case 6: q.p.linked = false
        default: q.rps()
        }
        q.update(501,count:1,deleting:true)
        q.update(502,count:1,deleting:true)
        try expect(!q.pose.isReaction,"quiet and manual modes")
    }
    print("PASS v1 saves, 7 mood triggers, negative cases, priority, cooldown and recovery")
}

func verify(_ atlas: Atlas, _ directory: URL) throws {
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories:true)
    let path = directory.appendingPathComponent("test-profile.json")
    try checkMoods(path)
    let p = Pet(Profile(), now: 20)
    p.act(.snack)
    try p.p.save(path)
    try expect(Profile.load(path).affection == 2, "profile round trip")
    for (count,tempo) in [(1,1),(5,2),(10,3),(20,4)] {
        let q = Pet(Profile(),now:0)
        q.update(0.05,count:count)
        try expect(q.tempo == tempo, "typing tempo \(tempo)")
        q.update(0.7)
        try expect(q.tempo == 0, "release")
    }
    p.act(.idle)
    p.update(23,dx:3)
    try expect(p.pose == .mouse, "mouse")
    p.act(.sleep); p.tap(false)
    try expect(p.pose == .wake, "wake")
    p.tap(true)
    try expect(p.pose == .flip, "double-click")
    p.game(); p.pop(p.bubblePoint); p.update(39)
    try expect(!p.playing && p.p.best == 1, "bubble game")
    p.choose(0,1); p.update(40)
    try expect(p.p.wins == 1, "rock paper scissors")
    p.leave(0); p.update(61); p.unwrap()
    try expect(!p.away && p.has(0), "trip")
    p.clock(); p.update(1562)
    try expect(p.resting && p.p.focusCount == 1,"focus")
    p.update(1863)
    try expect(p.focusEnd == nil, "break")
    print("PASS profile, input, wake, flip, game, RPS, trip, focus")

    let padding = 24, width = 408, height = 430
    guard let bitmap = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:width,pixelsHigh:height,bitsPerSample:8,
            samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:width*4,bitsPerPixel:32),
          let graphics = NSGraphicsContext(bitmapImageRep:bitmap),
          let pixels = bitmap.bitmapData else { throw CocoaError(.fileWriteUnknown) }
    let context = graphics.cgContext
    let target = NSGraphicsContext(cgContext:context, flipped:true)
    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    NSGraphicsContext.current = target
    context.translateBy(x:CGFloat(padding), y:CGFloat(height-padding))
    context.scaleBy(x:1,y:-1)
    let columns = 4, cellWidth = 360, cellHeight = 382
    guard let sheet = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:columns*cellWidth,pixelsHigh:2*cellHeight,
          bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:32),
          let gallery = NSGraphicsContext(bitmapImageRep:sheet) else { throw CocoaError(.fileWriteUnknown) }
    let examples: [(Pose,Double)] = [(.idle,0.2),(.determined,0.70),(.flustered,1.82),(.dizzy,0.68),
                                    (.coffee,1.55),(.sleepy,2.35),(.reunion,0.61),(.shy,1.4)]
    NSGraphicsContext.current = NSGraphicsContext(cgContext:gallery.cgContext,flipped:true)
    gallery.cgContext.translateBy(x:0,y:CGFloat(2*cellHeight))
    gallery.cgContext.scaleBy(x:1,y:-1)
    for (n, entry) in examples.enumerated() {
        let (pose, at) = entry
        let q = Pet(Profile(),now:13)
        if pose.isReaction { q.react(pose) } else { q.home("TapMate  ·  史迪仔的七种小情绪") }
        q.now += at
        gallery.cgContext.saveGState()
        gallery.cgContext.translateBy(x:CGFloat(n%columns*cellWidth),y:CGFloat(n/columns*cellHeight))
        let bg = (n+n/columns)%2 == 0 ? NSColor(srgbRed:0.91,green:0.97,blue:1,alpha:1) :
            NSColor(srgbRed:1,green:0.97,blue:0.92,alpha:1)
        bg.setFill()
        NSBezierPath(rect:CGRect(x:0,y:0,width:cellWidth,height:cellHeight)).fill()
        Renderer(atlas).draw(q)
        gallery.cgContext.restoreGState()
    }
    gallery.cgContext.flush()
    NSGraphicsContext.current = target
    guard let preview = sheet.representation(using:.png,properties:[:]) else { throw CocoaError(.fileWriteUnknown) }
    try preview.write(to:directory.appendingPathComponent("preview.png"))
    var count = 0
    for desk in [true,false] {
        for pose in Pose.allCases {
            let q = Pet(Profile(),now:13)
            q.p.desk = desk; q.say("")
            q.show(pose)
            let painter = Renderer(atlas)
            let duration = pose.duration.isFinite && pose.duration > 0 ? pose.duration : 1.2
            let frames = pose == .flip ? 60 : pose.isReaction ? 270 : 10
            for index in 0..<frames {
                if pose.isReaction {
                    q.gazeX = [CGFloat(0),-1,1][index/90]
                    q.now = 13 + duration * Double(index%90)/90
                } else { q.now = 13 + duration * Double(index)/Double(frames) }
                if pose == .left || pose == .right {
                    q.lastTap = q.now - 0.08
                    q.taps = Array(repeating:q.lastTap,count:[1,5,10,20][index%4])
                    q.pawTime[pose == .left ? 0 : 1] = q.lastTap
                }
                context.clear(CGRect(x:-padding,y:-padding,width:width,height:height))
                painter.draw(q)
                context.flush()
                // This render omits the caption so a covered ear cannot hide behind it.
                let safeTop = pose.isReaction ? padding + Int(Renderer.captionY(q)) + 21 : padding
                var solid = 0, outside = 0, underCaption = 0
                for y in 0..<height {
                    for x in 0..<width where pixels[(y*width+x)*4+3] > 110 {
                        solid += 1
                        if y < safeTop { underCaption += 1 }
                        if x < padding || x >= width-padding || y < padding || y >= height-padding { outside += 1 }
                    }
                }
                let frame = "\(pose.rawValue) desk=\(desk) frame \(index)"
                try expect(solid > 7500, "empty render \(frame) area=\(solid)")
                try expect(outside == 0, "clipped \(frame) pixels=\(outside)")
                try expect(underCaption == 0, "caption overlap \(frame) pixels=\(underCaption)")
                try expect(painter.centers.count == 2 && painter.centers.allSatisfy { $0.x.isFinite && $0.y.isFinite }, "wrists \(frame)")
                if pose == .coffee || pose == .sleepy {
                    let span = painter.centers[1].x - painter.centers[0].x
                    try expect(span >= 60 && span <= 100, "two-paw grip \(frame)")
                }
                if pose == .idle {
                    // Logical y=122 is above the keyboard, at the center of the face.
                    let i = ((padding+96+122)*width+padding+167)*4
                    try expect(pixels[i+3] > 200 && pixels[i+2] > pixels[i], "face registration \(frame)")
                }
                if index == frames/2 {
                    let name = (desk ? "desk-" : "seated-") + pose.rawValue + ".png"
                    guard let data = bitmap.representation(using:.png,properties:[:]) else { throw CocoaError(.fileWriteUnknown) }
                    try data.write(to:directory.appendingPathComponent(name))
                }
                count += 1
            }
        }
    }
    print("PASS mood caption clearance, three gaze directions")
    print("PASS \(Pose.allCases.count) poses, desk on/off, \(count) rendered frames")
}
