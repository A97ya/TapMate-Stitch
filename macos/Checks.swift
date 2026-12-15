import AppKit

private func expect(_ assertion: @autoclosure () -> Bool, _ reason: String) throws {
    if !assertion() { throw NSError(domain:"TapMateChecks",code:1,userInfo:[NSLocalizedDescriptionKey:reason]) }
}

func verify(_ atlas: Atlas, _ directory: URL) throws {
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories:true)
    let path = directory.appendingPathComponent("test-profile.json")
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
    var count = 0
    for desk in [true,false] {
        for pose in Pose.allCases {
            let q = Pet(Profile(),now:13)
            q.p.desk = desk; q.say("")
            q.show(pose)
            let painter = Renderer(atlas)
            let duration = pose.duration.isFinite && pose.duration > 0 ? pose.duration : 1.2
            let frames = pose == .flip ? 60 : 10
            for index in 0..<frames {
                q.now = 13 + duration * Double(index)/Double(frames)
                if pose == .left || pose == .right {
                    q.lastTap = q.now - 0.08
                    q.taps = Array(repeating:q.lastTap,count:[1,5,10,20][index%4])
                    q.pawTime[pose == .left ? 0 : 1] = q.lastTap
                }
                context.clear(CGRect(x:-padding,y:-padding,width:width,height:height))
                painter.draw(q)
                context.flush()
                var solid = 0, outside = 0
                for y in 0..<height {
                    for x in 0..<width where pixels[(y*width+x)*4+3] > 110 {
                        solid += 1
                        if x < padding || x >= width-padding || y < padding || y >= height-padding { outside += 1 }
                    }
                }
                let frame = "\(pose.rawValue) desk=\(desk) frame \(index)"
                try expect(solid > 7500, "empty render \(frame) area=\(solid)")
                try expect(outside == 0, "clipped \(frame) pixels=\(outside)")
                try expect(painter.centers.count == 2 && painter.centers.allSatisfy { $0.x.isFinite && $0.y.isFinite }, "wrists \(frame)")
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
    print("PASS \(Pose.allCases.count) poses, desk on/off, \(count) rendered frames")
}
