import Combine
import SwiftUI
import UserNotifications

func L(_ key: String) -> String {
    NSLocalizedString(key, comment: "")
}

extension Date {
    func plus(_ days: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: days, to: self) ?? self
    }
    var stamp: String { formatted(date: .abbreviated, time: .shortened) }
}

enum Kind: String, CaseIterable, Codable, Identifiable {
    case time, letter, prediction, when, box, surprise
    var id: Self { self }
    var gem: Int {
        switch self {
        case .time: 12
        case .letter: 13
        case .prediction: 14
        case .when: 8
        case .box: 15
        case .surprise: 11
        }
    }
    var title: String {
        switch self {
        case .time: L("Time Capsule")
        case .letter: L("Future Letter")
        case .prediction: L("Prediction")
        case .when: L("Open When…")
        case .box: L("Memory Box")
        case .surprise: L("Surprise")
        }
    }
    var detail: String {
        switch self {
        case .time: L("Keep a moment for a date you choose.")
        case .letter: L("Send a letter to your future self.")
        case .prediction: L("Make a prediction and check it later.")
        case .when: L("Save a message for a mood or milestone.")
        case .box: L("Build a photo collection you can spin.")
        case .surprise: L("Draw a note or pass your phone to a friend.")
        }
    }
    var timed: Bool { self == .time || self == .letter || self == .prediction }
}

enum Finish: String, CaseIterable, Codable, Identifiable {
    case volt, royal, ice, emerald, candy, midnight, neon
    var id: Self { self }
    var title: String {
        switch self {
        case .volt: "Volt Classic"
        case .royal: "Royal Ruby"
        case .ice: "Cyber Pulse"
        case .emerald: "Emerald"
        case .candy: "Candy Glow"
        case .midnight: "Midnight"
        case .neon: "Neon Dreams"
        }
    }
    var tone: Color {
        switch self {
        case .volt: .purple
        case .royal: .red
        case .ice: .cyan
        case .emerald: .mint
        case .candy: .pink
        case .midnight: .indigo
        case .neon: .pink
        }
    }
    var frameAsset: String {
        switch self {
        case .volt: "Frame"
        case .royal: "FrameRoyal"
        case .ice: "FrameCyber"
        case .emerald: "FrameEmerald"
        case .candy: "FrameCandy"
        case .midnight: "FrameMidnight"
        case .neon: "FrameNeon"
        }
    }
    var reward: String {
        switch self {
        case .emerald: L("Open 5 vaults")
        case .candy: L("Seal your first vault")
        case .midnight: L("Seal 3 predictions")
        case .neon: L("slot.frame.goal")
        default: ""
        }
    }
}

enum Pack: String, CaseIterable, Codable, Identifiable {
    case classic, treasure, love, dream, neon
    var id: Self { self }
    var title: String {
        switch self {
        case .classic: L("Fruit")
        case .treasure: L("Treasure")
        case .love: L("Love")
        case .dream: L("Dreams")
        case .neon: "Neon Dreams"
        }
    }
    var icons: [Int] {
        switch self {
        case .classic: [0, 1, 2, 3, 4, 5]
        case .treasure: [6, 4, 5, 7, 9, 12]
        case .love: [8, 10, 13, 11, 7, 0]
        case .neon: [9, 6, 14, 7, 11, 5]
        case .dream: [14, 9, 15, 12, 8, 5]
        }
    }
}

struct Photo: Codable, Identifiable, Hashable {
    var id = UUID().uuidString
    var date = Date()
    var star = false
}

struct Reply: Codable, Identifiable {
    var id = UUID()
    var date = Date()
    var note: String
}

struct Vault: Codable, Identifiable {
    var id = UUID()
    var kind: Kind
    var name = ""
    var note = ""
    var mood = ""
    var prompt = ""
    var photos = [Photo]()
    var created = Date()
    var unlock = Date().plus(1)
    var opened: Date?
    var draft = true
    var demo = false
    var renamed: Bool?
    var favorite = false
    var pass = false
    var finish = Finish.volt
    var pack = Pack.classic
    var code = [0, 5, 1]
    var hints = ["", "", ""]
    var replies = [Reply]()
    var verdict: Int?
    var recipient = ""
    var draw: Int?
    var sealGem: Int?
    var starBurst: Bool?
    var neonInk: Bool?
    var cityLights: Bool?
    var isOpen: Bool { opened != nil }
    var locked: Bool { !draft && !isOpen && kind.timed && unlock > Date() }
    var ready: Bool { !draft && !isOpen && !locked }
    var title: String { name.isEmpty ? kind.title : name }
    var lines: [String] { note.split(separator: "\n").map(String.init) }
    var status: String {
        if draft { return L("Draft") }
        if let opened { return L("Opened · ") + opened.formatted(date: .abbreviated, time: .omitted) }
        if !locked { return L("Ready to open") }
        let remain = max(1, Int(ceil(unlock.timeIntervalSinceNow / 60)))
        let count =
            remain < 60
            ? "\(remain) min" : remain < 1440 ? "\(remain/60) h" : "\(Int(ceil(Double(remain)/1440))) d"
        return L("Opens in ") + count
    }
    var icon: String { draft ? "pencil" : isOpen ? "lock.open.fill" : locked ? "lock.fill" : "bolt.fill" }
    var hasContent: Bool { !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !photos.isEmpty }
}

struct Library: Codable {
    var version = 1
    var slot: SlotGame?
    var game: SlotGame { slot ?? SlotGame() }
    var packs: [Pack] { Pack.allCases.filter { $0 != .neon || game.gifts.count >= 13 } }
    var vaults: [Vault] = []
    var sealed = 0
    var opened = 0
    var predictions = 0
    var onboarded = false
    var finish = Finish.volt
    var pack = Pack.classic
    var haptics = true
    var reminders = false
    var advance = false
    func earned(_ style: Finish) -> Bool {
        switch style {
        case .emerald: opened >= 5
        case .candy: sealed >= 1
        case .midnight: predictions >= 3
        case .neon: game.gifts.count >= 15
        default: true
        }
    }
    mutating func localizeExamples() {
        let samples = Library.examples().vaults
        for i in vaults.indices where vaults[i].demo {
            guard let original = samples.first(where: { $0.kind == vaults[i].kind }) else { continue }
            if vaults[i].renamed != true { vaults[i].name = original.name }
            vaults[i].note = original.note
            vaults[i].hints = original.hints
        }
    }
    static func examples() -> Library {
        var box = Vault(
            kind: .box, name: L("Summer memories"), note: L("Salt air, cold lemonade and no plans until sunset."),
            created: Date().plus(-35), opened: Date().plus(-1), draft: false, demo: true, finish: .ice,
            code: [3, 0, 2])
        box.photos = (0..<4).map { Photo(id: "demo\($0)", date: Date().plus(-35 + $0)) }
        box.photos[0].date = Calendar.current.date(byAdding: .year, value: -1, to: Date()) ?? box.created
        let letter = Vault(
            kind: .letter, name: L("Dear future me"),
            note: L("Do you still walk home the long way to see the sunset? Take a picture of the sky today."),
            created: Date().plus(-30), unlock: Date().plus(-1), draft: false, demo: true, code: [5, 5, 5],
            hints: [L("Lightning"), L("Lightning"), ""])
        let trip = Vault(
            kind: .prediction, name: L("The next adventure"),
            note: L("This time next month I'll have my first train ticket to the mountains."),
            created: Date().plus(-16), unlock: Date().plus(14), draft: false, demo: true, finish: .royal,
            pack: .treasure, code: [6, 7, 9])
        return Library(vaults: [letter, trip, box])
    }
}

enum Route: Hashable {
    case detail(UUID)
    case play(PlayMode)
    case settings, types, slot
}

final class Store: ObservableObject {
    @Published private(set) var data = Library()
    @Published var path: [Route] = []
    @Published var tab = 0
    @Published var editor: Vault?
    @Published var issue: String?
    @Published var selected: UUID?
    @Published var clock = Date()
    private(set) var blocked = false
    private let root = URL.applicationSupportDirectory.appending(path: "VoltVault", directoryHint: .isDirectory)
    private var file: URL { root.appending(path: "Vaults.json") }
    private var alertsTask: Task<Void, Never>?
    var all: [Vault] { data.vaults }
    var visible: [Vault] { all.filter { !$0.draft } }
    var memories: [Photo] {
        var byID = [String: Photo]()
        for p in all.filter(\.isOpen).flatMap(\.photos) {
            if byID[p.id] == nil || p.star { byID[p.id] = p }
        }
        return byID.values.sorted { $0.date > $1.date }
    }
    func get(_ id: UUID) -> Vault? { all.first { $0.id == id } }

    init() {
        do {
            try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
            if FileManager.default.fileExists(atPath: file.path) {
                let decoded = try JSONDecoder().decode(Library.self, from: Data(contentsOf: file))
                guard decoded.version == 1, decoded.slot?.valid != false,
                    Set(decoded.vaults.map(\.id)).count == decoded.vaults.count,
                    decoded.vaults.allSatisfy({ v in
                        v.code.count == 3 && v.hints.count == 3 && Set(v.code).isSubset(of: v.pack.icons)
                            && v.photos.allSatisfy {
                                UUID(uuidString: $0.id) != nil
                                    || ["demo0", "demo1", "demo2", "demo3"].contains($0.id)
                            }
                    })
                else { throw CocoaError(.fileReadCorruptFile) }
                data = decoded
                data.localizeExamples()
                let kept = Set(all.flatMap(\.photos).map(\.id))
                for url in try FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)
                where url.pathExtension == "jpg" && !kept.contains(url.deletingPathExtension().lastPathComponent) {
                    try? FileManager.default.removeItem(at: url)
                }
            } else {
                _ = save(Library.examples())
            }
        } catch { blocked = true }
    }

    @discardableResult
    func save(_ next: Library, slotOnly: Bool = false) -> Bool {
        guard !blocked else { return false }
        do {
            try JSONEncoder().encode(next).write(to: file, options: .atomic)
            let obsolete = Set(data.vaults.flatMap(\.photos).map(\.id)).subtracting(
                next.vaults.flatMap(\.photos).map(\.id))
            data = next
            for id in obsolete where UUID(uuidString: id) != nil {
                try? FileManager.default.removeItem(at: root.appending(path: id + ".jpg"))
            }
            if !slotOnly { schedule() }
            return true
        } catch {
            if !slotOnly { issue = L("Couldn't save. Check free space and try again.") }
            return false
        }
    }
    @Published private(set) var slotRetry: SlotGame?
    @discardableResult
    func saveGame(_ game: SlotGame) -> Bool {
        var next = data
        next.slot = game
        let ok = save(next, slotOnly: true)
        slotRetry = ok ? nil : game
        return ok
    }
    func change(_ body: (inout Library) -> Void) {
        var next = data
        body(&next)
        save(next)
    }
    @discardableResult
    func put(_ v: Vault) -> Bool {
        let old = get(v.id)
        var next = data
        if !v.demo && !v.draft {
            if old?.draft != false {
                next.sealed += 1
                if v.kind == .prediction { next.predictions += 1 }
            }
            if v.isOpen && old?.isOpen != true { next.opened += 1 }
        }
        if let i = next.vaults.firstIndex(where: { $0.id == v.id }) {
            next.vaults[i] = v
        } else {
            next.vaults.insert(v, at: 0)
        }
        return save(next)
    }
    func create(_ kind: Kind, prompt: String = "", days: Int = 1) {
        editor = Vault(
            kind: kind, prompt: prompt, unlock: Date().plus(days), finish: data.finish, pack: data.pack,
            code: Array(data.pack.icons.shuffled().prefix(3)))
    }
    func show(_ v: Vault) {
        if v.draft { editor = v } else { path.append(.detail(v.id)) }
    }
    func tick(_ strong: Bool = false) {
        if data.haptics { UIImpactFeedbackGenerator(style: strong ? .medium : .light).impactOccurred() }
    }
    func failure(_ message: String) { issue = message }
    func notificationAccess() async {
        do {
            let ok = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert])
            change { $0.reminders = ok }
            if !ok { issue = L("Allow notifications in iPhone Settings to get reminders.") }
        } catch { issue = error.localizedDescription }
    }
    func schedule() {
        alertsTask?.cancel()
        alertsTask = Task {
            let center = UNUserNotificationCenter.current()
            let ids = await center.pendingNotificationRequests().map(\.identifier)
            guard !Task.isCancelled else { return }
            center.removePendingNotificationRequests(withIdentifiers: ids)
            guard data.reminders else { return }
            let requests = visible.filter { $0.locked && !$0.demo }.flatMap { v in
                (data.advance ? [1, 0] : [0]).map { (v.id, v.unlock.plus(-$0), $0) }
            }.filter { $0.1 > Date() }.sorted { $0.1 < $1.1 }
            for (id, time, offset) in requests.prefix(60) {
                guard !Task.isCancelled else { return }
                let content = UNMutableNotificationContent()
                content.title = "Volt Spin"
                content.body = offset == 0 ? L("Your vault is ready to open.") : L("A vault opens tomorrow.")
                content.userInfo = ["vault": id.uuidString]
                let trigger = UNTimeIntervalNotificationTrigger(
                    timeInterval: max(1, time.timeIntervalSinceNow), repeats: false)
                do {
                    try await center.add(
                        .init(identifier: id.uuidString + "-\(offset)", content: content, trigger: trigger))
                } catch {
                    if !Task.isCancelled { issue = error.localizedDescription }
                    break
                }
            }
        }
    }
    private let cache = NSCache<NSString, UIImage>()
    func photo(_ p: Photo, full: Bool = false) -> UIImage {
        if p.id.hasPrefix("demo"), let index = Int(p.id.suffix(1)), index < 4 { return Art.examples[index] }
        let key = p.id as NSString
        if !full, let image = cache.object(forKey: key) { return image }
        guard let image = UIImage(contentsOfFile: root.appending(path: p.id + ".jpg").path) else {
            return UIImage(systemName: "photo") ?? UIImage()
        }
        if full { return image }
        let small = image.preparingThumbnail(of: CGSize(width: 460, height: 460)) ?? image
        cache.countLimit = 36
        cache.setObject(small, forKey: key)
        return small
    }
    func add(_ image: UIImage) throws -> Photo {
        let p = Photo()
        let factor = min(1, 2048 / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * factor, height: image.size.height * factor)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let jpeg = UIGraphicsImageRenderer(size: size, format: format).jpegData(withCompressionQuality: 0.88) {
            _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        try jpeg.write(to: root.appending(path: p.id + ".jpg"), options: .atomic)
        return p
    }
    var storage: String {
        let bytes =
            (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: [.fileSizeKey]))?
            .reduce(0) {
                $0 + ((try? $1.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
            } ?? 0
        return ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
    }
}
