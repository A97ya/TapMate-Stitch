import AppKit
import CoreGraphics

private final class PetPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

final class PetView: NSView {
    let pet: Pet
    let renderer: Renderer
    weak var controller: PetController?
    private var press: NSPoint?
    private var initial = NSPoint.zero
    private var draggingPet = false
    private var selected: Int?
    override var isFlipped: Bool { true }
    override var isOpaque: Bool { false }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    init(_ pet: Pet, atlas: Atlas) {
        self.pet = pet
        renderer = Renderer(atlas)
        super.init(frame: NSRect(x: 0, y: 0, width: 360, height: 382))
    }
    required init?(coder: NSCoder) { return nil }

    override func draw(_ dirtyRect: NSRect) {
        NSGraphicsContext.current?.cgContext.clear(bounds)
        renderer.draw(pet)
    }

    private func button(_ pt: NSPoint) -> Int? {
        pet.choices.indices.first { Renderer.button($0, pet.choices.count).contains(pt) }
    }
    override func mouseDown(with event: NSEvent) {
        press = NSEvent.mouseLocation
        initial = window?.frame.origin ?? .zero
        selected = button(convert(event.locationInWindow, from: nil))
    }
    override func mouseDragged(with event: NSEvent) {
        guard let press = press, selected == nil, !pet.playing else { return }
        let mouse = NSEvent.mouseLocation
        let dx = mouse.x - press.x, dy = mouse.y - press.y
        guard draggingPet || hypot(dx,dy) >= 4 else { return }
        if !draggingPet && !pet.away && pet.revealAt == nil { pet.act(.carry) }
        draggingPet = true
        window?.setFrameOrigin(NSPoint(x: initial.x + dx, y: initial.y + dy))
    }
    override func mouseUp(with event: NSEvent) {
        defer { press = nil; selected = nil; draggingPet = false }
        guard press != nil else { return }
        let pt = convert(event.locationInWindow, from: nil)
        if draggingPet {
            if pet.pose == .carry { pet.act(.land) }
            controller?.fit()
        } else if pet.playing {
            pet.pop(pt)
        } else if let index = selected {
            if button(pt) == index { pet.choices[index].1() }
        } else if !pet.line.isEmpty && pt.y < 82 {
            pet.say("")
        } else {
            let rig = Rig(pet)
            let local = CGPoint(x:pt.x, y:pt.y-96).applying(rig.world.inverted()).applying(rig.head.inverted())
            let onHead = CGRect(x:250, y:180, width:468, height:415).contains(local)
            pet.tap(event.clickCount > 1, onHead:onHead)
        }
        needsDisplay = true
    }
    override func scrollWheel(with event: NSEvent) {
        if event.scrollingDeltaY != 0 {
            controller?.resize(pet.p.scale + (event.scrollingDeltaY > 0 ? 0.07 : -0.07))
        }
    }
    override func rightMouseDown(with event: NSEvent) {
        if let controller = controller {
            NSMenu.popUpContextMenu(controller.makeMenu(), with: event, for: self)
        }
    }
}

final class PetController: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let pet: Pet
    let view: PetView
    let panel: NSPanel
    let storage: URL
    let testing: Bool
    private var status: NSStatusItem?
    private var timer: Timer?
    private var lastMouse = NSEvent.mouseLocation
    private var keyCounter: UInt32?
    private var actions = [() -> Void]()
    private var lastSave = 0.0
    private var lastPaint = 0.0
    private var deleteAllowed = false
    private var clockMinute = -1
    private var localHour = 12
    private(set) var updates = 0

    init(atlas: Atlas, profile: URL, testing: Bool) {
        self.testing = testing
        storage = profile
        pet = Pet(Profile.load(profile), now: Date.timeIntervalSinceReferenceDate)
        view = PetView(pet, atlas: atlas)
        panel = PetPanel(contentRect: view.frame, styleMask: [.borderless,.nonactivatingPanel],
                         backing: .buffered, defer: false)
        super.init()
        view.controller = self
        panel.contentView = view
        panel.isReleasedWhenClosed = false
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary,.ignoresCycle]
        panel.level = pet.p.pinned ? .floating : .normal
        pet.chime = { name in NSSound(named: NSSound.Name(name))?.play() }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let position = (pet.p.x, pet.p.y)
        resize(pet.p.scale)
        if let x = position.0, let y = position.1 {
            panel.setFrameOrigin(NSPoint(x: x, y: y))
            fit()
        } else { resetPosition() }
        if !testing {
            deleteAllowed = pet.p.reactToDelete == true && CGPreflightListenEventAccess()
            let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            item.button?.image = NSApplication.shared.applicationIconImage?.copy() as? NSImage
            item.button?.image?.size = NSSize(width: 19, height: 19)
            if item.button?.image == nil { item.button?.title = "T" }
            item.button?.toolTip = "TapMate"
            let menu = NSMenu()
            menu.delegate = self
            item.menu = menu
            status = item
        }
        panel.orderFrontRegardless()
        let timer = Timer(timeInterval: 1.0/60, repeats: true) { [weak self] _ in self?.tick() }
        self.timer = timer
        RunLoop.main.add(timer, forMode: .common)
        tick()
        if testing {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
                guard let self = self, self.updates > 2, self.panel.isVisible else { exit(2) }
                print("Window visible, updates \(self.updates)")
                NSApp.terminate(nil)
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        timer?.invalidate()
        rememberPosition()
        pet.p.lastSeen = Date.timeIntervalSinceReferenceDate
        save()
    }

    private func save() {
        do { try pet.p.save(storage); pet.dirty = false }
        catch { NSLog("TapMate: unable to save progress: %@", error.localizedDescription) }
    }
    private func rememberPosition() {
        pet.p.x = panel.frame.minX
        pet.p.y = panel.frame.minY
    }
    func fit() {
        let screen = panel.screen ?? NSScreen.main
        guard let area = screen?.visibleFrame else { return }
        let f = panel.frame
        panel.setFrameOrigin(NSPoint(x: max(area.minX,min(f.minX,area.maxX - f.width)),
                                     y: max(area.minY,min(f.minY,area.maxY - f.height))))
        rememberPosition()
    }
    private func resetPosition() {
        if let area = NSScreen.main?.visibleFrame {
            panel.setFrameOrigin(NSPoint(x: area.maxX - panel.frame.width - 16, y: area.minY + 8))
        }
        fit()
        panel.orderFrontRegardless()
    }
    func resize(_ scale: Double) {
        pet.p.scale = min(1.63,max(0.55,scale))
        let old = panel.frame
        let width = 360 * pet.p.scale
        panel.setFrame(NSRect(x: old.midX - width/2, y: old.minY, width: width, height: 382 * pet.p.scale), display: false)
        view.bounds = NSRect(x: 0, y: 0, width: 360, height: 382)
        fit()
    }
    private func resetInput() {
        lastMouse = NSEvent.mouseLocation
        keyCounter = nil
        pet.resetKeys()
    }
    private func tick() {
        let now = Date.timeIntervalSinceReferenceDate
        if !panel.isVisible && now - lastPaint < 0.5 { return }
        lastPaint = now
        var count = 0
        var delta = NSPoint.zero
        var deleting = false
        if panel.isVisible && pet.p.linked && !testing {
            // Typing pace uses only the aggregate event counter.
            // Opt-in only, and only if macOS grants access. No text or event stream.
            if pet.enabled && pet.p.reactToDelete == true && deleteAllowed {
                deleting = CGEventSource.keyState(.combinedSessionState, key: 0x33) ||
                           CGEventSource.keyState(.combinedSessionState, key: 0x75)
            }
            let total = CGEventSource.counterForEventType(.combinedSessionState, eventType: .keyDown)
            if let previous = keyCounter, total >= previous { count = min(32,Int(total - previous)) }
            keyCounter = total
            let mouse = NSEvent.mouseLocation
            delta = NSPoint(x: mouse.x-lastMouse.x,y: mouse.y-lastMouse.y)
            lastMouse = mouse
            pet.gazeX = max(-1,min(1,(mouse.x-panel.frame.midX)/420))
            pet.gazeY = max(-1,min(1,(panel.frame.midY-mouse.y)/300))
        } else {
            pet.gazeX = 0; pet.gazeY = 0
        }
        let minute = Int(now / 60)
        if minute != clockMinute {
            clockMinute = minute
            localHour = Calendar.autoupdatingCurrent.component(.hour, from:Date(timeIntervalSinceReferenceDate:now))
            if !testing && pet.p.reactToDelete == true { deleteAllowed = CGPreflightListenEventAccess() }
        }
        if pet.p.lastSeen == nil || now - (pet.p.lastSeen ?? now) >= 300 { pet.p.lastSeen = now }
        pet.update(now,count:count,dx:delta.x,dy:delta.y,deleting:deleting,hour:localHour)
        if panel.isVisible { view.needsDisplay = true; updates += 1 }
        if pet.dirty && now-lastSave > 0.8 { save(); lastSave = now }
    }

    func makeMenu() -> NSMenu {
        let menu = NSMenu()
        menuNeedsUpdate(menu)
        return menu
    }
    @objc private func performChoice(_ item: NSMenuItem) {
        if actions.indices.contains(item.tag) { actions[item.tag]() }
    }
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        actions.removeAll()
        func item(_ label: String, _ checked: Bool = false, in parent: NSMenu? = nil, action: @escaping () -> Void) {
            let entry = NSMenuItem(title: label, action: #selector(performChoice(_:)), keyEquivalent: "")
            entry.target = self
            entry.tag = actions.count
            entry.state = checked ? .on : .off
            actions.append(action)
            (parent ?? menu).addItem(entry)
        }
        let pet = self.pet
        menu.addItem(withTitle: "TapMate · 亲密度 \(pet.p.affection)", action: nil, keyEquivalent: "")
        item(panel.isVisible ? "隐藏桌宠" : "显示桌宠") { [weak self] in
            guard let self = self else { return }
            if self.panel.isVisible { self.panel.orderOut(nil) } else { self.panel.orderFrontRegardless() }
            self.resetInput()
        }
        menu.addItem(.separator())
        if pet.away {
            item(pet.ready ? "拆开礼物" : "提前叫回来") { if pet.ready { pet.unwrap() } else { pet.recall() } }
        } else if pet.playing {
            item("结束戳泡泡") { pet.gameEnd = nil; pet.act(.idle) }
        } else if pet.revealAt == nil {
            item("聊两句") { pet.chat() }
            item("猜拳") { pet.rps() }
            item("出门寻宝") { pet.map() }
            item("戳泡泡") { pet.game() }
            let play: [(String,Pose)] = [("喂颗草莓",.snack),("跳支舞",.dance),("吹个泡泡",.bubble),
                ("翻个跟头",.flip),("抱一下",.lean),pet.pose == .sleep ? ("起床啦",.wake) : ("打个盹",.sleep)]
            for (title,pose) in play { item(title) { pet.act(pose) } }
            for i in Pet.tricks.indices where pet.has(i) {
                item("收藏 · " + Pet.items[i]) { pet.act(Pet.tricks[i]) }
            }
            item(pet.focusEnd == nil ? "专注 25 分钟" : "结束计时") { pet.clock() }
        }
        menu.addItem(.separator())
        item("显示键盘和鼠标", pet.p.desk) { pet.p.desk.toggle() }
        item("键鼠联动", pet.p.linked) { [weak self] in pet.p.linked.toggle(); self?.resetInput() }
        item("主动互动", pet.p.active) { pet.p.active.toggle(); pet.stopReactions() }
        item("情绪互动", pet.p.emotions != false) {
            pet.p.emotions = pet.p.emotions == false
            pet.stopReactions()
        }
        if pet.enabled {
            let preview = NSMenu(title:"表情预览")
            let row = menu.addItem(withTitle:"表情预览", action:nil, keyEquivalent:"")
            row.submenu = preview
            for (pose, label) in Pose.reactions { item(label, in:preview) { pet.react(pose) } }
            if pet.p.linked {
                let optedIn = pet.p.reactToDelete == true
                let label = optedIn && !deleteAllowed ? "连续删除反应（待授权）" : "连续删除反应"
                item(label, optedIn) { [weak self] in
                    guard let self = self else { return }
                    pet.p.reactToDelete = !optedIn
                    pet.feelings.clearDelete()
                    self.deleteAllowed = false
                    if !optedIn {
                        self.save()
                        self.deleteAllowed = CGPreflightListenEventAccess() || CGRequestListenEventAccess()
                        if !self.deleteAllowed { pet.say("请在系统设置中允许输入监控后重新打开。", 9) }
                    }
                }
            }
        }
        item("静音", pet.p.muted) { pet.p.muted.toggle() }
        item("总在最上面", pet.p.pinned) { [weak self] in
            pet.p.pinned.toggle()
            self?.panel.level = pet.p.pinned ? .floating : .normal
        }
        item("恢复大小和位置") { [weak self] in self?.resize(0.83); self?.resetPosition() }
        item("退出") { NSApp.terminate(nil) }
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let arguments = CommandLine.arguments
do {
    guard let resources = Bundle.main.resourceURL else { throw CocoaError(.fileNoSuchFile) }
    let atlas = try Atlas(resources)
    let testing = arguments.count == 3 && arguments[1] == "--smoke"
    if arguments.count == 3 && arguments[1] == "--check" {
        try verify(atlas, URL(fileURLWithPath: arguments[2], isDirectory: true))
        exit(0)
    }
    if !testing, let id = Bundle.main.bundleIdentifier,
       let other = NSRunningApplication.runningApplications(withBundleIdentifier: id).first(where: {
           $0.processIdentifier != ProcessInfo.processInfo.processIdentifier
       }) {
        other.activate(options: [])
        exit(0)
    }
    let dir = testing ? URL(fileURLWithPath: arguments[2], isDirectory: true) :
        FileManager.default.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("TapMate-Stitch")
    let delegate = PetController(atlas: atlas, profile: dir.appendingPathComponent("progress.json"), testing: testing)
    app.delegate = delegate
    withExtendedLifetime(delegate) { app.run() }
} catch {
    NSLog("TapMate: %@", error.localizedDescription)
    exit(1)
}
