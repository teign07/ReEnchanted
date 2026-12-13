import SwiftUI
import Foundation
import OSLog
import Darwin.Mach
#if canImport(Security)
import Security
#endif
#if canImport(AVFoundation)
import AVFoundation
#endif
#if canImport(MediaPlayer)
import MediaPlayer
#endif
#if canImport(LocalAuthentication)
import LocalAuthentication
#endif
#if canImport(AudioToolbox)
import AudioToolbox
#endif
#if canImport(CoreHaptics)
import CoreHaptics
#endif
#if canImport(QuartzCore)
import QuartzCore
#endif
#if canImport(UIKit)
import UIKit
#endif
#if canImport(Photos)
import Photos
#endif
#if canImport(PhotosUI)
import PhotosUI
#endif
#if canImport(CoreLocation)
import CoreLocation
#endif
#if canImport(HealthKit)
import HealthKit
#endif
#if canImport(Vision)
import Vision
#endif
#if NATIVE_LOCAL_BRAIN && canImport(MLXLLM)
import MLXLLM
#endif
#if NATIVE_LOCAL_BRAIN && canImport(MLXVLM)
import MLXVLM
#endif
#if NATIVE_LOCAL_BRAIN && canImport(MLXLMCommon)
import MLXLMCommon
#endif
#if NATIVE_LOCAL_BRAIN && canImport(MLXLMTokenizers)
import MLXLMTokenizers
#endif
#if NATIVE_LOCAL_BRAIN && canImport(MLXLMHFAPI)
import MLXLMHFAPI
#endif
#if NATIVE_LOCAL_BRAIN && canImport(MLX)
import MLX
#endif

#if NATIVE_LOCAL_BRAIN && canImport(MLXLLM) && canImport(MLXVLM) && canImport(MLXLMCommon) && canImport(MLXLMTokenizers) && canImport(MLXLMHFAPI) && canImport(MLX)
let mlxRuntimeLinked = true
#else
let mlxRuntimeLinked = false
#endif

let appLog = Logger(subsystem: "app.reenchanted.book", category: "InsideCoverApp")

extension Notification.Name {
    static let bookAppLockAuthorized = Notification.Name("bookAppLockAuthorized")
    static let promptWhisperKept = Notification.Name("promptWhisperKept")
    static let promptWhisperOpenReceived = Notification.Name("promptWhisperOpenReceived")
    static let knockOpenReceived = Notification.Name("knockOpenReceived")
    static let greyKnockOpenReceived = Notification.Name("greyKnockOpenReceived")
}

/// A notification may wake the process before `ContentView` exists, or while
/// the Book is still behind its app lock. Persist the exact prompt snapshot and
/// let the first ready Book view consume it.
struct PromptWhisperOpenRequest: Codable, Equatable {
    var id: UUID
    var whisper: PromptWhisper
    var issuedAt: Date
}

/// A Where-Were-You Knock the reader tapped open instead of answering on the
/// lock screen. The app answers it on its own sheet, where the whole moment
/// can be captured the way a keep's is (docs/the-knock-plan.md).
struct KnockOpenRequest: Codable, Equatable, Identifiable {
    var id: String
    var scheduledAt: Date
    var cycle: Int
    var title: String
    var body: String
}

enum KnockOpenStore {
    static let requestKey = "knockOpenRequest"

    static func enqueue(_ request: KnockOpenRequest) {
        guard let data = try? JSONEncoder().encode(request) else { return }
        UserDefaults.standard.set(data, forKey: requestKey)
    }

    static func load() -> KnockOpenRequest? {
        guard let data = UserDefaults.standard.data(forKey: requestKey) else { return nil }
        return try? JSONDecoder().decode(KnockOpenRequest.self, from: data)
    }

    static func clear() {
        UserDefaults.standard.removeObject(forKey: requestKey)
    }
}

/// The Grey Knock (docs/the-knock-plan.md §4): the Curse threw for a Page and
/// took it, and the Book says so the next morning. One sentence from the lock
/// screen saves it; tapping opens the fading Page. The rescue window is the
/// Grey Page's own seventy-two hours.
enum GreyKnock {
    static let categoryIdentifier = "grey-knock"
    static let saveActionIdentifier = "grey-knock-save"
    static let identifierPrefix = "grey-knock-"
    static let openKey = "greyKnockOpenThreatID"

    #if canImport(UserNotifications)
    static var category: UNNotificationCategory {
        UNNotificationCategory(
            identifier: categoryIdentifier,
            actions: [
                UNTextInputNotificationAction(
                    identifier: saveActionIdentifier,
                    title: "Save it",
                    options: [],
                    textInputButtonTitle: "Keep",
                    textInputPlaceholder: "One sentence about this Page…"
                )
            ],
            intentIdentifiers: [],
            options: []
        )
    }

    /// Knocks the next morning at half past nine, while there's time.
    static func offer(_ threat: GreyPageThreat, now: Date = Date(), calendar: Calendar = .current) {
        let content = UNMutableNotificationContent()
        content.title = "IT'S GOING GREY"
        let throwLine = threat.curseRoll.map { "The Curse threw a \($0). " } ?? ""
        content.body = "\(throwLine)“\(threat.pageTitle)” is going grey. One sentence saves it."
        content.sound = BookSoundBank.notificationSound
        content.categoryIdentifier = categoryIdentifier
        content.userInfo = ["greyThreatID": threat.id]
        var morning = calendar.dateComponents([.year, .month, .day],
                                              from: calendar.date(byAdding: .day, value: 1, to: now) ?? now)
        morning.hour = 9
        morning.minute = 30
        let trigger = UNCalendarNotificationTrigger(dateMatching: morning, repeats: false)
        UNUserNotificationCenter.current().add(UNNotificationRequest(
            identifier: identifierPrefix + threat.id, content: content, trigger: trigger
        ))
    }

    static func cancel(threatID: String) {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [identifierPrefix + threatID])
        center.removeDeliveredNotifications(withIdentifiers: [identifierPrefix + threatID])
    }
    #else
    static func offer(_ threat: GreyPageThreat, now: Date = Date(), calendar: Calendar = .current) {}
    static func cancel(threatID: String) {}
    #endif
}

enum PromptWhisperOpenStore {
    static let requestKey = "promptWhisperOpenRequest"

    @discardableResult
    static func enqueue(_ whisper: PromptWhisper, now: Date = Date()) -> PromptWhisperOpenRequest? {
        let request = PromptWhisperOpenRequest(id: UUID(), whisper: whisper, issuedAt: now)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(request) else { return nil }
        UserDefaults.standard.set(data, forKey: requestKey)
        return request
    }

    static func load() -> PromptWhisperOpenRequest? {
        guard let data = UserDefaults.standard.data(forKey: requestKey) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(PromptWhisperOpenRequest.self, from: data)
    }

    static func clear(id: UUID? = nil) {
        if let id, load()?.id != id { return }
        UserDefaults.standard.removeObject(forKey: requestKey)
    }
}

#if canImport(LocalAuthentication)
@MainActor
final class BookAppLock: ObservableObject {
    @Published private(set) var isUnlocked = false
    @Published private(set) var isAuthenticating = false
    @Published private(set) var message = "I'm closed."

    @discardableResult
    func authenticate() async -> Bool {
        guard !isAuthenticating else { return false }
        isAuthenticating = true
        defer { isAuthenticating = false }

        let context = LAContext()
        context.localizedCancelTitle = "Leave closed"
        context.localizedFallbackTitle = "Use passcode"

        var error: NSError?
        let policy = LAPolicy.deviceOwnerAuthentication
        guard context.canEvaluatePolicy(policy, error: &error) else {
            message = error?.localizedDescription ?? "Set a device passcode to lock me."
            isUnlocked = false
            return false
        }

        do {
            let reason = "Open ReEnchanted and unlock your private Book."
            if try await context.evaluatePolicy(policy, localizedReason: reason) {
                isUnlocked = true
                message = "The cover opens."
                BookFeedback.play(.openPage)
                return true
            }
        } catch {
            isUnlocked = false
            message = "I stayed closed."
            BookFeedback.play(.dismissPage)
        }
        return false
    }

    func lock() {
        guard isUnlocked else { return }
        isUnlocked = false
        message = "I'm closed."
    }

    func acceptCurrentAuthorization() {
        isUnlocked = true
        message = "The cover opens."
    }
}
#endif

/// The microphone borrows the app's audio session. While a recording session is
/// active iOS silences system sounds and haptics, and anything that plays
/// afterwards is routed as if the phone were still listening. Dictation used to
/// switch to a record category and never switch back, so after one dictated
/// note the Book had no sound effects, no haptics and no music until it was
/// killed. Every borrower now gives the session back through here.
@MainActor
enum BookAudioSession {
    private static var borrowers = 0

    /// Call after configuring a recording category. Keeps haptics and system
    /// sounds alive while the microphone is open, so the Book still answers taps.
    static func borrowedForRecording(_ session: AVAudioSession) {
        borrowers += 1
        try? session.setAllowHapticsAndSystemSoundsDuringRecording(true)
    }

    /// Give the session back: stop listening, return to a category that plays
    /// and lets haptics through, and let other audio resume.
    static func restoreAfterRecording() {
        borrowers = max(0, borrowers - 1)
        guard borrowers == 0 else { return }
        reset()
    }

    /// Self-heal for a session left in a recording category with nobody
    /// recording, for example by an interrupted dictation. Cheap; safe to call
    /// whenever the app becomes active.
    static func healIfStuck() {
        guard borrowers == 0 else { return }
        let category = AVAudioSession.sharedInstance().category
        guard category == .record || category == .playAndRecord else { return }
        reset()
    }

    private static func reset() {
        let session = AVAudioSession.sharedInstance()
        try? session.setActive(false, options: .notifyOthersOnDeactivation)
        // Playback, not ambient: the radio sets this category itself when it
        // plays, and sound effects ride on system sounds either way.
        try? session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
    }
}

enum BookFeedback {
    enum HapticMode: String, CaseIterable, Identifiable {
        case full
        case gentle
        case off

        var id: String { rawValue }

        var title: String {
            switch self {
            case .full: return "Full"
            case .gentle: return "Gentle"
            case .off: return "Off"
            }
        }
    }

    enum BookJumpCue {
        case start
        case deeper
        case stabilize
        case returnHome
    }

    enum Cue {
        case tap
        case select
        case openPage
        case keepPage
        case dismissPage
        case undo
        case braidStart
        case braidComplete
        case sourceRefresh
        case error
        case knock
        case knockReply

        #if canImport(AudioToolbox)
        /// Generic iOS fallback if a bundled sound is ever missing.
        var systemSoundID: SystemSoundID {
            switch self {
            case .tap:
                return 1104
            case .select:
                return 1105
            case .openPage:
                return 1106
            case .keepPage:
                return 1113
            case .dismissPage:
                return 1107
            case .undo:
                return 1157
            case .braidStart:
                return 1114
            case .braidComplete:
                return 1117
            case .sourceRefresh:
                return 1108
            case .error:
                return 1053
            case .knock:
                return 1104
            case .knockReply:
                return 1105
            }
        }
        #endif
    }

    static func play(_ cue: Cue, sound: Bool = true, fill: Bool = false) {
        let playedComposedHaptic = BookHapticEngine.shared.play(cue)
        #if canImport(UIKit)
        if !playedComposedHaptic, hapticMode != .off {
            switch cue {
            case .tap:
                UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: 0.35)
            case .select:
                UISelectionFeedbackGenerator().selectionChanged()
            case .openPage, .sourceRefresh, .braidStart:
                UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: 0.55)
            case .keepPage, .braidComplete:
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            case .dismissPage, .undo:
                UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: 0.42)
            case .error:
                UINotificationFeedbackGenerator().notificationOccurred(.warning)
            case .knock:
                UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: 0.85)
            case .knockReply:
                let generator = UIImpactFeedbackGenerator(style: .soft)
                generator.impactOccurred(intensity: 0.7)
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                    generator.impactOccurred(intensity: 0.62)
                }
            }
        }
        #endif

        if sound { BookSoundBank.playCue(cue, fill: fill) }
    }

    /// A whisper-light haptic, plus a barely-there wooden 'thip' in Full sound
    /// mode, for press-down feedback on tap
    /// targets. Safe to fire on every button: the thip is a few milliseconds
    /// at whisper level, and lands on touch-down so it layers under (rather
    /// than collides with) the note a button plays on release. Respects the
    /// reader's haptic and sound settings independently.
    static func pressTick() {
        BookSoundBank.press()
        #if canImport(UIKit)
        guard hapticMode != .off else { return }
        let intensity = hapticMode == .gentle ? 0.18 : 0.3
        UIImpactFeedbackGenerator(style: .light).impactOccurred(intensity: intensity)
        #endif
    }

    /// A soft, silent give as the Pagewright lifts a loose finding or an
    /// already-placed mark. Distinct from a button tick: this should feel like
    /// paper leaving timber, not another control being pressed. Its voice is a small rising lute-and-
    /// pop figure, Full sound mode only.
    static func pagewrightLift() {
        BookSoundBank.pagewrightLift()
        #if canImport(UIKit)
        guard hapticMode != .off else { return }
        let intensity = hapticMode == .gentle ? 0.24 : 0.42
        UIImpactFeedbackGenerator(style: .soft).impactOccurred(intensity: intensity)
        #endif
    }

    /// The small, firmer landing when a Pagewright mark is set onto the paper. Four rotating variants,
    /// Full sound mode only, so repeated arranging is a little song and not a repeated click.
    static func pagewrightDrop() {
        BookSoundBank.pagewrightDrop()
        #if canImport(UIKit)
        guard hapticMode != .off else { return }
        let intensity = hapticMode == .gentle ? 0.34 : 0.56
        UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: intensity)
        #endif
    }

    /// The tactile edge of the dismiss threshold: a silent tick at the moment a
    /// drag crosses into (or back out of) the range where letting go would
    /// let the page pass. Its sound is a whisper-small wooden latch (Full sound mode only): the
    /// dismissal itself still owns the real sound. Engaging is firmer than releasing, so the reader can
    /// tell the two crossings apart by feel without watching the seal.
    static func sealTick(engaged: Bool) {
        BookSoundBank.sealTick(engaged: engaged)
        #if canImport(UIKit)
        guard hapticMode != .off else { return }
        let gentle = hapticMode == .gentle
        let intensity = engaged ? (gentle ? 0.34 : 0.55) : (gentle ? 0.16 : 0.26)
        UIImpactFeedbackGenerator(style: engaged ? .rigid : .soft)
            .impactOccurred(intensity: intensity)
        #endif
    }

    /// The quill's own tick, under the reader's fingers as they write. iOS keyboard
    /// haptics are off by default, so a page the reader is filling with their own
    /// words otherwise feels like nothing at all. Silent: the keyboard already has
    /// a voice, and shaped like handwriting rather than a buzz: letters are barely
    /// there, a space is the small lift between words, a full stop lands.
    ///
    /// Only hand-typed single characters and single deletions tick. Pastes,
    /// dictation, and the sentence builder's own insertions are left alone: they
    /// aren't handwriting, and they already carry their own cues.
    static func inkTick(from old: String, to new: String) {
        if new.utf8.count - old.utf8.count == 1, new.last != old.last,
           let typed = new.last, ".!?…".contains(typed) {
            BookSoundBank.inkSentence()
        }
        #if canImport(UIKit)
        let mode = hapticMode
        guard mode != .off else { return }

        // utf8.count is O(1) on native strings; this runs on every keystroke of
        // a page that may be thousands of characters long.
        let growth = new.utf8.count - old.utf8.count
        guard growth != 0 else { return }

        if growth < 0 {
            guard growth >= -4 else { return }
            inkStroke(style: .soft, intensity: mode == .gentle ? 0.09 : 0.15)
            return
        }

        guard growth <= 4 else { return }

        // The inserted character is only knowable cheaply when it landed at the
        // end. Mid-sentence edits fall back to the plain letter tick.
        let typed: Character? = (new.last != old.last) ? new.last : nil
        switch typed {
        case "\n":
            inkStroke(style: .rigid, intensity: mode == .gentle ? 0.22 : 0.36)
        case ".", "!", "?", "…":
            inkStroke(style: .rigid, intensity: mode == .gentle ? 0.2 : 0.32)
        case " ":
            inkStroke(style: .soft, intensity: mode == .gentle ? 0.14 : 0.22)
        default:
            // Gentle keeps only the joints of the sentence: the letters
            // between them stay quiet.
            guard mode != .gentle else { return }
            inkStroke(style: .light, intensity: 0.14)
        }
        #endif
    }

    #if canImport(UIKit)
    /// Held-down keys and very fast typing become a cadence, not a rattle.
    private static let inkMinimumInterval: TimeInterval = 0.03
    private static var lastInkTickAt: TimeInterval = 0
    private static var inkGenerators: [UIImpactFeedbackGenerator.FeedbackStyle: UIImpactFeedbackGenerator] = [:]

    private static func inkStroke(style: UIImpactFeedbackGenerator.FeedbackStyle, intensity: CGFloat) {
        let now = CACurrentMediaTime()
        guard now - lastInkTickAt >= inkMinimumInterval else { return }
        lastInkTickAt = now

        let generator: UIImpactFeedbackGenerator
        if let cached = inkGenerators[style] {
            generator = cached
        } else {
            generator = UIImpactFeedbackGenerator(style: style)
            inkGenerators[style] = generator
        }
        generator.impactOccurred(intensity: intensity)
        // Keep the engine warm for the rest of the typing run.
        generator.prepare()
    }
    #endif

    static var hapticMode: HapticMode {
        get { HapticMode(rawValue: UserDefaults.standard.string(forKey: "bookHapticMode") ?? "full") ?? .full }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: "bookHapticMode")
            BookHapticEngine.shared.modeDidChange()
        }
    }

    static func beliefTransferred(amount: Int, recipientGlow: Int) {
        BookSoundBank.beliefTransferred(amount: amount)
        BookHapticEngine.shared.playBeliefTransfer(amount: amount, recipientGlow: recipientGlow)
    }

    static func bookJump(_ cue: BookJumpCue) {
        BookSoundBank.bookJump(cue)
        BookHapticEngine.shared.playBookJump(cue)
    }

    static func faeArrival(kind: String, court: String? = nil) {
        BookSoundBank.faeArrival(kind: kind, court: court)
        BookHapticEngine.shared.playFaeArrival(kind: kind, court: court)
    }

    static func constellationDiscovered(nodes: Int) {
        BookSoundBank.constellation(nodes: nodes)
        BookHapticEngine.shared.playConstellation(nodes: nodes)
    }

    static func chapterBinding() {
        BookHapticEngine.shared.playChapterBinding()
    }

    static func chapterBindingReveal() {
        BookHapticEngine.shared.playChapterBinding()
        BookSoundBank.playCue(.braidStart, fill: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
            BookSoundBank.playCue(.sourceRefresh)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.42) {
            BookSoundBank.playCue(.braidComplete, fill: true)
        }
    }

    static func chapterBindingAccepted() {
        BookHapticEngine.shared.playChapterBinding()
        BookSoundBank.playCue(.braidComplete, fill: true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            // the second beat of the flourish; not a page keep, so it must not advance the day's count
            BookSoundBank.play(.keep, variant: 2)
        }
    }

    /// The Monthly Binding's own ceremonial haptic: distinct from every page
    /// and braid cue, reserved for the month being sewn between covers.
    static func monthBound() {
        BookSoundBank.monthBound()
        BookHapticEngine.shared.playMonthBound()
    }

    /// The print-ready export's ceremonial haptic: the foil-stamp press,
    /// reserved for a month set for a physical printer.
    static func pressReady() {
        BookSoundBank.pressReady()
        BookHapticEngine.shared.playPressReady()
    }

    static func pageRising(rarity: Int) {
        BookSoundBank.pageRising(rarity: rarity)
        BookHapticEngine.shared.playPageRise(rarity: rarity)
    }

    static func nothingPressure(_ level: Int) {
        BookSoundBank.nothingPressure(level)
        BookHapticEngine.shared.playNothing(level: level)
    }

    static func radioLocked() {
        BookSoundBank.radioLocked()
        BookHapticEngine.shared.playRadioLock()
    }
}

extension View {
    /// Gives a writing surface the quill's tick: a silent, whisper-light haptic
    /// under each character the reader types. Attach it to any field the reader
    /// writes *into the Book* with, not to search boxes, addresses, or keys,
    /// which are errands rather than writing.
    @MainActor
    func inkFeedback(text: String) -> some View {
        onChange(of: text) { old, new in
            BookFeedback.inkTick(from: old, to: new)
            // This seam covers folio, plain Pages, replies and first writing.
            // Loading/restoring text with no active editor is silent.
            if PippaWordFinds.addedExclamation(before: old, after: new),
               UIApplication.shared.reenchantedHasFocusedTextInput() {
                BookPixieSummons.shared.readerWroteAnExclamation()
            }
        }
    }
}

struct LivingInkBurst: View {
    enum Mood {
        case kept
        case sentence
        case belief

        var palette: [Color] {
            switch self {
            case .kept:
                return [BookPalette.lampGold, BookPalette.teal, BookPalette.violet, BookPalette.paper]
            case .sentence:
                return [BookPalette.teal, BookPalette.lampGold, BookPalette.gold]
            case .belief:
                return [BookPalette.lampGold, BookPalette.gold, BookPalette.teal]
            }
        }

        var drift: CGSize {
            switch self {
            case .kept: return CGSize(width: 22, height: -56)
            case .sentence: return CGSize(width: 0, height: -42)
            case .belief: return CGSize(width: 0, height: -24)
            }
        }
    }

    let trigger: Int
    var text: String
    var mood: Mood = .kept
    var intensity: Double = 1
    var isPaused = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var particles: [LivingInkParticle] = []
    @State private var startedAt = Date.distantPast
    @State private var isActive = false
    /// A burst that arrived while motion was paused, waiting for the pause to
    /// lift. Without this the reply to a keep is simply lost whenever the Book
    /// happens to be busy at that moment.
    @State private var pendingTrigger: Int?

    private var duration: TimeInterval {
        reduceMotion ? 0.42 : 1.35
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !isActive || isPaused)) { timeline in
            Canvas { context, size in
                draw(context: &context, size: size, now: timeline.date)
            }
        }
        .allowsHitTesting(false)
        .opacity(isActive && !isPaused ? 1 : 0)
        .onAppear {
            if trigger > 0 { restart() }
        }
        .onChange(of: trigger) { _, newValue in
            guard newValue > 0 else { return }
            restart()
        }
        .onChange(of: isPaused) { _, paused in
            guard !paused, let pending = pendingTrigger, pending > 0 else { return }
            pendingTrigger = nil
            restart()
        }
    }

    private func restart() {
        guard !isPaused else {
            // A burst is the answer to something the reader just did. Dropping
            // it because a generation was running drops the reply, so it waits
            // for the pause to lift instead of being thrown away.
            pendingTrigger = trigger
            return
        }
        pendingTrigger = nil
        particles = LivingInkParticle.make(
            seed: UInt64(max(trigger, 1)),
            text: text,
            mood: mood,
            intensity: intensity
        )
        startedAt = Date()
        isActive = true
        DispatchQueue.main.asyncAfter(deadline: .now() + duration + 0.08) {
            guard Date().timeIntervalSince(startedAt) >= duration else { return }
            isActive = false
        }
    }

    private func draw(context: inout GraphicsContext, size: CGSize, now: Date) {
        guard isActive, size.width > 0, size.height > 0 else { return }
        let elapsed = max(0, now.timeIntervalSince(startedAt))
        let progress = min(1, elapsed / duration)
        let eased = 1 - pow(1 - progress, 3)
        let fade = reduceMotion ? sin(progress * .pi) : max(0, 1 - progress)
        let center = CGPoint(x: size.width * 0.5, y: size.height * 0.54)

        for particle in particles {
            let delay = reduceMotion ? 0 : particle.delay
            let local = min(1, max(0, (elapsed - delay) / max(0.1, duration - delay)))
            guard local > 0 else { continue }
            let localEase = 1 - pow(1 - local, 3)
            let alpha = particle.alpha * max(0, 1 - local) * fade
            guard alpha > 0.01 else { continue }

            let spread = reduceMotion ? 0.18 : 1
            let x = center.x + particle.start.width + (particle.velocity.width + mood.drift.width) * localEase * spread
            let y = center.y + particle.start.height + (particle.velocity.height + mood.drift.height) * localEase * spread
            let scale = CGFloat(reduceMotion ? 0.82 : 0.78 + 0.28 * sin(local * .pi))
            let color = particle.color.opacity(alpha)

            context.drawLayer { layer in
                layer.addFilter(.shadow(color: particle.color.opacity(alpha * 0.55), radius: 5 * (1 - local)))
                layer.translateBy(x: x, y: y)
                layer.rotate(by: .radians(particle.rotation + particle.spin * eased))
                let resolved = Text(String(particle.glyph))
                    .font(.system(size: particle.size * scale, weight: .bold, design: .serif))
                    .foregroundStyle(color)
                layer.draw(resolved, at: .zero, anchor: .center)
            }

            if particle.isSpark {
                let sparkRect = CGRect(x: x - 1.2, y: y - 1.2, width: 2.4, height: 2.4)
                context.fill(Path(ellipseIn: sparkRect), with: .color(color))
            }
        }
    }
}

private struct LivingInkParticle: Identifiable {
    var id: Int
    var glyph: Character
    var color: Color
    var start: CGSize
    var velocity: CGSize
    var size: CGFloat
    var alpha: Double
    var rotation: Double
    var spin: Double
    var delay: TimeInterval
    var isSpark: Bool

    static func make(seed: UInt64, text: String, mood: LivingInkBurst.Mood, intensity: Double) -> [LivingInkParticle] {
        var rng = LivingInkRandom(seed: seed &+ UInt64(text.count * 97))
        let cleaned = text.uppercased().filter { $0.isLetter || $0.isNumber }
        let source = cleaned.isEmpty ? "KEPT" : String(cleaned.prefix(18))
        let glyphs = Array(source)
        let count = max(7, min(22, Int(Double(glyphs.count + 7) * max(0.72, min(1.2, intensity)))))
        let colors = mood.palette

        return (0..<count).map { index in
            let fallbackGlyphs = Array("*+.")
            let glyph = index < glyphs.count ? glyphs[index] : fallbackGlyphs[rng.int(in: 0..<fallbackGlyphs.count)]
            let angle = rng.double(in: 0..<(Double.pi * 2))
            let radius = rng.double(in: 4...30)
            let speed = rng.double(in: 26...84) * max(0.74, min(1.18, intensity))
            return LivingInkParticle(
                id: index,
                glyph: glyph,
                color: colors[index % colors.count],
                start: CGSize(width: cos(angle) * radius, height: sin(angle) * radius * 0.72),
                velocity: CGSize(width: cos(angle) * speed, height: sin(angle) * speed),
                size: CGFloat(rng.double(in: 8...16)),
                alpha: rng.double(in: 0.34...0.72),
                rotation: rng.double(in: -0.35...0.35),
                spin: rng.double(in: -0.9...0.9),
                delay: rng.double(in: 0...0.16),
                isSpark: index >= glyphs.count || rng.double(in: 0...1) > 0.68
            )
        }
    }
}

private struct LivingInkRandom {
    private var state: UInt64

    init(seed: UInt64) {
        self.state = seed == 0 ? 0x9E3779B97F4A7C15 : seed
    }

    mutating func next() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return state
    }

    mutating func double(in range: ClosedRange<Double>) -> Double {
        let unit = Double(next() >> 11) / Double(1 << 53)
        return range.lowerBound + (range.upperBound - range.lowerBound) * unit
    }

    mutating func double(in range: Range<Double>) -> Double {
        let unit = Double(next() >> 11) / Double(1 << 53)
        return range.lowerBound + (range.upperBound - range.lowerBound) * unit
    }

    mutating func int(in range: Range<Int>) -> Int {
        range.lowerBound + Int(next() % UInt64(range.upperBound - range.lowerBound))
    }
}

private final class BookHapticEngine {
    static let shared = BookHapticEngine()

    #if canImport(CoreHaptics)
    private var engine: CHHapticEngine?
    private var lastPlayedAt: [String: Date] = [:]
    #endif

    private init() {
        prepare()
    }

    func modeDidChange() {
        if BookFeedback.hapticMode == .off {
            #if canImport(CoreHaptics)
            engine?.stop(completionHandler: nil)
            #endif
        } else {
            prepare()
        }
    }

    func play(_ cue: BookFeedback.Cue) -> Bool {
        switch cue {
        case .tap: return pattern("tap", [beat(0, 0.22, 0.55)])
        case .select: return pattern("select", [beat(0, 0.28, 0.72)])
        case .openPage: return pattern("open-page", [beat(0, 0.20, 0.18), beat(0.075, 0.28, 0.38), beat(0.16, 0.34, 0.62)])
        case .keepPage: return pattern("keep-page", [beat(0, 0.34, 0.74), beat(0.11, 0.22, 0.30), beat(0.25, 0.48, 0.42)])
        case .dismissPage: return pattern("dismiss-page", [beat(0, 0.30, 0.72), beat(0.10, 0.16, 0.28)])
        case .undo: return pattern("undo", [beat(0, 0.30, 0.68), beat(0.13, 0.22, 0.42)])
        case .braidStart: return pattern("braid-start", [beat(0, 0.14, 0.18), beat(0.08, 0.18, 0.28), beat(0.17, 0.23, 0.42)])
        case .braidComplete: return pattern("braid-complete", [beat(0, 0.22, 0.30), beat(0.10, 0.35, 0.52), beat(0.22, 0.48, 0.72)])
        case .sourceRefresh: return pattern("source-refresh", [beat(0, 0.18, 0.28), beat(0.09, 0.24, 0.48)])
        case .error: return pattern("error", [beat(0, 0.60, 0.90), beat(0.16, 0.42, 0.82)])
        case .knock: return pattern("knock", [beat(0, 0.72, 0.94)])
        case .knockReply: return pattern("knock-reply", [beat(0, 0.48, 0.60), beat(0.22, 0.42, 0.52)])
        }
    }

    func playBeliefTransfer(amount: Int, recipientGlow: Int) {
        let count = max(1, min(5, amount))
        var events = (0..<count).map { index in
            beat(Double(index) * 0.075, 0.20 + Double(index) * 0.05, 0.35 + Double(index) * 0.08)
        }
        events.append(beat(Double(count) * 0.075 + 0.12, min(0.78, 0.38 + Double(recipientGlow) / 220), 0.34))
        _ = pattern("belief-transfer", events, minimumInterval: 0.12)
    }

    func playBookJump(_ cue: BookFeedback.BookJumpCue) {
        let events: [HapticBeat]
        switch cue {
        case .start:
            events = [beat(0, 0.12, 0.18), beat(0.06, 0.18, 0.30), beat(0.12, 0.28, 0.45), beat(0.19, 0.44, 0.64), beat(0.31, 0.88, 0.92)]
        case .deeper:
            events = [beat(0, 0.82, 0.16), beat(0.16, 0.48, 0.30)]
        case .stabilize:
            events = [beat(0, 0.12, 0.82), beat(0.12, 0.16, 0.66), beat(0.24, 0.24, 0.48), beat(0.39, 0.42, 0.30)]
        case .returnHome:
            events = [beat(0, 0.62, 0.48), beat(0.10, 0.42, 0.40), beat(0.20, 0.28, 0.32), beat(0.34, 0.20, 0.22), beat(0.52, 0.50, 0.38)]
        }
        _ = pattern("book-jump-\(cue)", events, minimumInterval: 0.25)
    }

    func playFaeArrival(kind: String, court: String?) {
        let key = kind.lowercased()
        let events: [HapticBeat]
        if key.contains("pixie") {
            events = [beat(0, 0.15, 0.82), beat(0.045, 0.12, 0.74), beat(0.14, 0.18, 0.88), beat(0.20, 0.10, 0.68)]
        } else if key.contains("goblin") {
            events = [beat(0, 0.62, 0.82), beat(0.09, 0.40, 0.70), beat(0.17, 0.54, 0.76)]
        } else if key.contains("sprite") {
            events = [beat(0, 0.12, 0.20), beat(0.07, 0.18, 0.36), beat(0.15, 0.25, 0.54), beat(0.25, 0.34, 0.72)]
        } else if key.contains("salamander") {
            events = [beat(0, 0.18, 0.22), beat(0.07, 0.27, 0.36), beat(0.14, 0.39, 0.50), beat(0.22, 0.52, 0.66)]
        } else if key.contains("dwarf") {
            events = [beat(0, 0.76, 0.36), beat(0.28, 0.82, 0.30)]
        } else if court?.lowercased().contains("unseelie") == true {
            events = [beat(0, 0.46, 0.50), beat(0.13, 0.34, 0.38), beat(0.41, 0.58, 0.62)]
        } else {
            events = [beat(0, 0.38, 0.38), beat(0.13, 0.48, 0.48), beat(0.26, 0.38, 0.38)]
        }
        _ = pattern("fae-\(key)", events, minimumInterval: 0.5)
    }

    func playConstellation(nodes: Int) {
        let count = max(2, min(nodes, 7))
        var events = (0..<count).map { beat(Double($0) * 0.07, 0.16, 0.78) }
        events.append(beat(Double(count) * 0.07 + 0.10, 0.52, 0.30))
        _ = pattern("constellation", events, minimumInterval: 1)
    }

    func playChapterBinding() {
        _ = pattern("chapter-binding", [beat(0, 0.18, 0.18), beat(0.10, 0.24, 0.26), beat(0.21, 0.32, 0.38), beat(0.34, 0.44, 0.52), beat(0.52, 0.92, 0.82)], minimumInterval: 2)
    }

    /// The print-ready export: the month set for a physical press. A heavy
    /// approach, the foil stamp landing hard and sharp, a release, a confirming
    /// second stamp, then a metallic settle. Weightier than the sewn cue: this
    /// one is about atoms, not pages.
    func playPressReady() {
        _ = pattern(
            "press-ready",
            [
                beat(0.00, 0.55, 0.30),
                beat(0.18, 1.00, 0.95),
                beat(0.31, 0.40, 0.60),
                beat(0.50, 0.86, 0.90),
                beat(0.66, 0.30, 0.52)
            ],
            minimumInterval: 2
        )
    }

    /// The Monthly Binding: the biggest recurring peak. Four quick rising
    /// stitches (the signatures being sewn), a soft low settle (the covers
    /// closing), then a firm, sharp press (the gilt wax seal). Deliberately
    /// grander and longer than any single-page cue.
    func playMonthBound() {
        _ = pattern(
            "month-bound",
            [
                beat(0.00, 0.14, 0.32),
                beat(0.10, 0.17, 0.36),
                beat(0.20, 0.20, 0.40),
                beat(0.30, 0.24, 0.44),
                beat(0.46, 0.44, 0.22),
                beat(0.68, 0.72, 0.20),
                beat(0.94, 1.00, 0.94)
            ],
            minimumInterval: 2
        )
    }

    func playPageRise(rarity: Int) {
        var events = [beat(0, 0.10, 0.18), beat(0.06, 0.14, 0.28), beat(0.13, 0.20, 0.42)]
        if rarity >= 80 { events.append(beat(0.34, 0.58, 0.66)) }
        _ = pattern("page-rise", events, minimumInterval: 0.8)
    }

    func playNothing(level: Int) {
        let pressure = max(1, min(level, 4))
        var events = [beat(0, 0.36, 0.92)]
        if pressure >= 2 { events.append(beat(0.19, 0.26, 0.84)) }
        if pressure >= 4 { events.append(beat(0.58, 0.12, 0.76)) }
        _ = pattern("nothing", events, minimumInterval: 1)
    }

    func playRadioLock() {
        _ = pattern("radio-lock", [beat(0, 0.12, 0.82), beat(0.05, 0.14, 0.78), beat(0.11, 0.18, 0.70), beat(0.22, 0.62, 0.42)], minimumInterval: 0.35)
    }

    private struct HapticBeat {
        var time: TimeInterval
        var intensity: Double
        var sharpness: Double
    }

    private func beat(_ time: TimeInterval, _ intensity: Double, _ sharpness: Double) -> HapticBeat {
        HapticBeat(time: time, intensity: intensity, sharpness: sharpness)
    }

    private func prepare() {
        #if canImport(CoreHaptics)
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics, engine == nil else { return }
        do {
            let engine = try CHHapticEngine()
            engine.playsHapticsOnly = true
            engine.isAutoShutdownEnabled = true
            engine.stoppedHandler = { [weak self] _ in self?.engine = nil }
            engine.resetHandler = { [weak self] in
                self?.engine = nil
                self?.prepare()
            }
            try engine.start()
            self.engine = engine
        } catch {
            engine = nil
        }
        #endif
    }

    @discardableResult
    private func pattern(_ key: String, _ beats: [HapticBeat], minimumInterval: TimeInterval = 0.04) -> Bool {
        #if canImport(CoreHaptics)
        let mode = BookFeedback.hapticMode
        guard mode != .off, CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return false }
        let now = Date()
        if let last = lastPlayedAt[key], now.timeIntervalSince(last) < minimumInterval { return true }
        lastPlayedAt[key] = now
        prepare()
        guard let engine else { return false }
        let scale = mode == .gentle ? 0.48 : 1.0
        let selected = mode == .gentle && beats.count > 3
            ? beats.enumerated().filter { $0.offset.isMultiple(of: 2) }.map(\.element)
            : beats
        let events = selected.map { item in
            CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: Float(min(1, item.intensity * scale))),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: Float(min(1, item.sharpness)))
                ],
                relativeTime: item.time
            )
        }
        do {
            let player = try engine.makePlayer(with: CHHapticPattern(events: events, parameters: []))
            try player.start(atTime: CHHapticTimeImmediate)
            return true
        } catch {
            self.engine = nil
            return false
        }
        #else
        return false
        #endif
    }
}

#if canImport(AVFoundation)
/// The Overhead station: the sky playing the Book's own instruments, live.
/// Real lute takes (scripts/render_overhead_bank.py), electronic pops and a
/// round sub, wind sung through tuned bands, thunder on the leaf's own strike
/// clock. Each sky is a small composer ported from
/// scripts/weather_station_prototype.py; they run on the audio thread, so
/// nothing here allocates once the bank is loaded.
final class RadioSkyVoice: @unchecked Sendable {
    // MARK: Bank (written once on the main actor before the node is attached)

    private struct Sound { var data: UnsafeMutablePointer<Int16>?; var count: Int }
    private static let luteDegrees = -2...10
    private static let takes = 2
    private static let popDegrees = [3, 5, 7, 8]
    private static let soundCapacity = 48
    private let sounds = UnsafeMutablePointer<Sound>.allocate(capacity: soundCapacity)
    private var soundScale: Float = 1
    private(set) var isLoaded = false
    private var popBase = 0, popFallBase = 0, creakBase = 0, creakCount = 0

    // MARK: Control (main writes, render reads)

    private enum C: Int { case gain, family, amount, night, wind, count }
    private let control = UnsafeMutablePointer<Double>.allocate(capacity: C.count.rawValue)

    // MARK: Render state (audio thread only)

    private struct Voice {
        var kind: Int8 = 0          // 0 off, 1 sample, 2 sub, 3 thump
        var sound = 0
        var reverse = false
        var delay = 0
        var pos = 0
        var length = 0
        var gain: Float = 0
        var left: Float = 0
        var right: Float = 0
        var lpA: Float = 0          // 0 = no extra lowpass
        var lp1: Float = 0
        var lp2: Float = 0
        var freq: Double = 0
        var phase: Double = 0
        var attack: Double = 0.006
        var tau: Double = 1
        var crash: Float = 0
        var crash2: Float = 0
        var rumble: Float = 0
    }
    private static let voiceCapacity = 72
    private let voices = UnsafeMutablePointer<Voice>.allocate(capacity: voiceCapacity)
    private static let mixCapacity = 16_384
    private let mixL = UnsafeMutablePointer<Float>.allocate(capacity: mixCapacity)
    private let mixR = UnsafeMutablePointer<Float>.allocate(capacity: mixCapacity)

    private var lcg: UInt64 = 0x2545_F491_4F6C_DD1D
    private var clock = 0                    // frames since the voice began
    private var family = -1
    private var nextStep = 0
    private var stepIndex = 0
    private var cur = 5
    private var lastNoteAt = -1_000_000
    private var lastDegree = 5
    private var nextDrop = 0
    private var nextPedal = 0
    private var phrase = (0, 2, 3, 5, 0)
    private var rep = 0
    private var gain: Double = 0
    private var gust: Double = 0.3, gustTarget: Double = 0.3, gustAt = 0
    private var windLevel: Double = 0
    private var w1 = (low: 0.0, band: 0.0), w2 = (low: 0.0, band: 0.0), w3 = (low: 0.0, band: 0.0)
    private var air1 = 0.0, air2 = 0.0, windOut1 = 0.0, windOut2 = 0.0
    private var windPower = (1.0, 1.0, 1.0, 1.0)
    private var master1 = (l: Float(0), r: Float(0)), master2 = (l: Float(0), r: Float(0))
    private var lastFlash = 0.0
    private var carrier = 0.0

    init() {
        sounds.initialize(repeating: Sound(data: nil, count: 0), count: Self.soundCapacity)
        control.initialize(repeating: 0, count: C.count.rawValue)
        control[C.family.rawValue] = -1
        voices.initialize(repeating: Voice(), count: Self.voiceCapacity)
        mixL.initialize(repeating: 0, count: Self.mixCapacity)
        mixR.initialize(repeating: 0, count: Self.mixCapacity)
    }

    deinit {
        for index in 0..<Self.soundCapacity { sounds[index].data?.deallocate() }
        sounds.deallocate()
        control.deallocate()
        voices.deallocate()
        mixL.deallocate()
        mixR.deallocate()
    }

    // MARK: Main actor

    /// Decode the bundled notes. Once; about 6 MB as 16-bit samples.
    @discardableResult
    func loadBankIfNeeded(bundle: Bundle = .main) -> Bool {
        guard !isLoaded else { return true }
        let folder = "RadioAudio/Overhead"
        guard let manifestURL = bundle.url(forResource: "manifest", withExtension: "json", subdirectory: folder),
              let data = try? Data(contentsOf: manifestURL),
              let manifest = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let scale = manifest["gain"] as? Double else { return false }
        var names: [String] = []
        for degree in Self.luteDegrees {
            for take in 0..<Self.takes { names.append(String(format: "lute_%02d_%d", degree + 2, take)) }
        }
        popBase = names.count
        names += Self.popDegrees.map { "pop_\($0)" }
        popFallBase = names.count
        names += Self.popDegrees.map { "popfall_\($0)" }
        creakBase = names.count
        let creaks = (manifest["creaks"] as? Int) ?? 0
        names += (0..<creaks).map { "creak_\($0)" }
        creakCount = creaks
        guard names.count <= Self.soundCapacity else { return false }
        for (index, name) in names.enumerated() {
            guard let url = bundle.url(forResource: name, withExtension: "caf", subdirectory: folder),
                  let file = try? AVAudioFile(forReading: url),
                  let buffer = AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)),
                  (try? file.read(into: buffer)) != nil,
                  let channel = buffer.floatChannelData?[0] else { return false }
            let count = Int(buffer.frameLength)
            let samples = UnsafeMutablePointer<Int16>.allocate(capacity: max(1, count))
            for frame in 0..<count {
                samples[frame] = Int16(max(-1, min(1, channel[frame])) * 32_767)
            }
            sounds[index] = Sound(data: samples, count: count)
        }
        soundScale = Float(scale) / 32_767
        isLoaded = true
        return true
    }

    func setOn(_ isOn: Bool) { control[C.gain.rawValue] = isOn ? 1 : 0 }
    var isOn: Bool { control[C.gain.rawValue] > 0 }

    /// What is playing the station, or nil for off the air.
    func setSky(_ sky: OverheadSky?, wind: Double) {
        let code: Double
        var amount = 0.0
        var night = 0.0
        switch sky {
        case .none: code = -1
        case .clear(let isNight)?: code = isNight ? 1 : 0; night = isNight ? 1 : 0
        case .cloud(let isNight)?: code = isNight ? 1 : 7; night = isNight ? 1 : 0
        case .rain(let value)?: code = 2; amount = value
        case .storm(let value)?: code = 3; amount = value
        case .windy(let value, let isNight)?: code = 4; amount = value; night = isNight ? 1 : 0
        case .snow(let value)?: code = 5; amount = value
        case .fog?: code = 6
        }
        control[C.amount.rawValue] = amount
        control[C.night.rawValue] = night
        control[C.wind.rawValue] = wind
        control[C.family.rawValue] = code
    }

    /// The room each sky plays in.
    static func room(for sky: OverheadSky?) -> (preset: AVAudioUnitReverbPreset, wet: Float) {
        switch sky {
        case .none: return (.smallRoom, 10)
        case .clear(let night)?, .cloud(let night)?: return night ? (.largeHall, 45) : (.mediumRoom, 20)
        case .rain?: return (.mediumHall, 28)
        case .storm?: return (.mediumHall, 25)
        case .windy?: return (.mediumHall, 25)
        case .snow?: return (.largeHall, 35)
        case .fog?: return (.cathedral, 50)
        }
    }

    nonisolated static func makeNode(for voice: RadioSkyVoice, format: AVAudioFormat) -> AVAudioSourceNode {
        let sampleRate = format.sampleRate
        return AVAudioSourceNode(format: format) { isSilence, _, frameCount, audioBufferList -> OSStatus in
            voice.render(frameCount: Int(frameCount), sampleRate: sampleRate, isSilence: isSilence, buffers: audioBufferList)
            return noErr
        }
    }

    // MARK: Randomness and pitch

    private func unit() -> Double {
        lcg = lcg &* 6364136223846793005 &+ 1442695040888963407
        return Double(lcg >> 11) / Double(1 << 53)
    }
    private func uniform(_ lo: Double, _ hi: Double) -> Double { lo + (hi - lo) * unit() }
    private func integer(_ lo: Int, _ hi: Int) -> Int { lo + Int(unit() * Double(hi - lo + 1)) % (hi - lo + 1) }
    private func normal(_ sigma: Double) -> Double {
        let u = max(1e-9, unit()), v = unit()
        return sigma * sqrt(-2 * log(u)) * cos(2 * .pi * v)
    }
    private func white() -> Double { unit() * 2 - 1 }

    private static func hz(_ degree: Int) -> Double {
        let octave = Int(floor(Double(degree) / 5))
        let step = degree - octave * 5
        let semitones = step == 0 ? 0 : step == 1 ? 2 : step == 2 ? 4 : step == 3 ? 7 : 9
        let midi = 62 + 12 * octave + semitones
        return 440 * pow(2, Double(midi - 69) / 12)
    }
    private static func isChordTone(_ degree: Int) -> Bool {
        let step = ((degree % 5) + 5) % 5
        return step == 0 || step == 2 || step == 3       // D, F#, A
    }
    private func chordTone(_ lo: Int, _ hi: Int) -> Int {
        var count = 0
        for degree in lo...hi where Self.isChordTone(degree) { count += 1 }
        guard count > 0 else { return lo }
        var pick = integer(0, count - 1)
        for degree in lo...hi where Self.isChordTone(degree) {
            if pick == 0 { return degree }
            pick -= 1
        }
        return lo
    }
    private func walk(_ value: Int, _ lo: Int, _ hi: Int, leap: Int = 2) -> Int {
        max(lo, min(hi, value + integer(-leap, leap)))
    }
    /// A melodic step that never lands one scale step from a note still
    /// ringing: neighbours a whole tone apart beat against each other.
    private func melodic(_ lo: Int, _ hi: Int, at frame: Int, ring: Double, leap: Int = 2, sampleRate: Double) -> Int {
        var next = walk(cur, lo, hi, leap: leap)
        if Double(frame - lastNoteAt) < ring * sampleRate, abs(next - lastDegree) == 1 {
            let away = next + (next > lastDegree ? 1 : -1)
            next = away >= lo && away <= hi ? away : lastDegree
        }
        cur = next
        lastDegree = next
        lastNoteAt = frame
        return next
    }

    // MARK: Spawning (audio thread)

    private func freeVoice() -> Int? {
        for index in 0..<Self.voiceCapacity where voices[index].kind == 0 { return index }
        return nil
    }
    private static func pan(_ value: Double) -> (Float, Float) {
        let theta = (max(-1, min(1, value)) + 1) * .pi / 4
        return (Float(cos(theta)), Float(sin(theta)))
    }
    private func lowpassCoefficient(_ cutoff: Double, _ sampleRate: Double) -> Float {
        cutoff <= 0 ? 0 : Float(1 - exp(-2 * .pi * cutoff / sampleRate))
    }

    private func lute(_ degree: Int, at frame: Int, seconds: Double, gain: Double, pan: Double,
                      cutoff: Double = 0, reverse: Bool = false, sampleRate: Double) {
        let clamped = max(Self.luteDegrees.lowerBound, min(Self.luteDegrees.upperBound, degree))
        let index = (clamped - Self.luteDegrees.lowerBound) * Self.takes + integer(0, Self.takes - 1)
        play(sound: index, at: frame, seconds: seconds, gain: gain, pan: pan, cutoff: cutoff, reverse: reverse, sampleRate: sampleRate)
    }
    private func pop(_ degree: Int, falling: Bool = false, at frame: Int, gain: Double, pan: Double, sampleRate: Double) {
        let slot: Int
        switch degree {
        case 3: slot = 0
        case 5: slot = 1
        case 7: slot = 2
        case 8: slot = 3
        default: return
        }
        play(sound: (falling ? popFallBase : popBase) + slot, at: frame, seconds: 0.2, gain: gain, pan: pan, sampleRate: sampleRate)
    }
    private func play(sound: Int, at frame: Int, seconds: Double, gain: Double, pan: Double,
                      cutoff: Double = 0, reverse: Bool = false, sampleRate: Double) {
        guard let slot = freeVoice(), sounds[sound].data != nil else { return }
        let (l, r) = Self.pan(pan)
        voices[slot] = Voice(
            kind: 1, sound: sound, reverse: reverse, delay: max(0, frame - clock), pos: 0,
            length: min(sounds[sound].count, Int(seconds * sampleRate)),
            gain: Float(gain), left: l, right: r, lpA: lowpassCoefficient(cutoff, sampleRate)
        )
    }
    private func sub(_ degree: Int, at frame: Int, seconds: Double, gain: Double,
                     attack: Double = 0.006, tau: Double? = nil, sampleRate: Double) {
        guard let slot = freeVoice() else { return }
        voices[slot] = Voice(
            kind: 2, delay: max(0, frame - clock), length: Int(seconds * sampleRate),
            gain: Float(gain), left: 0.7071, right: 0.7071,
            freq: Self.hz(degree), attack: attack, tau: tau ?? seconds * 0.4
        )
    }
    private func thump(at frame: Int, strength: Double, sampleRate: Double) {
        guard let slot = freeVoice() else { return }
        voices[slot] = Voice(kind: 3, delay: max(0, frame - clock), length: Int(2.6 * sampleRate),
                             gain: Float(0.9 * strength), left: 0.7071, right: 0.7071)
    }
    private func pops(_ degrees: (Int, Int, Int, Int), count: Int, at frame: Int, gap: Double, gain: Double,
                      falling: Bool, sampleRate: Double) {
        for k in 0..<min(4, count) {
            let frac = Double(k) / Double(max(1, count - 1))
            let side: Double = k % 2 == 0 ? -1 : 1
            let degree = k == 0 ? degrees.0 : k == 1 ? degrees.1 : k == 2 ? degrees.2 : degrees.3
            pop(degree, falling: falling, at: frame + Int(gap * Double(k) * sampleRate), gain: gain,
                pan: 0.6 * side * (0.35 + 0.65 * frac), sampleRate: sampleRate)
        }
    }

    // MARK: Composers (audio thread)

    /// Emit every step that begins before `end`. Steps may schedule notes a
    /// little later than themselves; voices wait out their delay.
    private func compose(until end: Int, sampleRate sr: Double) {
        let amount = control[C.amount.rawValue]
        func frames(_ seconds: Double) -> Int { Int(seconds * sr) }
        switch family {
        case 0, 7: // clear or cloudy day
            let cutoff = family == 7 ? 1800.0 : 0
            let beat = 60.0 / 76
            while nextStep < end {
                let at = nextStep
                let step = stepIndex % 8
                let bar = stepIndex / 8
                if step == 0 { sub(bar % 4 == 3 ? -2 : -5, at: at, seconds: 1.6, gain: 0.5, sampleRate: sr) }
                if unit() < (step % 2 == 0 ? 0.62 : 0.3) {
                    let degree = melodic(2, 9, at: at, ring: 0.6, sampleRate: sr)
                    lute(degree, at: at, seconds: 0.6, gain: 0.5, pan: uniform(-0.5, 0.5), cutoff: cutoff, sampleRate: sr)
                }
                if step == 7, unit() < 0.5 {
                    pops((chordTone(5, 8), chordTone(5, 8), 0, 0), count: 2, at: at + frames(beat * 0.5),
                         gap: 0.045, gain: 0.14, falling: false, sampleRate: sr)
                }
                stepIndex += 1
                nextStep += frames(beat / 2)
            }
        case 1: // clear or cloudy night
            while nextStep < end {
                let at = nextStep
                let degree = chordTone(5, 8)
                lute(degree, at: at, seconds: 2.4, gain: 0.42, pan: uniform(-0.8, 0.8), cutoff: 2200, sampleRate: sr)
                if unit() < 0.35 { pop(min(degree, 8), at: at + frames(0.9), gain: 0.12, pan: uniform(-0.8, 0.8), sampleRate: sr) }
                if unit() < 0.3 { sub(-10, at: at + frames(0.2), seconds: 2.2, gain: 0.45, attack: 0.02, sampleRate: sr) }
                nextStep += frames(uniform(2.2, 5.5))
            }
        case 2: // rain
            let rate = 0.8 + 6 * amount
            while nextDrop < end {
                let t = Double(nextDrop) / sr
                let wave = 0.55 + 0.45 * pow(sin(2 * .pi * t / 11), 2)
                if unit() < 0.68 {
                    lute(chordTone(3, 8), at: nextDrop, seconds: 0.32, gain: 0.36 * wave, pan: uniform(-0.9, 0.9), cutoff: 2400, sampleRate: sr)
                } else {
                    pop(chordTone(5, 8), at: nextDrop, gain: 0.16 * wave, pan: uniform(-0.9, 0.9), sampleRate: sr)
                }
                nextDrop += max(1, frames(-log(max(1e-6, unit())) / rate))
            }
            let bar = 4 * 60.0 / 64
            while nextPedal < end {
                sub(stepIndex % 3 == 0 ? -2 : -5, at: nextPedal, seconds: 3, gain: 0.45, attack: 0.04, sampleRate: sr)
                stepIndex += 1
                nextPedal += frames(bar)
            }
        case 3: // storm
            let beat = 60.0 / (96 + 30 * amount)
            let pattern = (-5, -2, -5, 0, -5, -2, 2, -2)
            while nextStep < end {
                let degree = withUnsafeBytes(of: pattern) { $0.bindMemory(to: Int.self)[stepIndex % 8] }
                sub(degree, at: nextStep, seconds: 0.4, gain: 0.55, tau: 0.12, sampleRate: sr)
                if stepIndex % 2 == 0 {
                    lute(degree + 5, at: nextStep, seconds: 0.4, gain: 0.32, pan: stepIndex % 4 == 0 ? 0.2 : -0.2, cutoff: 1500, sampleRate: sr)
                }
                stepIndex += 1
                nextStep += frames(beat / 2)
            }
            while nextDrop < end {
                lute(chordTone(3, 8), at: nextDrop, seconds: 0.25, gain: 0.2, pan: uniform(-1, 1), cutoff: 2200, sampleRate: sr)
                nextDrop += max(1, frames(-log(max(1e-6, unit())) / 7))
            }
        case 4: // windy
            let beat = 60.0 / 70
            while nextStep < end {
                let push = gust
                if unit() < 0.25 + 0.4 * push {
                    _ = melodic(0, 7, at: nextStep, ring: 0.7, sampleRate: sr)
                    let jitter = normal(0.03 + 0.12 * push)
                    let pan = max(-1, min(1, (push - 0.5) * 1.6 + normal(0.2)))
                    lute(cur, at: nextStep + max(0, frames(0.2 + jitter)), seconds: 0.7, gain: 0.45, pan: pan, cutoff: 2000, sampleRate: sr)
                }
                nextStep += frames(beat / 2)
            }
        case 5: // snow
            let beat = 60.0 / 48
            while nextStep < end {
                let at = nextStep
                if unit() < 0.7 {
                    let degree = melodic(-2, 6, at: at, ring: 1.8, leap: 1, sampleRate: sr)
                    lute(degree, at: at, seconds: 1.8, gain: 0.55, pan: uniform(-0.4, 0.4), cutoff: 900, sampleRate: sr)
                }
                if creakCount > 0, unit() < 0.18 {
                    play(sound: creakBase + integer(0, creakCount - 1), at: at + frames(0.3), seconds: 0.8, gain: 0.35,
                         pan: uniform(-0.6, 0.6), sampleRate: sr)
                }
                if unit() < 0.22 { pop(chordTone(3, 6), at: at + frames(beat * 0.5), gain: 0.1, pan: 0, sampleRate: sr) }
                nextStep += frames(beat)
            }
        case 6: // fog: a phrase half-heard, some notes arriving backwards
            let beat = 60.0 / 54
            while nextStep < end {
                let missing = integer(0, 4)
                for i in 0..<5 where i != missing {
                    let degree = i == 0 ? phrase.0 : i == 1 ? phrase.1 : i == 2 ? phrase.2 : i == 3 ? phrase.3 : phrase.4
                    let backwards = (i + rep) % 3 == 0
                    lute(degree, at: nextStep + frames(Double(i) * beat), seconds: 1.4, gain: backwards ? 0.42 : 0.5,
                         pan: uniform(-0.7, 0.7), cutoff: 1000, reverse: backwards, sampleRate: sr)
                }
                nextStep += frames(beat * 7)
                rep += 1
                if rep % 2 == 0 {
                    switch integer(0, 4) {
                    case 0: phrase.0 = chordTone(0, 6)
                    case 1: phrase.1 = chordTone(0, 6)
                    case 2: phrase.2 = chordTone(0, 6)
                    case 3: phrase.3 = chordTone(0, 6)
                    default: phrase.4 = chordTone(0, 6)
                    }
                }
            }
        default:
            break
        }
    }

    private func restart(family newFamily: Int, sampleRate sr: Double) {
        family = newFamily
        stepIndex = 0
        rep = 0
        let lead = clock + Int(0.3 * sr)
        nextStep = lead
        nextDrop = lead
        nextPedal = lead
        cur = newFamily == 5 ? 3 : newFamily == 4 ? 4 : 5
        phrase = (chordTone(0, 6), chordTone(0, 6), chordTone(0, 6), chordTone(0, 6), chordTone(0, 6))
    }

    // MARK: Render

    private struct SkyMix { var wind: Double; var gustRate: Double; var gustFloor: Double; var lowpass: Double; var level: Double; var drive: Double }
    private static func mix(for family: Int) -> SkyMix {
        switch family {
        case 1: return SkyMix(wind: 0, gustRate: 0.2, gustFloor: 0.2, lowpass: 0, level: 1.0, drive: 1.1)
        case 2: return SkyMix(wind: 0, gustRate: 0.2, gustFloor: 0.2, lowpass: 0, level: 1.0, drive: 1.1)
        case 3: return SkyMix(wind: 0.05, gustRate: 0.35, gustFloor: 0.3, lowpass: 0, level: 1.0, drive: 1.3)
        case 4: return SkyMix(wind: 0.075, gustRate: 0.22, gustFloor: 0.12, lowpass: 0, level: 1.0, drive: 1.1)
        case 5: return SkyMix(wind: 0, gustRate: 0.2, gustFloor: 0.2, lowpass: 1100, level: 1.0, drive: 1.1)
        case 6: return SkyMix(wind: 0, gustRate: 0.2, gustFloor: 0.2, lowpass: 1400, level: 1.0, drive: 1.1)
        default: return SkyMix(wind: 0, gustRate: 0.2, gustFloor: 0.2, lowpass: 0, level: 1.0, drive: 1.1)
        }
    }

    /// Headroom before the saturator: the lute takes carry pluck()'s own hot
    /// levels.
    static let preGain: Float = 0.3

    /// Per-sky output level, calibrated offline against the prototype's
    /// loudness (scripts/weather_station_prototype.py).
    private static func level(for family: Int) -> Double {
        switch family {
        // Stations' songs play near -18.5 dBFS; Overhead sits a little under
        // them, the sparse skies lower still, the storm allowed up close.
        case 0, 7: return 1.80     // clear or cloudy day, ~-22
        case 1: return 1.30        // night, ~-24
        case 2: return 2.19        // rain, ~-22
        case 3: return 1.10        // storm, ~-19
        case 4: return 0.74        // windy, ~-22
        case 5: return 2.16        // snow, ~-24
        case 6: return 2.04        // fog, ~-25
        default: return 1          // off the air: the carrier only
        }
    }

    private func render(frameCount: Int, sampleRate sr: Double, isSilence: UnsafeMutablePointer<ObjCBool>,
                        buffers: UnsafeMutablePointer<AudioBufferList>) {
        let list = UnsafeMutableAudioBufferListPointer(buffers)
        let target = control[C.gain.rawValue]
        if target == 0, gain < 0.000_1 {
            gain = 0
            for buffer in list { if let data = buffer.mData { memset(data, 0, Int(buffer.mDataByteSize)) } }
            isSilence.pointee = true
            return
        }
        let frames = min(frameCount, Self.mixCapacity)
        let requested = Int(control[C.family.rawValue])
        if requested != family { restart(family: requested, sampleRate: sr) }
        let start = clock
        let end = clock + frames
        compose(until: end, sampleRate: sr)

        // Lightning: the leaf's strike clock, checked every 64 frames.
        if family == 3 {
            let wall = Date().timeIntervalSinceReferenceDate
            let strength = 0.5 + 0.5 * control[C.amount.rawValue]
            var offset = 0
            while offset < frames {
                let flash = SkyField.lightning(at: wall + Double(offset) / sr, seed: RadioBandWeather.lightningSeed)
                if flash > 0.01, lastFlash <= 0.01 {
                    let at = start + offset
                    thump(at: at, strength: flash * strength, sampleRate: sr)
                    for j in 0..<7 {
                        lute(10 - 2 * j, at: at + Int((0.12 + 0.07 * Double(j)) * sr), seconds: 0.5,
                             gain: 0.45 * (1 - 0.08 * Double(j)), pan: -0.7 + 0.2 * Double(j), cutoff: 2400, sampleRate: sr)
                    }
                    pops((8, 7, 5, 3), count: 4, at: at + Int(0.05 * sr), gap: 0.035, gain: 0.18, falling: true, sampleRate: sr)
                }
                lastFlash = flash
                offset += 64
            }
        }

        for frame in 0..<frames { mixL[frame] = 0; mixR[frame] = 0 }
        let dt = 1 / sr
        for index in 0..<Self.voiceCapacity where voices[index].kind != 0 {
            var v = voices[index]
            var frame = 0
            if v.delay >= frames { v.delay -= frames; voices[index] = v; continue }
            frame = v.delay
            v.delay = 0
            let fadeFrames = max(1, Int(0.025 * sr))
            while frame < frames, v.pos < v.length {
                var s: Float
                switch v.kind {
                case 1:
                    let sound = sounds[v.sound]
                    let read = v.reverse ? v.length - 1 - v.pos : v.pos
                    s = Float(sound.data![read]) * soundScale
                case 2:
                    let t = Double(v.pos) * dt
                    v.phase += 2 * .pi * v.freq * dt
                    if v.phase > 2 * .pi { v.phase -= 2 * .pi }
                    s = Float(sin(v.phase) * min(t / v.attack, 1) * exp(-t / v.tau))
                default:
                    let t = Double(v.pos) * dt
                    let f = 73.42 * (1 + 1.2 * exp(-t / 0.04))
                    v.phase += 2 * .pi * f * dt
                    let subDrop = sin(v.phase) * exp(-t / 0.55)
                    let n = Float(white())
                    v.crash += (n - v.crash) * 0.15
                    v.crash2 += (v.crash - v.crash2) * 0.15      // two poles: a dark crash, not a hiss
                    v.rumble += (n - v.rumble) * 0.017
                    let crash = Double(v.crash2) * 3.4 * exp(-t / 0.09)
                    let rumble = Double(v.rumble) * 13 * min(t / 0.25, 1) * exp(-t / 0.9)
                    s = Float(subDrop + crash * 0.55 + rumble * 0.25)
                }
                if v.lpA > 0 {
                    v.lp1 += (s - v.lp1) * v.lpA
                    v.lp2 += (v.lp1 - v.lp2) * v.lpA
                    s = v.lp2
                }
                let remaining = v.length - v.pos
                if remaining < fadeFrames { s *= Float(remaining) / Float(fadeFrames) }
                if v.reverse, v.pos < fadeFrames { s *= Float(v.pos) / Float(fadeFrames) }
                s *= v.gain
                mixL[frame] += s * v.left
                mixR[frame] += s * v.right
                v.pos += 1
                frame += 1
            }
            if v.pos >= v.length { v.kind = 0 }
            voices[index] = v
        }

        let mix = Self.mix(for: family)
        let level = Self.level(for: family)
        let gainSlew = 1 - exp(-dt / 0.25)
        let gustSlew = 1 - exp(-dt / 0.27)
        let windSlew = 1 - exp(-dt / 2.0)
        let masterA = Float(mix.lowpass > 0 ? 1 - exp(-2 * .pi * mix.lowpass / sr) : 1)
        let bands = (146.83, 220.0, 369.99)
        func svf(_ state: inout (low: Double, band: Double), _ input: Double, _ hz: Double) -> Double {
            let f = 2 * sin(.pi * hz / sr)
            let high = input - state.low - 0.07 * state.band
            state.band += f * high
            state.low += f * state.band
            return state.band
        }
        let airA = 1 - exp(-2 * .pi * 800 / sr), airHP = 1 - exp(-2 * .pi * 200 / sr)
        let windLP = 1 - exp(-2 * .pi * 1100 / sr)
        let left = list.count > 0 ? list[0].mData?.assumingMemoryBound(to: Float.self) : nil
        let right = list.count > 1 ? list[1].mData?.assumingMemoryBound(to: Float.self) : nil

        for frame in 0..<frames {
            gain += (target - gain) * gainSlew
            var l = mixL[frame] * Self.preGain, r = mixR[frame] * Self.preGain

            // Wind singing in a resonant body, swelling with uneven gusts.
            if clock + frame >= gustAt {
                gustTarget = mix.gustFloor + (1 - mix.gustFloor) * pow(unit(), 1.6)
                gustAt = clock + frame + Int(sr / (mix.gustRate * 4))
            }
            gust += (gustTarget - gust) * gustSlew
            windLevel += (mix.wind - windLevel) * windSlew
            if windLevel > 0.000_5 {
                let n = white() * 1.7
                let a = svf(&w1, n, bands.0), b = svf(&w2, n, bands.1), c = svf(&w3, n, bands.2)
                air1 += (n - air1) * airA
                air2 += (air1 - air2) * airHP
                let airBand = air1 - air2
                windPower.0 += (a * a - windPower.0) * 0.0002
                windPower.1 += (b * b - windPower.1) * 0.0002
                windPower.2 += (c * c - windPower.2) * 0.0002
                windPower.3 += (airBand * airBand - windPower.3) * 0.0002
                var wind = a / sqrt(windPower.0 + 1e-9) + b / sqrt(windPower.1 + 1e-9) + c / sqrt(windPower.2 + 1e-9)
                wind += 0.25 * airBand / sqrt(windPower.3 + 1e-9)
                windOut1 += (wind * gust - windOut1) * windLP
                windOut2 += (windOut1 - windOut2) * windLP
                let w = Float(windOut2 * windLevel)
                l += w; r += w
            }
            // Off the air: only a faint carrier.
            if family < 0 {
                carrier += (white() - carrier) * 0.05
                l += Float(carrier * 0.02); r += Float(carrier * 0.02)
            }
            if masterA < 1 {
                master1.l += (l - master1.l) * masterA; master2.l += (master1.l - master2.l) * masterA
                master1.r += (r - master1.r) * masterA; master2.r += (master1.r - master2.r) * masterA
                l = master2.l; r = master2.r
            }
            let drive = mix.drive
            let norm = Float(1 / tanh(drive))
            let out = Float(gain * level)
            left?[frame] = tanhf(l * Float(drive)) * norm * out
            right?[frame] = tanhf(r * Float(drive)) * norm * out
        }
        if frames < frameCount {
            for frame in frames..<frameCount { left?[frame] = 0; right?[frame] = 0 }
        }
        clock = end
        isSilence.pointee = false
    }
}

/// The live static between stations. Synthesized on the audio thread so the
/// band answers the dial while it moves: turning scrapes and crackles, the
/// heterodyne whistle falls as a station nears, and almost-words rise out of
/// the hiss just before the broadcast catches. The main actor only writes the
/// handful of targets below; the render block smooths toward them.
final class RadioStaticVoice: @unchecked Sendable {
    private let targets = UnsafeMutablePointer<Double>.allocate(capacity: 11)
    private let state = UnsafeMutablePointer<Double>.allocate(capacity: 44)
    /// A few seconds of the reader's own kept voice, loaded while the ghost
    /// is idle and read only by the render block once triggered.
    private var ghostData: UnsafeMutablePointer<Float>?
    private var ghostCount = 0
    private var lcg: UInt64 = 0x9E37_79B9_7F4A_7C15

    private enum Target: Int {
        case gain, proximity, dial, nudge
        case hiss, darkness, sizzle, crashes, fading, reach, ghostTrigger
    }

    init() {
        targets.initialize(repeating: 0, count: 11)
        state.initialize(repeating: 0, count: 44)
        targets[Target.dial.rawValue] = 94.1
        setWeather(.calm)
    }

    deinit {
        targets.deallocate()
        state.deallocate()
        ghostData?.deallocate()
    }

    /// True while no ghost is sounding, so a new one may be loaded.
    var ghostIsIdle: Bool {
        state[S.ghostActive.rawValue] == 0 && targets[Target.ghostTrigger.rawValue] == state[S.ghostLastTrigger.rawValue]
    }

    /// Hand over the reader's voice (mono, at the engine's rate). Refused
    /// while one is sounding.
    @discardableResult
    func loadGhost(_ samples: [Float]) -> Bool {
        guard ghostIsIdle, !samples.isEmpty else { return false }
        ghostData?.deallocate()
        let data = UnsafeMutablePointer<Float>.allocate(capacity: samples.count)
        data.initialize(from: samples, count: samples.count)
        ghostData = data
        ghostCount = samples.count
        return true
    }

    var hasGhost: Bool { ghostData != nil }

    /// Let it through the hiss once.
    func playGhost() {
        guard ghostData != nil, ghostIsIdle else { return }
        targets[Target.ghostTrigger.rawValue] += 1
    }

    /// Called on the main actor as the dial moves.
    func retune(dial: Double, proximity: Double) {
        targets[Target.dial.rawValue] = dial
        targets[Target.proximity.rawValue] = min(1, max(0, proximity))
        targets[Target.nudge.rawValue] += 1
    }

    func setOn(_ isOn: Bool) {
        targets[Target.gain.rawValue] = isOn ? 1 : 0
    }

    /// The real sky on the aerial. Called on the main actor; the render block
    /// eases toward it, so a change of weather drifts in rather than snaps.
    func setWeather(_ band: RadioBandWeather) {
        targets[Target.hiss.rawValue] = band.hiss
        targets[Target.darkness.rawValue] = band.darkness
        targets[Target.sizzle.rawValue] = band.sizzle
        targets[Target.crashes.rawValue] = band.crashes
        targets[Target.fading.rawValue] = band.fading
        targets[Target.reach.rawValue] = band.reach
    }

    var isOn: Bool { targets[Target.gain.rawValue] > 0 }

    /// Built outside the main actor so the render closure never inherits its
    /// isolation: it runs on the real-time audio thread.
    nonisolated static func makeNode(for voice: RadioStaticVoice, format: AVAudioFormat) -> AVAudioSourceNode {
        let sampleRate = format.sampleRate
        return AVAudioSourceNode(format: format) { isSilence, _, frameCount, audioBufferList -> OSStatus in
            voice.render(frameCount: Int(frameCount), sampleRate: sampleRate, isSilence: isSilence, buffers: audioBufferList)
            return noErr
        }
    }

    private func noise() -> Double {
        lcg = lcg &* 6364136223846793005 &+ 1442695040888963407
        return Double(Int64(bitPattern: lcg)) / Double(Int64.max)
    }

    // State slots.
    private enum S: Int {
        case gain, proximity, whistleHz, whistlePhase, b0, b1, b2, rb0, rb1
        case voiceLow, voiceBand, syllablePhase, phrasePhase, crackle, crackleSign
        case movement, lastNudge, weatherPhase, time, bandHz, wobblePhase
        case hiss, darkness, sizzle, fading, reach, muffled, sizzleEnv, rumble, rumbleLow, lastFlash
        case ghostActive, ghostPos, ghostTime, ghostLastTrigger, ghostLow, ghostLP1, ghostLP2
    }

    private func render(
        frameCount: Int,
        sampleRate: Double,
        isSilence: UnsafeMutablePointer<ObjCBool>,
        buffers: UnsafeMutablePointer<AudioBufferList>
    ) {
        let list = UnsafeMutableAudioBufferListPointer(buffers)
        let gainTarget = targets[Target.gain.rawValue]
        if gainTarget == 0, state[S.gain.rawValue] < 0.000_1 {
            state[S.gain.rawValue] = 0
            for buffer in list {
                if let data = buffer.mData { memset(data, 0, Int(buffer.mDataByteSize)) }
            }
            isSilence.pointee = true
            return
        }

        let dt = 1 / sampleRate
        let dial = targets[Target.dial.rawValue]
        let proximityTarget = targets[Target.proximity.rawValue]
        let nudge = targets[Target.nudge.rawValue]
        if nudge != state[S.lastNudge.rawValue] {
            state[S.lastNudge.rawValue] = nudge
            state[S.movement.rawValue] = 1
        }
        // Each stretch of band has its own weather and its own ghost register.
        let character = abs(sin(dial * 12.9898) * 43758.5453).truncatingRemainder(dividingBy: 1)
        let weatherHz = 0.06 + character * 0.18
        let bandTarget = 620 + character * 900

        let left = list.count > 0 ? list[0].mData?.assumingMemoryBound(to: Float.self) : nil
        let right = list.count > 1 ? list[1].mData?.assumingMemoryBound(to: Float.self) : nil

        var gain = state[S.gain.rawValue]
        var proximity = state[S.proximity.rawValue]
        var whistleHz = state[S.whistleHz.rawValue]
        var whistlePhase = state[S.whistlePhase.rawValue]
        var b0 = state[S.b0.rawValue], b1 = state[S.b1.rawValue], b2 = state[S.b2.rawValue]
        var rb0 = state[S.rb0.rawValue], rb1 = state[S.rb1.rawValue]
        var voiceLow = state[S.voiceLow.rawValue], voiceBand = state[S.voiceBand.rawValue]
        var syllablePhase = state[S.syllablePhase.rawValue]
        var phrasePhase = state[S.phrasePhase.rawValue]
        var crackle = state[S.crackle.rawValue], crackleSign = state[S.crackleSign.rawValue]
        var movement = state[S.movement.rawValue]
        var weatherPhase = state[S.weatherPhase.rawValue]
        var bandHz = state[S.bandHz.rawValue] == 0 ? bandTarget : state[S.bandHz.rawValue]
        var wobblePhase = state[S.wobblePhase.rawValue]
        if whistleHz == 0 { whistleHz = 1_800 }
        if state[S.hiss.rawValue] == 0 {
            state[S.hiss.rawValue] = targets[Target.hiss.rawValue]
            state[S.darkness.rawValue] = targets[Target.darkness.rawValue]
            state[S.sizzle.rawValue] = targets[Target.sizzle.rawValue]
            state[S.fading.rawValue] = targets[Target.fading.rawValue]
            state[S.reach.rawValue] = targets[Target.reach.rawValue]
        }
        // Weather eases in over a few seconds; per-buffer is smooth enough.
        let weatherSlew = 1 - exp(-Double(frameCount) * dt / 2.5)
        func ease(_ slot: S, _ target: Target) -> Double {
            state[slot.rawValue] += (targets[target.rawValue] - state[slot.rawValue]) * weatherSlew
            return state[slot.rawValue]
        }
        let skyHiss = ease(.hiss, .hiss)
        let darkness = ease(.darkness, .darkness)
        let sizzle = ease(.sizzle, .sizzle)
        let fading = ease(.fading, .fading)
        let reach = ease(.reach, .reach)
        let crashes = targets[Target.crashes.rawValue]
        var muffled = state[S.muffled.rawValue]
        var sizzleEnv = state[S.sizzleEnv.rawValue]
        var rumble = state[S.rumble.rawValue]
        var rumbleLow = state[S.rumbleLow.rawValue]
        var lastFlash = state[S.lastFlash.rawValue]
        // The leaf's own strike clock, so the crash lands on the flash.
        let startTime = Date().timeIntervalSinceReferenceDate
        let muffle = 1 - darkness * 0.93
        // The ghost: the reader's own voice, carried a while and played back
        // as if off old tape: wow and flutter, a narrow band, soft saturation.
        let ghostTrigger = targets[Target.ghostTrigger.rawValue]
        if ghostTrigger != state[S.ghostLastTrigger.rawValue] {
            state[S.ghostLastTrigger.rawValue] = ghostTrigger
            if ghostData != nil {
                state[S.ghostActive.rawValue] = 1
                state[S.ghostPos.rawValue] = 0
                state[S.ghostTime.rawValue] = 0
            }
        }
        var ghostActive = state[S.ghostActive.rawValue] > 0
        var ghostPos = state[S.ghostPos.rawValue]
        var ghostTime = state[S.ghostTime.rawValue]
        var ghostLow = state[S.ghostLow.rawValue]
        var ghostLP1 = state[S.ghostLP1.rawValue], ghostLP2 = state[S.ghostLP2.rawValue]
        let ghostSeconds = Double(ghostCount) / sampleRate
        let ghostHP = 1 - exp(-2 * Double.pi * 350 / sampleRate)
        let ghostLP = 1 - exp(-2 * Double.pi * 2_800 / sampleRate)
        let fadeDepth = 0.28 + 0.45 * fading
        let fadeRate = 1 + 1.5 * fading

        let gainSlew = 1 - exp(-dt / 0.06)
        let paramSlew = 1 - exp(-dt / 0.09)
        let movementDecay = exp(-dt / 0.28)
        let crackleDecay = exp(-dt / 0.0016)
        let sizzleDecay = exp(-dt / 0.0003)
        let rumbleDecay = exp(-dt / 0.9)
        let twoPi = 2 * Double.pi

        for frame in 0..<frameCount {
            gain += (gainTarget - gain) * gainSlew
            proximity += (proximityTarget - proximity) * paramSlew
            movement *= movementDecay
            bandHz += (bandTarget - bandHz) * paramSlew

            let white = noise()
            let whiteRight = noise()

            // Pink-ish hiss (economy Kellet filter); turning brightens it.
            b0 = 0.99765 * b0 + white * 0.0990460
            b1 = 0.96300 * b1 + white * 0.2965164
            b2 = 0.57000 * b2 + white * 1.0526913
            let pink = (b0 + b1 + b2 + white * 0.1848) * 0.11
            rb0 = 0.99765 * rb0 + whiteRight * 0.0990460
            rb1 = 0.96300 * rb1 + whiteRight * 0.2965164
            let pinkRight = (rb0 + rb1 + whiteRight * 0.3) * 0.12

            weatherPhase += twoPi * weatherHz * fadeRate * dt
            if weatherPhase > twoPi { weatherPhase -= twoPi }
            let weather = 1 - fadeDepth * (0.5 + 0.5 * sin(weatherPhase))
            let hissLevel = (0.20 + 0.10 * movement) * weather * (1 - 0.45 * proximity)
                * skyHiss * (1 - 0.25 * reach)
            let brightness = 0.05 + 0.20 * movement

            // Heterodyne whistle: high and thin out in the band, falling to a
            // low growl at a station's edge. A turn makes it swoop.
            let whistleTarget = 120 + 2_400 * pow(1 - proximity, 1.6) + 900 * movement
            whistleHz += (whistleTarget - whistleHz) * paramSlew
            wobblePhase += twoPi * 5.3 * dt
            if wobblePhase > twoPi { wobblePhase -= twoPi }
            whistlePhase += twoPi * (whistleHz + sin(wobblePhase) * 14) * dt
            if whistlePhase > twoPi { whistlePhase -= twoPi }
            let whistle = sin(whistlePhase) * (0.006 + 0.034 * proximity + 0.012 * movement)

            // Almost-words: band-limited hiss shaped into syllables and
            // phrases, only near a broadcast.
            let f = 2 * sin(Double.pi * min(bandHz, sampleRate / 6) / sampleRate)
            let high = pink - voiceLow - 0.7 * voiceBand
            voiceBand += f * high
            voiceLow += f * voiceBand
            syllablePhase += twoPi * (3.8 + character * 1.6) * dt
            if syllablePhase > twoPi { syllablePhase -= twoPi }
            phrasePhase += twoPi * 0.31 * dt
            if phrasePhase > twoPi { phrasePhase -= twoPi }
            let syllable = max(0, sin(syllablePhase)) * max(0, sin(phrasePhase) + 0.25)
            // On a clear night far-off talk carries into the open band too,
            // rising and sinking with the fade.
            let carried = pow(proximity, 1.4) + reach * 0.14 * (1.15 - weather)
            let words = voiceBand * syllable * 2.4 * carried

            // Crackle: rare pops in the open band, a scrape while turning.
            let popChance = 0.000_06 + 0.0024 * movement
            if (white * 0.5 + 0.5) < popChance {
                crackle = 0.25 + abs(whiteRight) * 0.55
                crackleSign = whiteRight < 0 ? -1 : 1
            }
            crackle *= crackleDecay
            let pop = crackle * crackleSign

            // Rain and snow on the aerial: a fine, constant frying.
            if sizzle > 0, (whiteRight * 0.5 + 0.5) < sizzle * 0.006 {
                sizzleEnv = (0.04 + abs(white) * 0.12) * (white < 0 ? -1 : 1)
            }
            sizzleEnv *= sizzleDecay

            // Lightning: a broadband crash on the flash, a dark rumble after.
            var crash = 0.0
            if crashes > 0 {
                let flash = SkyField.lightning(
                    at: startTime + Double(frame) * dt,
                    seed: RadioBandWeather.lightningSeed
                )
                if flash > 0.01, lastFlash <= 0.01 { rumble = max(rumble, crashes) }
                lastFlash = flash
                rumbleLow += (white - rumbleLow) * 0.012
                crash = white * flash * crashes * 1.4 + rumbleLow * rumble * 3.2
            }
            rumble *= rumbleDecay

            var body = pink * hissLevel + white * brightness * 0.12 + words + pop * 0.5 + sizzleEnv
            if ghostActive, let ghostData {
                let rate = 1 + 0.006 * sin(twoPi * 0.7 * ghostTime) + 0.002 * sin(twoPi * 9 * ghostTime)
                ghostPos += rate
                let index = Int(ghostPos)
                if index + 1 >= ghostCount {
                    ghostActive = false
                } else {
                    let frac = Float(ghostPos - Double(index))
                    let raw = Double(ghostData[index] + (ghostData[index + 1] - ghostData[index]) * frac)
                    ghostLow += (raw - ghostLow) * ghostHP
                    ghostLP1 += ((raw - ghostLow) - ghostLP1) * ghostLP
                    ghostLP2 += (ghostLP1 - ghostLP2) * ghostLP
                    let taped = tanh(ghostLP2 * 2) / tanh(2)
                    let envelope = min(ghostTime / 0.6, 1) * max(0, min((ghostSeconds - ghostTime) / 0.9, 1))
                    body = body * (1 - 0.3 * envelope) + taped * envelope * 0.55
                }
                ghostTime += dt
            }
            muffled += (body - muffled) * muffle
            body = muffled + crash
            let master = gain * 0.30
            let leftSample = (body + whistle) * master
            let rightSample = (body * 0.7 + pinkRight * hissLevel * 0.35 + whistle * 0.65) * master
            left?[frame] = Float(max(-1, min(1, leftSample)))
            right?[frame] = Float(max(-1, min(1, rightSample)))
        }

        state[S.gain.rawValue] = gain
        state[S.proximity.rawValue] = proximity
        state[S.whistleHz.rawValue] = whistleHz
        state[S.whistlePhase.rawValue] = whistlePhase
        state[S.b0.rawValue] = b0; state[S.b1.rawValue] = b1; state[S.b2.rawValue] = b2
        state[S.rb0.rawValue] = rb0; state[S.rb1.rawValue] = rb1
        state[S.voiceLow.rawValue] = voiceLow; state[S.voiceBand.rawValue] = voiceBand
        state[S.syllablePhase.rawValue] = syllablePhase
        state[S.phrasePhase.rawValue] = phrasePhase
        state[S.crackle.rawValue] = crackle; state[S.crackleSign.rawValue] = crackleSign
        state[S.movement.rawValue] = movement
        state[S.weatherPhase.rawValue] = weatherPhase
        state[S.bandHz.rawValue] = bandHz
        state[S.wobblePhase.rawValue] = wobblePhase
        state[S.muffled.rawValue] = muffled
        state[S.sizzleEnv.rawValue] = sizzleEnv
        state[S.rumble.rawValue] = rumble
        state[S.rumbleLow.rawValue] = rumbleLow
        state[S.lastFlash.rawValue] = lastFlash
        state[S.ghostActive.rawValue] = ghostActive ? 1 : 0
        state[S.ghostPos.rawValue] = ghostPos
        state[S.ghostTime.rawValue] = ghostTime
        state[S.ghostLow.rawValue] = ghostLow
        state[S.ghostLP1.rawValue] = ghostLP1
        state[S.ghostLP2.rawValue] = ghostLP2
        isSilence.pointee = false
    }
}

@Observable
@MainActor
final class BookRadioManager: NSObject, AVAudioPlayerDelegate {
    static let shared = BookRadioManager()

    private let engine = AVAudioEngine()
    private let player = AVAudioPlayerNode()
    private var filePlayer: AVAudioPlayer?
    private var activeBuffer: AVAudioPCMBuffer?
    private var didAttachPlayer = false
    @ObservationIgnored private let staticVoice = RadioStaticVoice()
    @ObservationIgnored private var staticNode: AVAudioSourceNode?
    @ObservationIgnored private var staticWeather = RadioBandWeather.calm
    @ObservationIgnored private var staticWeatherReadAt: Date?
    @ObservationIgnored private let skyVoice = RadioSkyVoice()
    @ObservationIgnored private var skyNode: AVAudioSourceNode?
    @ObservationIgnored private let skyRoom = AVAudioUnitReverb()
    @ObservationIgnored private var skyRefreshTask: Task<Void, Never>?
    @ObservationIgnored private var overheadSky: OverheadSky?
    /// True while the Overhead station is the thing on air.
    private(set) var isPlayingSky = false
    @ObservationIgnored private var pastSelfEchoes: [RadioPastSelfEcho] = []
    /// One static session (from leaving a station until catching one): what
    /// the band may carry back this time, and whether it already has.
    @ObservationIgnored private var staticEcho: RadioPastSelfEcho?
    @ObservationIgnored private var staticEchoIsVoice = false
    @ObservationIgnored private var staticEchoCaughtLine: String?
    @ObservationIgnored private var staticSessionStartedAt: Date?
    private var didConfigureRemoteCommands = false
    private var systemNowPlayingStartedAt: Date?
    private var systemNowPlayingPausedElapsed: TimeInterval?
    private var systemNowPlayingDuration: TimeInterval?
    @ObservationIgnored private var bundledAudioURLs: [String: URL] = [:]
    #if canImport(MediaPlayer) && canImport(UIKit)
    // Keep only the artwork already on air; repeated songs or dial updates
    // should not redraw the same bitmap. Quiet releases it with Now Playing.
    @ObservationIgnored private var currentRadioArtwork: (title: String, artwork: MPMediaItemArtwork)?
    #endif

    private(set) var playback = RadioPlaybackState.off
    private(set) var activeStation: RadioStation?
    private(set) var activeTrack: RadioTrack?
    private(set) var isPlaying = false
    private(set) var isPlayingTuningNoise = false
    private(set) var statusLine = "The dial is cold."
    private(set) var sourceLine = "No broadcast is tuned."
    /// The DJ break currently on air, if any (for UI; nil while a song plays).
    private(set) var nowPlayingBanter: RadioBanter?
    private(set) var currentReadAlong: RadioReadAlong?

    /// Read by the visible transcript's timeline only. No app-wide progress
    /// timer, and no wall-clock drift when playback pauses or resumes.
    var readAlongElapsed: TimeInterval { filePlayer?.currentTime ?? 0 }

    private static let bundledReadAlongs: [String: RadioReadAlong] = {
        guard let url = Bundle.main.url(forResource: "RadioReadAlong", withExtension: "json", subdirectory: "RadioAudio"),
              let data = try? Data(contentsOf: url),
              let sheets = try? JSONDecoder().decode([String: RadioReadAlong].self, from: data) else { return [:] }
        return sheets
    }()

    private func readAlong(forAudioURL url: URL, inline: RadioReadAlong?) -> RadioReadAlong? {
        if let inline, !inline.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return inline }
        if url.path.hasPrefix(Bundle.main.bundleURL.path + "/") {
            return Self.bundledReadAlongs[url.deletingPathExtension().lastPathComponent]
        }
        // Downloaded/user audio uses its own adjacent cue sheet, so replacing
        // a bundled song can never accidentally borrow that song's lyrics.
        let sheet = url.deletingPathExtension().appendingPathExtension("readalong.json")
        guard let size = try? sheet.resourceValues(forKeys: [.fileSizeKey]).fileSize, size <= 1_000_000,
              let data = try? Data(contentsOf: sheet) else { return nil }
        return try? JSONDecoder().decode(RadioReadAlong.self, from: data)
    }

    /// Packs unlocked when the current station was tuned: needed to re-resolve
    /// the station for banter selection as the playout loop advances.
    private var currentPackIDs: Set<String> = []
    /// Songs played since this station was tuned, drives the banter cadence.
    private var tracksSinceTune = 0
    /// Songs since the last spoken break. Alive cadence varies between one and
    /// two rather than marching on a fixed modulo.
    private var tracksSinceBanter = 0
    /// True while a spoken break is on air (so the finish handler knows to
    /// resume music rather than count another song).
    private var isPlayingBanter = false
    /// True while a station-format interstitial (for example pirate static)
    /// is on air between real broadcast items.
    private var isPlayingInterstitial = false
    /// A lock-screen pause is reversible. The in-app power/Quiet controls still
    /// call `stop`, which clears the station and removes Now Playing metadata.
    private var isPausedByRemoteControl = false
    /// A memory-pressure pause is also reversible, but only by the local-brain
    /// work lifecycle that caused it. User power/Quiet controls still win.
    private var isPausedForMemoryPressure = false
    /// Invalidates pending caption-only advances when the dial changes.
    private var playoutToken = UUID()
    /// Song queued to play once the current DJ break finishes.
    private var pendingTrack: RadioTrack?
    /// DJ break queued to play once an interstitial finishes.
    private var pendingBanter: RadioBanter?

    /// Optional legacy hook for the compact world snapshot. The app's pushed
    /// snapshot below also carries resolved world-event phases.
    var worldContextProvider: (() -> (grey: Int, festivalActive: Bool, pageContext: RadioPageContext))?

    /// Latest world snapshot pushed by the app (see `updateWorldState`). Takes
    /// precedence over `worldContextProvider`; both fall back to calm.
    private var liveWorld: (
        grey: Int,
        festivalActive: Bool,
        pageContext: RadioPageContext,
        activeWorldEvents: [ResolvedWorldEvent]
    )?
    /// The current score from the existing BookSessionDirector. Updating it
    /// never interrupts audio; it changes only the next playout decision.
    private var liveExperienceProgram: BookExperienceProgram?
    /// Fully authored issue breaks currently eligible under the shared content
    /// graph. They join the active station's ordinary playout bag and retire
    /// through the same receipt ledger when actually heard.
    private var liveAuthoredBanters: [ResolvedAuthoredRadioBanter] = []
    var authoredBanterIsCurrent: ((ResolvedAuthoredRadioBanter, Date) -> Bool)?
    private var knownAuthoredBanterIDs = Set<String>()


    /// Push the current world-state in. Cheap to call often (e.g. on appear, on
    /// tune, on scene-active): grey/festival change at most daily. `grey` is on
    /// the 0–100 scale the banter conditions use.
    func updateWorldState(
        grey: Int,
        festivalActive: Bool,
        pageContext: RadioPageContext = RadioPageContext(),
        activeWorldEvents: [ResolvedWorldEvent] = [],
        authoredBanters: [ResolvedAuthoredRadioBanter] = []
    ) {
        liveWorld = (max(0, min(100, grey)), festivalActive, pageContext, activeWorldEvents)
        liveAuthoredBanters = authoredBanters
        knownAuthoredBanterIDs.formUnion(authoredBanters.map { $0.authored.banter.id })
    }

    func updateExperienceProgram(_ program: BookExperienceProgram?) {
        guard let program, Date() < program.expiresAt else {
            liveExperienceProgram = nil
            return
        }
        liveExperienceProgram = program
    }

    private override init() { super.init() }

    func restore(state: RadioPlaybackState, unlockedPackIDs: Set<String>) {
        configureSystemNowPlayingIfNeeded()
        playback = state
        tracksSinceTune = 0
        tracksSinceBanter = 0
        activeStation = RadioStationRegistry.station(id: state.activeStationID, unlockedPackIDs: unlockedPackIDs)
        // Remember which station was last tuned for display, but do not resume
        // playback on launch: the dial stays silent until the reader tunes in.
        isPlaying = false
        if let station = activeStation, state.isTuned {
            activeTrack = selectTrack(for: station)
            statusLine = "\(station.displayFrequency) \(station.title): tap to tune in."
            sourceLine = "No broadcast is tuned."
        }
    }

    func tune(to station: RadioStation, unlockedPackIDs: Set<String>, persist: Bool = true) {
        configureAudioSession()
        configureSystemNowPlayingIfNeeded()
        silenceStatic()
        currentPackIDs = unlockedPackIDs
        tracksSinceTune = 0
        tracksSinceBanter = 0
        isPlayingBanter = false
        isPlayingInterstitial = false
        isPausedByRemoteControl = false
        isPausedForMemoryPressure = false
        isPlayingTuningNoise = false
        nowPlayingBanter = nil
        playoutToken = UUID()
        pendingTrack = nil
        pendingBanter = nil

        let track = selectTrack(for: station)
        isPlaying = true
        activeStation = station
        playback = RadioPlaybackState(
            activeStationID: station.id,
            startedAt: playback.activeStationID == station.id ? playback.startedAt ?? Date() : Date(),
            lastTunedAt: Date(),
            lastTrackID: track?.id,
            tuningNoise: 0,
            listening: playback.listening,
            recentBanterIDs: playback.activeStationID == station.id ? playback.recentBanterIDs : nil,
            recentTrackIDs: playback.activeStationID == station.id ? playback.recentTrackIDs : nil
        )
        // A real tune (not a silent restore) counts as listening today: the
        // substrate for listening constellations and held-station effects.
        if persist {
            playback.recordListening(stationID: station.id)
        }

        beginTrack(track, for: station)

        if persist {
            PlayerVault.shared.data.radio = playback
            PlayerVault.shared.save()
        }
    }

    /// Play one song. Real assets play once (numberOfLoops = 0) so the delegate
    /// can advance the playout loop and slip DJ breaks between songs; the
    /// procedural fallback still loops (no sequencing without bundled audio).
    private func beginTrack(_ track: RadioTrack?, for station: RadioStation) {
        isPlayingBanter = false
        isPlayingInterstitial = false
        nowPlayingBanter = nil
        currentReadAlong = nil
        player.stop()
        filePlayer?.stop()
        filePlayer = nil
        if station.id == OverheadSky.stationID, playOverhead(station) { return }
        silenceSky()

        if let track, let url = resolvedAudioURL(for: track) {
            do {
                let audioPlayer = try AVAudioPlayer(contentsOf: url)
                audioPlayer.numberOfLoops = 0
                audioPlayer.volume = station.id == "thornwave" ? 0.48 : 0.42
                audioPlayer.delegate = self
                audioPlayer.prepareToPlay()
                guard audioPlayer.play() else {
                    playProceduralFallback(for: station, track: track)
                    return
                }
                filePlayer = audioPlayer
                currentReadAlong = readAlong(forAudioURL: url, inline: track.lyrics)
                activeBuffer = nil
                activeTrack = track
                sourceLine = "Playing \(track.title) from local radio assets."
                updateSystemNowPlayingSong(track, station: station, duration: audioPlayer.duration)
                PlayerVault.shared.data.lastRadioTrackPlay = RadioTrackPlayReceipt(
                    stationID: station.id, trackID: track.id, startedAt: Date()
                )
                PlayerVault.shared.save()
            } catch {
                appLog.error("Radio asset failed: \(error.localizedDescription, privacy: .private)")
                playProceduralFallback(for: station, track: track)
            }
        } else {
            playProceduralFallback(for: station, track: track)
        }

        if let trackID = track?.id {
            playback.recordTrack(trackID, stationTrackIDs: station.tracks.map(\.id))
            recordExperienceBroadcast(
                stationID: station.id,
                kind: .track,
                itemID: trackID,
                candidateIDs: station.tracks.map(\.id)
            )
        }
        statusLine = "\(station.displayFrequency) \(station.title): \(track?.title ?? "broadcasting")."
    }

    // MARK: - Playout loop (songs interleaved with DJ breaks)

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in self.handlePlayoutItemFinished() }
    }

    private func handlePlayoutItemFinished() {
        guard isPlaying, let station = activeStation else { return }
        if isPlayingInterstitial {
            resumeAfterInterstitial(for: station)
            return
        }
        if isPlayingBanter {
            // A break just ended: play whatever song was queued behind it (an
            // intro's bound song, or the next in rotation) so the order holds.
            if shouldPlayInterstitial(for: station) {
                playInterstitial(for: station)
            } else {
                resumeAfterBanter(for: station)
            }
            return
        }
        // A song just ended. Look both ways: the song that just finished (for
        // outro transitions) and the song queued next (for intros).
        tracksSinceTune += 1
        tracksSinceBanter += 1
        let justFinishedID = activeTrack?.id
        let upcoming = selectNextTrack(for: station)
        let context = makeWorldContext(for: station)
        let currentIssueBanters = liveAuthoredBanters
            .filter { $0.authored.stationID == station.id && authoredBanterIsCurrent?($0, Date()) == true }
        let issueBanters = currentIssueBanters.map(\.authored.banter)
        let receipts = PlayerVault.shared.data.authoredContentReceipts ?? .empty
        let owedBanterIDs = Set(currentIssueBanters
            .filter { $0.isOwed(in: receipts, now: Date()) }
            .map(\.authored.banter.id))
        if RadioStationRegistry.shouldBanter(
            songsSinceLastBanter: tracksSinceBanter,
            state: playback,
            context: context,
            justFinishedTrackID: justFinishedID,
            upcomingTrackID: upcoming?.id,
            unlockedPackIDs: currentPackIDs,
            additionalBanters: issueBanters,
            owedBanterIDs: owedBanterIDs
        ),
           let banter = RadioStationRegistry.nextBanter(
                state: playback,
                context: context,
                unlockedPackIDs: currentPackIDs,
                additionalBanters: issueBanters,
                owedBanterIDs: owedBanterIDs,
                justFinishedTrackID: justFinishedID,
                upcomingTrackID: upcoming?.id
           ) {
            // Hold the upcoming song so it plays right after the break: this is
            // what makes an intro ("Coming up, Folktronica…") land on its song.
            pendingTrack = upcoming
            if shouldPlayExperienceSilence(for: station) {
                pendingBanter = banter
                playExperienceSilence(for: station)
            } else if shouldPlayInterstitial(for: station) {
                pendingBanter = banter
                playInterstitial(for: station)
            } else {
                playBanter(banter, for: station)
            }
        } else {
            if shouldPlayExperienceSilence(for: station) {
                pendingTrack = upcoming
                playExperienceSilence(for: station)
            } else if shouldPlayInterstitial(for: station) {
                pendingTrack = nil
                playInterstitial(for: station)
            } else {
                pendingTrack = nil
                beginTrack(upcoming, for: station)
            }
        }
    }

    private func shouldPlayExperienceSilence(for station: RadioStation) -> Bool {
        guard let program = liveExperienceProgram,
              program.nextBroadcastFunction == .release,
              !program.nextBroadcastIsAutonomous,
              program.broadcastReceipts.last?.kind != .silence else {
            return false
        }
        let seed = "\(program.seed)|silence|\(station.id)|\(playback.lastTrackID ?? "none")|\(tracksSinceTune)"
        return UInt(bitPattern: seed.stableHash) % 3 == 0
    }

    /// A short, authored absence between playout items. It never powers the
    /// station off or asks the reader to return; it simply lets a clean no or
    /// completed Page stop echoing for one measure.
    private func playExperienceSilence(for station: RadioStation) {
        nowPlayingBanter = nil
        currentReadAlong = nil
        isPlayingBanter = false
        isPlayingInterstitial = true
        statusLine = "\(station.displayFrequency) \(station.title): one empty measure."
        sourceLine = "The station leaves a little air between things."
        player.stop()
        filePlayer?.stop()
        filePlayer = nil
        recordExperienceBroadcast(
            stationID: station.id,
            kind: .silence,
            itemID: "one-empty-measure",
            candidateIDs: ["one-empty-measure"]
        )
        let token = playoutToken
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.5) { [weak self] in
            guard let self,
                  self.isPlaying,
                  self.isPlayingInterstitial,
                  self.playoutToken == token else { return }
            self.resumeAfterInterstitial(for: station)
        }
    }

    private func shouldPlayInterstitial(for station: RadioStation) -> Bool {
        station.interstitialAssetName.flatMap { resolvedAudioURL(forAssetName: $0) } != nil
    }

    private func playInterstitial(for station: RadioStation) {
        guard let asset = station.interstitialAssetName,
              let url = resolvedAudioURL(forAssetName: asset) else {
            resumeAfterInterstitial(for: station)
            return
        }
        nowPlayingBanter = nil
        currentReadAlong = nil
        isPlayingBanter = false
        isPlayingInterstitial = true
        statusLine = "\(station.displayFrequency) \(station.title): static between broadcasts."
        sourceLine = "On air: \(station.interstitialTitle ?? "Pirate static")."
        player.stop()
        filePlayer?.stop()
        filePlayer = nil

        do {
            let staticPlayer = try AVAudioPlayer(contentsOf: url)
            staticPlayer.numberOfLoops = 0
            staticPlayer.volume = 0.72
            staticPlayer.delegate = self
            staticPlayer.prepareToPlay()
            staticPlayer.play()
            filePlayer = staticPlayer
            recordExperienceBroadcast(
                stationID: station.id,
                kind: .interstitial,
                itemID: station.interstitialTitle ?? asset,
                candidateIDs: [station.interstitialTitle ?? asset]
            )
            updateSystemNowPlayingStatic(frequency: station.frequency)
        } catch {
            appLog.error("Radio interstitial failed: \(error.localizedDescription, privacy: .private)")
            resumeAfterInterstitial(for: station)
        }
    }

    private func resumeAfterInterstitial(for station: RadioStation) {
        isPlayingInterstitial = false
        if let banter = pendingBanter {
            pendingBanter = nil
            playBanter(banter, for: station)
        } else {
            resumeAfterBanter(for: station)
        }
    }

    private func playBanter(_ banter: RadioBanter, for station: RadioStation) {
        if knownAuthoredBanterIDs.contains(banter.id) {
            guard let resolved = liveAuthoredBanters.first(where: {
                $0.authored.stationID == station.id && $0.authored.banter.id == banter.id
            }), authoredBanterIsCurrent?(resolved, Date()) == true else {
                resumeAfterBanter(for: station)
                return
            }
        }
        playback.recordBanter(banter.id)
        recordExperienceBroadcast(
            stationID: station.id,
            kind: .banter,
            itemID: banter.id,
            candidateIDs: station.resolvedBanters.map(\.id)
                + liveAuthoredBanters.filter { $0.authored.stationID == station.id }.map(\.authored.banter.id)
        )
        tracksSinceBanter = 0
        nowPlayingBanter = banter
        currentReadAlong = banter.transcript ?? RadioReadAlong(text: banter.readerFacingCaption)
        isPlayingInterstitial = false
        statusLine = "\(station.displayFrequency) \(station.title): \(station.hostDisplayName) on air."
        player.stop()
        filePlayer?.stop()
        filePlayer = nil
        PlayerVault.shared.data.radio = playback
        func recordAuthoredPresentation(_ state: AuthoredContentReceiptState) {
            guard let resolved = liveAuthoredBanters.first(where: {
                $0.authored.stationID == station.id && $0.authored.banter.id == banter.id
            }) else { return }
            let repeats = resolved.content.atom.occurrence.kind == .repeatable
            let occurrenceID = repeats
                ? "radio-\(banter.id)-\(UUID().uuidString)"
                : resolved.occurrenceID
            var receipt = resolved.content.receipt(occurrenceID: occurrenceID, state: state, at: Date())
            // Frozen as it played, so a bound day can print what the dial said.
            receipt.printedBody = currentReadAlong?.text ?? banter.readerFacingCaption
            receipt.printedTitle = "\(station.displayFrequency) \(station.title)"
            PlayerVault.shared.data.authoredContentReceipts =
                (PlayerVault.shared.data.authoredContentReceipts ?? .empty).recording(receipt)
            if !repeats {
                liveAuthoredBanters.removeAll { $0.content.atom.id == resolved.content.atom.id }
            }
            PlayerVault.shared.save()
        }
        PlayerVault.shared.save()

        if let asset = banter.assetName, let url = resolvedAudioURL(forAssetName: asset) {
            do {
                let voice = try AVAudioPlayer(contentsOf: url)
                voice.numberOfLoops = 0
                voice.volume = 1.0
                voice.delegate = self
                voice.prepareToPlay()
                guard voice.play() else { throw CocoaError(.fileReadCorruptFile) }
                filePlayer = voice
                currentReadAlong = readAlong(forAudioURL: url, inline: banter.transcript)
                    ?? RadioReadAlong(text: banter.readerFacingCaption)
                recordAuthoredPresentation(.played)
                isPlayingBanter = true
                sourceLine = "On air: \(station.title): \(banter.category)."
                updateSystemNowPlayingBanter(banter, station: station, duration: voice.duration)
                return
            } catch {
                appLog.error("Banter asset failed: \(error.localizedDescription, privacy: .private)")
            }
        }
        // Caption-only (no audio yet): hold the line a beat, then resume music.
        // Audio cue times do not apply when only the written script is shown.
        currentReadAlong = RadioReadAlong(text: banter.transcript?.text ?? banter.readerFacingCaption)
        isPlayingBanter = false
        sourceLine = "On air: \(station.title): \(banter.category) (caption)."
        recordAuthoredPresentation(.delivered)
        let captionDuration = min(45.0, max(8.0, Double(banter.caption.split(whereSeparator: { $0.isWhitespace }).count) / 3.0))
        updateSystemNowPlayingBanter(banter, station: station, duration: captionDuration)
        let token = playoutToken
        DispatchQueue.main.asyncAfter(deadline: .now() + captionDuration) { [weak self] in
            guard let self, self.isPlaying, self.playoutToken == token else { return }
            self.resumeAfterBanter(for: station)
        }
    }

    #if DEBUG && targetEnvironment(simulator)
    /// Select a currently eligible authored break without waiting through a
    /// random playlist. Playout, audio validation and receipts remain normal.
    func rehearseMonthlyBanter(id: String) -> Bool {
        guard let resolved = liveAuthoredBanters.first(where: {
            $0.authored.banter.id == id
        }), authoredBanterIsCurrent?(resolved, Date()) == true,
              let station = RadioStationRegistry.station(id: resolved.authored.stationID,
                unlockedPackIDs: PackEntitlements.ownedPackIDs) else { return false }
        tune(to: station, unlockedPackIDs: PackEntitlements.ownedPackIDs)
        playBanter(resolved.authored.banter, for: station)
        return true
    }
    #endif

    /// After a DJ break, play the song held behind it (the intro's bound song or
    /// the next in rotation), then clear the hold.
    private func resumeAfterBanter(for station: RadioStation) {
        let track = pendingTrack ?? selectNextTrack(for: station)
        pendingTrack = nil
        pendingBanter = nil
        beginTrack(track, for: station)
    }

    func tune(stationID: String, unlockedPackIDs: Set<String>) {
        guard let station = RadioStationRegistry.station(id: stationID, unlockedPackIDs: unlockedPackIDs) else {
            statusLine = "That frequency isn't unlocked yet."
            return
        }
        tune(to: station, unlockedPackIDs: unlockedPackIDs)
        BookFeedback.radioLocked()
    }

    func tuneDial(frequency: Double, unlockedPackIDs: Set<String>) {
        if let station = RadioStationRegistry.tunedStation(to: frequency, unlockedPackIDs: unlockedPackIDs) {
            if activeStation?.id == station.id, isPlaying, !isPlayingTuningNoise { return }
            tune(to: station, unlockedPackIDs: unlockedPackIDs)
            BookFeedback.radioLocked()
        } else {
            let available = RadioStationRegistry.availableStations(unlockedPackIDs: unlockedPackIDs)
            playTuningNoise(
                frequency: frequency,
                proximity: RadioStationRegistry.staticProximity(at: frequency, in: available)
            )
        }
    }

    /// Static between stations. The first call powers the band; every call
    /// after that while the static holds only re-tunes the live voice, so a
    /// dragged dial is heard moving (and nothing is saved per tick).
    func playTuningNoise(frequency: Double, proximity: Double? = nil, persist: Bool = true) {
        if isPlaying, isPlayingTuningNoise, staticVoice.isOn, engine.isRunning {
            staticVoice.retune(dial: frequency, proximity: proximity ?? 0)
            refreshStaticWeather()
            catchPastSelfIfDue(proximity: proximity ?? 0)
            statusLine = String(format: "%.1f FM: static between stations.", frequency)
            sourceLine = staticSourceLine(for: frequency)
            return
        }
        let proximity = proximity ?? RadioStationRegistry.staticProximity(
            at: frequency,
            in: RadioStationRegistry.availableStations(unlockedPackIDs: PackEntitlements.ownedPackIDs)
        )
        configureAudioSession()
        configureSystemNowPlayingIfNeeded()
        currentPackIDs = []
        tracksSinceTune = 0
        tracksSinceBanter = 0
        isPlaying = true
        isPlayingBanter = false
        isPlayingInterstitial = false
        isPausedByRemoteControl = false
        isPausedForMemoryPressure = false
        isPlayingTuningNoise = true
        nowPlayingBanter = nil
        currentReadAlong = nil
        activeStation = nil
        activeTrack = nil
        pendingTrack = nil
        pendingBanter = nil
        playoutToken = UUID()

        let noise = min(1, max(0.18, abs(sin(frequency)) * 0.82))
        playback = RadioPlaybackState(
            activeStationID: nil,
            startedAt: nil,
            lastTunedAt: Date(),
            lastTrackID: nil,
            tuningNoise: noise,
            listening: playback.listening,
            recentBanterIDs: playback.recentBanterIDs,
            recentTrackIDs: playback.recentTrackIDs
        )
        statusLine = String(format: "%.1f FM: static between stations.", frequency)
        sourceLine = staticSourceLine(for: frequency)

        filePlayer?.stop()
        filePlayer = nil
        // A procedural station buffer must not keep sounding under the static.
        player.stop()
        activeBuffer = nil
        attachStaticIfNeeded()
        staticVoice.retune(dial: frequency, proximity: proximity)
        refreshStaticWeather(force: true)
        silenceSky()
        beginStaticSession()
        sourceLine = staticSourceLine(for: frequency)
        staticVoice.setOn(true)
        if !engine.isRunning {
            do {
                try engine.start()
            } catch {
                staticVoice.setOn(false)
                statusLine = "The static sparked but wouldn't hold: \(error.localizedDescription)"
                appLog.error("Radio static engine failed: \(error.localizedDescription, privacy: .private)")
                return
            }
        }

        if persist {
            PlayerVault.shared.data.radio = playback
            PlayerVault.shared.save()
        }
        updateSystemNowPlayingStatic(frequency: frequency)
    }

    func stop(persist: Bool = true) {
        silenceStatic()
        silenceSky()
        player.stop()
        filePlayer?.stop()
        filePlayer = nil
        activeBuffer = nil
        isPlaying = false
        isPlayingBanter = false
        isPlayingInterstitial = false
        isPausedByRemoteControl = false
        isPausedForMemoryPressure = false
        isPlayingTuningNoise = false
        nowPlayingBanter = nil
        currentReadAlong = nil
        tracksSinceTune = 0
        tracksSinceBanter = 0
        playoutToken = UUID()
        pendingTrack = nil
        pendingBanter = nil
        playback = .off
        activeStation = nil
        activeTrack = nil
        statusLine = "The dial is cold."
        sourceLine = "No broadcast is tuned."
        if persist {
            PlayerVault.shared.data.radio = playback
            PlayerVault.shared.save()
        }
        clearSystemNowPlaying()
    }

    func hapticTick() {
        BookFeedback.play(.select)
    }

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .default)
            try session.setActive(true)
        } catch {
            appLog.error("Radio audio session failed: \(error.localizedDescription, privacy: .private)")
        }
    }

    private func configureSystemNowPlayingIfNeeded() {
        #if canImport(MediaPlayer)
        guard !didConfigureRemoteCommands else {
            updateRemoteCommandAvailability()
            return
        }
        didConfigureRemoteCommands = true
        let commandCenter = MPRemoteCommandCenter.shared()
        commandCenter.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in _ = self?.resumeFromRemoteControl() }
            return .success
        }
        commandCenter.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in _ = self?.pauseFromRemoteControl() }
            return .success
        }
        commandCenter.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.toggleRemotePlayback() }
            return .success
        }
        commandCenter.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in _ = self?.skipToNextRadioItemFromRemoteControl() }
            return .success
        }
        commandCenter.previousTrackCommand.isEnabled = false
        commandCenter.changePlaybackPositionCommand.isEnabled = false
        commandCenter.skipForwardCommand.isEnabled = false
        commandCenter.skipBackwardCommand.isEnabled = false
        #if canImport(UIKit)
        UIApplication.shared.beginReceivingRemoteControlEvents()
        #endif
        updateRemoteCommandAvailability()
        #endif
    }

    private func pauseFromRemoteControl() -> Bool {
        guard isPlaying else { return false }
        systemNowPlayingPausedElapsed = currentSystemNowPlayingElapsed()
        filePlayer?.pause()
        if player.isPlaying {
            player.pause()
        }
        if isPlayingTuningNoise { silenceStatic() }
        if isPlayingSky { skyVoice.setOn(false) }
        isPlaying = false
        isPausedByRemoteControl = true
        isPausedForMemoryPressure = false
        statusLine = activeStation.map { "\($0.displayFrequency) \($0.title): paused." } ?? "Radio static paused."
        setSystemNowPlayingPlaybackRate(0)
        return true
    }

    private func resumeFromRemoteControl() -> Bool {
        guard isPausedByRemoteControl else { return false }
        guard resumePausedPlayback() else { return false }
        isPausedByRemoteControl = false
        statusLine = activeStation.map { "\($0.displayFrequency) \($0.title): on air." } ?? "Radio static on air."
        setSystemNowPlayingPlaybackRate(1)
        return true
    }

    @discardableResult
    func pauseForMemoryPressureDuringGeneration() -> Bool {
        guard isPlaying else { return false }
        systemNowPlayingPausedElapsed = currentSystemNowPlayingElapsed()
        filePlayer?.pause()
        if player.isPlaying {
            player.pause()
        }
        if isPlayingTuningNoise { silenceStatic() }
        if isPlayingSky { skyVoice.setOn(false) }
        isPlaying = false
        isPausedByRemoteControl = false
        isPausedForMemoryPressure = true
        statusLine = activeStation.map { "\($0.displayFrequency) \($0.title): paused while the local brain frees memory." } ?? "Radio static paused while the local brain frees memory."
        setSystemNowPlayingPlaybackRate(0)
        AppMemoryLedger.record("radio-paused-for-memory-pressure")
        return true
    }

    @discardableResult
    func resumeAfterMemoryPressureIfNeeded() -> Bool {
        guard isPausedForMemoryPressure else { return false }
        guard resumePausedPlayback() else { return false }
        isPausedForMemoryPressure = false
        statusLine = activeStation.map { "\($0.displayFrequency) \($0.title): on air." } ?? "Radio static on air."
        setSystemNowPlayingPlaybackRate(1)
        AppMemoryLedger.record("radio-resumed-after-memory-pressure")
        return true
    }

    private func resumePausedPlayback() -> Bool {
        configureAudioSession()
        if let elapsed = systemNowPlayingPausedElapsed {
            systemNowPlayingStartedAt = Date().addingTimeInterval(-elapsed)
        }
        systemNowPlayingPausedElapsed = nil
        if filePlayer == nil, nowPlayingBanter != nil, let station = activeStation {
            resumeAfterBanter(for: station)
        } else if let filePlayer {
            filePlayer.play()
        } else if isPlayingTuningNoise {
            attachStaticIfNeeded()
            refreshStaticWeather(force: true)
            staticVoice.setOn(true)
            if !engine.isRunning {
                do {
                    try engine.start()
                } catch {
                    staticVoice.setOn(false)
                    appLog.error("Radio static resume failed: \(error.localizedDescription, privacy: .private)")
                    return false
                }
            }
        } else if activeBuffer != nil {
            attachPlayerIfNeeded()
            if !engine.isRunning {
                do {
                    try engine.start()
                } catch {
                    appLog.error("Radio engine resume failed: \(error.localizedDescription, privacy: .private)")
                    return false
                }
            }
            player.play()
        } else if let station = activeStation {
            beginTrack(activeTrack ?? selectTrack(for: station), for: station)
        } else {
            return false
        }
        isPlaying = true
        return true
    }

    private func toggleRemotePlayback() {
        if isPlaying {
            _ = pauseFromRemoteControl()
        } else {
            _ = resumeFromRemoteControl()
        }
    }

    private func skipToNextRadioItemFromRemoteControl() -> Bool {
        guard let station = activeStation else { return false }
        configureAudioSession()
        configureSystemNowPlayingIfNeeded()
        pendingTrack = nil
        pendingBanter = nil
        isPlaying = true
        isPausedByRemoteControl = false
        isPausedForMemoryPressure = false
        isPlayingBanter = false
        isPlayingInterstitial = false
        tracksSinceTune += 1
        beginTrack(selectNextTrack(for: station), for: station)
        PlayerVault.shared.data.radio = playback
        PlayerVault.shared.save()
        return true
    }

    private func updateSystemNowPlayingSong(_ track: RadioTrack?, station: RadioStation, duration: TimeInterval?) {
        #if canImport(MediaPlayer)
        configureSystemNowPlayingIfNeeded()
        systemNowPlayingStartedAt = Date()
        systemNowPlayingPausedElapsed = nil
        systemNowPlayingDuration = duration ?? track?.durationSeconds.map(TimeInterval.init)

        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track?.title ?? station.title,
            MPMediaItemPropertyArtist: track?.artist ?? station.title,
            MPMediaItemPropertyAlbumTitle: "\(station.displayFrequency) \(station.title)",
            MPNowPlayingInfoPropertyIsLiveStream: duration == nil,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: 0,
            MPNowPlayingInfoPropertyPlaybackRate: 1,
            MPNowPlayingInfoPropertyDefaultPlaybackRate: 1,
            MPNowPlayingInfoPropertyMediaType: MPNowPlayingInfoMediaType.audio.rawValue
        ]
        if let duration = systemNowPlayingDuration, duration > 0 {
            info[MPMediaItemPropertyPlaybackDuration] = duration
        }
        if let artwork = makeRadioArtwork(title: station.title) {
            info[MPMediaItemPropertyArtwork] = artwork
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        MPNowPlayingInfoCenter.default().playbackState = .playing
        updateRemoteCommandAvailability()
        #endif
    }

    private func updateSystemNowPlayingBanter(_ banter: RadioBanter, station: RadioStation, duration: TimeInterval?) {
        #if canImport(MediaPlayer)
        configureSystemNowPlayingIfNeeded()
        systemNowPlayingStartedAt = Date()
        systemNowPlayingPausedElapsed = nil
        systemNowPlayingDuration = duration

        var info: [String: Any] = [
            MPMediaItemPropertyTitle: "DJ: \(station.hostDisplayName)",
            MPMediaItemPropertyArtist: station.title,
            MPMediaItemPropertyAlbumTitle: "\(station.displayFrequency) \(station.title)",
            MPMediaItemPropertyComments: currentReadAlong?.text ?? banter.readerFacingCaption,
            MPNowPlayingInfoPropertyIsLiveStream: duration == nil,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: 0,
            MPNowPlayingInfoPropertyPlaybackRate: 1,
            MPNowPlayingInfoPropertyDefaultPlaybackRate: 1,
            MPNowPlayingInfoPropertyMediaType: MPNowPlayingInfoMediaType.audio.rawValue
        ]
        if let duration, duration > 0 {
            info[MPMediaItemPropertyPlaybackDuration] = duration
        }
        if let artwork = makeRadioArtwork(title: station.hostDisplayName) {
            info[MPMediaItemPropertyArtwork] = artwork
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        MPNowPlayingInfoCenter.default().playbackState = .playing
        updateRemoteCommandAvailability()
        #endif
    }

    private func updateSystemNowPlayingStatic(frequency: Double) {
        #if canImport(MediaPlayer)
        configureSystemNowPlayingIfNeeded()
        systemNowPlayingStartedAt = Date()
        systemNowPlayingPausedElapsed = nil
        systemNowPlayingDuration = nil

        var info: [String: Any] = [
            MPMediaItemPropertyTitle: "Static between stations",
            MPMediaItemPropertyArtist: "ReEnchanted Radio",
            MPMediaItemPropertyAlbumTitle: String(format: "%.1f FM", frequency),
            MPMediaItemPropertyComments: sourceLine,
            MPNowPlayingInfoPropertyIsLiveStream: true,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: 0,
            MPNowPlayingInfoPropertyPlaybackRate: 1,
            MPNowPlayingInfoPropertyDefaultPlaybackRate: 1,
            MPNowPlayingInfoPropertyMediaType: MPNowPlayingInfoMediaType.audio.rawValue
        ]
        if let artwork = makeRadioArtwork(title: "Static") {
            info[MPMediaItemPropertyArtwork] = artwork
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        MPNowPlayingInfoCenter.default().playbackState = .playing
        updateRemoteCommandAvailability()
        #endif
    }

    private func setSystemNowPlayingPlaybackRate(_ rate: Double) {
        #if canImport(MediaPlayer)
        var info = MPNowPlayingInfoCenter.default().nowPlayingInfo ?? [:]
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = currentSystemNowPlayingElapsed()
        info[MPNowPlayingInfoPropertyPlaybackRate] = rate
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        MPNowPlayingInfoCenter.default().playbackState = rate == 0 ? .paused : .playing
        updateRemoteCommandAvailability()
        #endif
    }

    private func clearSystemNowPlaying() {
        #if canImport(MediaPlayer)
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        MPNowPlayingInfoCenter.default().playbackState = .stopped
        #if canImport(UIKit)
        currentRadioArtwork = nil
        #endif
        systemNowPlayingStartedAt = nil
        systemNowPlayingPausedElapsed = nil
        systemNowPlayingDuration = nil
        updateRemoteCommandAvailability()
        #endif
    }

    private func currentSystemNowPlayingElapsed() -> TimeInterval {
        if let filePlayer {
            return filePlayer.currentTime
        }
        if let paused = systemNowPlayingPausedElapsed {
            return paused
        }
        guard let startedAt = systemNowPlayingStartedAt else { return 0 }
        let elapsed = max(0, Date().timeIntervalSince(startedAt))
        if let duration = systemNowPlayingDuration, duration > 0 {
            return elapsed.truncatingRemainder(dividingBy: duration)
        }
        return elapsed
    }

    private func updateRemoteCommandAvailability() {
        #if canImport(MediaPlayer)
        let commandCenter = MPRemoteCommandCenter.shared()
        commandCenter.playCommand.isEnabled = isPausedByRemoteControl
        commandCenter.pauseCommand.isEnabled = isPlaying
        commandCenter.togglePlayPauseCommand.isEnabled = isPlaying || isPausedByRemoteControl
        commandCenter.nextTrackCommand.isEnabled = activeStation != nil
        commandCenter.previousTrackCommand.isEnabled = false
        commandCenter.changePlaybackPositionCommand.isEnabled = false
        commandCenter.skipForwardCommand.isEnabled = false
        commandCenter.skipBackwardCommand.isEnabled = false
        #endif
    }

    private func makeRadioArtwork(title: String) -> Any? {
        #if canImport(MediaPlayer) && canImport(UIKit)
        if let currentRadioArtwork, currentRadioArtwork.title == title {
            return currentRadioArtwork.artwork
        }
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 512, height: 512))
        let image = renderer.image { context in
            let rect = CGRect(x: 0, y: 0, width: 512, height: 512)
            UIColor(red: 0.05, green: 0.05, blue: 0.09, alpha: 1).setFill()
            context.fill(rect)
            UIColor(red: 0.96, green: 0.73, blue: 0.36, alpha: 1).setStroke()
            let outer = CGRect(x: 64, y: 64, width: 384, height: 384)
            UIBezierPath(ovalIn: outer).stroke()
            let icon = UIImage(systemName: "radio.fill")?
                .withTintColor(UIColor(red: 0.96, green: 0.73, blue: 0.36, alpha: 1), renderingMode: .alwaysOriginal)
            icon?.draw(in: CGRect(x: 166, y: 128, width: 180, height: 180))
            let paragraph = NSMutableParagraphStyle()
            paragraph.alignment = .center
            let attributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 34, weight: .bold),
                .foregroundColor: UIColor(red: 0.93, green: 0.88, blue: 0.76, alpha: 1),
                .paragraphStyle: paragraph
            ]
            let displayTitle = String(title.prefix(28))
            displayTitle.draw(in: CGRect(x: 46, y: 326, width: 420, height: 92), withAttributes: attributes)
        }
        let artwork = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
        currentRadioArtwork = (title, artwork)
        return artwork
        #else
        return nil
        #endif
    }

    private func attachPlayerIfNeeded() {
        guard !didAttachPlayer else { return }
        engine.attach(player)
        engine.connect(player, to: engine.mainMixerNode, format: makeFormat())
        didAttachPlayer = true
    }

    private func attachStaticIfNeeded() {
        guard staticNode == nil else { return }
        let format = makeFormat()
        let node = RadioStaticVoice.makeNode(for: staticVoice, format: format)
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
        staticNode = node
    }

    /// Read the believed sky onto the aerial. The outlook store is cached and
    /// already fades a forecast it no longer trusts, so a withdrawn or stale
    /// sky reads as a calm band. Re-read at most twice a minute while turning.
    private func refreshStaticWeather(force: Bool = false, now: Date = Date()) {
        if !force, let readAt = staticWeatherReadAt, now.timeIntervalSince(readAt) < 30 { return }
        staticWeatherReadAt = now
        staticWeather = RadioBandWeather.band(for: PaperSkyOutlookStore.load()?.sky(at: now))
        staticVoice.setWeather(staticWeather)
    }

    /// Fade the band out. When nothing else is using the engine, pause it so
    /// a silent static voice never keeps the audio hardware awake.
    private func silenceStatic() {
        guard staticNode != nil else { return }
        staticVoice.setOn(false)
        if !player.isPlaying, !isPlayingSky, engine.isRunning {
            engine.pause()
        }
    }

    // MARK: Overhead: the sky's own station

    private func attachSkyIfNeeded() -> Bool {
        if skyNode != nil { return true }
        guard skyVoice.loadBankIfNeeded() else {
            appLog.error("Overhead bank failed to load")
            return false
        }
        let format = makeFormat()
        let node = RadioSkyVoice.makeNode(for: skyVoice, format: format)
        engine.attach(node)
        engine.attach(skyRoom)
        engine.connect(node, to: skyRoom, format: format)
        engine.connect(skyRoom, to: engine.mainMixerNode, format: format)
        skyNode = node
        return true
    }

    /// Put the believed sky on the air. False only when the instruments are
    /// missing, so the caller can fall back to the procedural station tone.
    private func playOverhead(_ station: RadioStation) -> Bool {
        guard attachSkyIfNeeded() else { return false }
        silenceStatic()
        isPlayingTuningNoise = false
        activeBuffer = nil
        activeTrack = nil
        applyOverheadSky(force: true, station: station)
        skyVoice.setOn(true)
        isPlayingSky = true
        if !engine.isRunning {
            do {
                try engine.start()
            } catch {
                skyVoice.setOn(false)
                isPlayingSky = false
                statusLine = "\(station.displayFrequency) \(station.title): the sky sparked but wouldn't hold."
                appLog.error("Overhead engine failed: \(error.localizedDescription, privacy: .private)")
                return true
            }
        }
        sourceLine = station.signalLine
        skyRefreshTask?.cancel()
        skyRefreshTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(60))
                guard let self, self.isPlayingSky else { return }
                self.applyOverheadSky(force: false, station: station)
            }
        }
        return true
    }

    /// Re-read the believed sky; change composer, room and title only when
    /// what is playing actually changed.
    private func applyOverheadSky(force: Bool, station: RadioStation, now: Date = Date()) {
        let sky = PaperSkyOutlookStore.load()?.sky(at: now)
        let next = OverheadSky.from(sky)
        guard force || next != overheadSky else { return }
        overheadSky = next
        skyVoice.setSky(next, wind: sky?.wind ?? 0)
        let room = RadioSkyVoice.room(for: next)
        skyRoom.loadFactoryPreset(room.preset)
        skyRoom.wetDryMix = room.wet
        let playedBy = OverheadSky.playedBy(sky)
        statusLine = "\(station.displayFrequency) \(station.title): \(playedBy)"
        updateSystemNowPlayingOverhead(station: station, playedBy: playedBy)
    }

    private func silenceSky() {
        skyRefreshTask?.cancel()
        skyRefreshTask = nil
        guard isPlayingSky || skyVoice.isOn else { return }
        skyVoice.setOn(false)
        isPlayingSky = false
        if !player.isPlaying, !staticVoice.isOn, engine.isRunning {
            engine.pause()
        }
    }

    private func updateSystemNowPlayingOverhead(station: RadioStation, playedBy: String) {
        #if canImport(MediaPlayer)
        configureSystemNowPlayingIfNeeded()
        systemNowPlayingStartedAt = Date()
        systemNowPlayingPausedElapsed = nil
        systemNowPlayingDuration = nil
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: station.title,
            MPMediaItemPropertyArtist: playedBy,
            MPMediaItemPropertyAlbumTitle: "\(station.displayFrequency) FM",
            MPNowPlayingInfoPropertyIsLiveStream: true,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: 0,
            MPNowPlayingInfoPropertyPlaybackRate: 1,
            MPNowPlayingInfoPropertyDefaultPlaybackRate: 1,
            MPNowPlayingInfoPropertyMediaType: MPNowPlayingInfoMediaType.audio.rawValue
        ]
        if let artwork = makeRadioArtwork(title: station.title) {
            info[MPMediaItemPropertyArtwork] = artwork
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        MPNowPlayingInfoCenter.default().playbackState = .playing
        updateRemoteCommandAvailability()
        #endif
    }

    // MARK: The past in the static

    /// Fed from the archive by the view; small records only.
    func updatePastSelf(_ echoes: [RadioPastSelfEcho]) {
        pastSelfEchoes = echoes
    }

    /// Leaving a station starts a session. Now and then the band is given
    /// something of the reader's to carry: their voice if a kept memo is old
    /// enough, otherwise a few of their own words.
    private func beginStaticSession(now: Date = Date()) {
        staticSessionStartedAt = now
        staticEcho = nil
        staticEchoCaughtLine = nil
        staticEchoIsVoice = false
        guard !pastSelfEchoes.isEmpty, Double.random(in: 0..<1) < 0.34 else { return }
        let seed = Int.random(in: 0..<10_000)
        if let voiced = RadioPastSelf.pick(pastSelfEchoes, wantingVoice: true, seed: seed),
           let path = voiced.voicePath {
            staticEcho = voiced
            staticEchoIsVoice = true
            let pageID = voiced.pageID
            Task.detached(priority: .utility) { [weak self] in
                guard let samples = BookRadioManager.ghostSamples(path: path) else { return }
                await self?.acceptGhost(samples, for: pageID)
            }
        } else {
            staticEcho = RadioPastSelf.pick(pastSelfEchoes, wantingVoice: false, seed: seed)
        }
    }

    private func acceptGhost(_ samples: [Float], for pageID: String) {
        guard staticEcho?.pageID == pageID else { return }
        if !staticVoice.loadGhost(samples) { staticEchoIsVoice = false }
    }

    /// The band gives it up only near a station, where the almost-words
    /// already live, and only after a few seconds of listening.
    private func catchPastSelfIfDue(proximity: Double, now: Date = Date()) {
        guard let echo = staticEcho, staticEchoCaughtLine == nil, proximity >= 0.35,
              let started = staticSessionStartedAt, now.timeIntervalSince(started) >= 3 else { return }
        let seed = Int.random(in: 0..<10_000)
        if staticEchoIsVoice, staticVoice.hasGhost {
            staticVoice.playGhost()
            staticEchoCaughtLine = echo.quote.map { RadioPastSelf.caughtLine($0, isVoice: true, seed: seed) }
                ?? "That voice under the hiss is yours. It has been out there a while."
        } else if let quote = echo.quote {
            staticEchoCaughtLine = RadioPastSelf.caughtLine(quote, isVoice: false, seed: seed)
        } else {
            return
        }
        staticEcho = nil
    }

    /// The loudest few seconds of a kept memo, mono at the engine's rate.
    nonisolated static func ghostSamples(path: String, seconds: Double = 5.5) -> [Float]? {
        let url = URL(fileURLWithPath: path)
        guard let file = try? AVAudioFile(forReading: url) else { return nil }
        let source = file.processingFormat
        let frames = AVAudioFrameCount(min(Double(file.length), source.sampleRate * 60))
        guard frames > 0,
              let input = AVAudioPCMBuffer(pcmFormat: source, frameCapacity: frames),
              (try? file.read(into: input, frameCount: frames)) != nil,
              let target = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: 44_100, channels: 1, interleaved: false),
              let converter = AVAudioConverter(from: source, to: target) else { return nil }
        let capacity = AVAudioFrameCount(Double(input.frameLength) * 44_100 / source.sampleRate) + 1_024
        guard let output = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: capacity) else { return nil }
        // One buffer, fed once; the block runs synchronously inside convert.
        nonisolated(unsafe) let feed = input
        nonisolated(unsafe) var fed = false
        var error: NSError?
        converter.convert(to: output, error: &error) { _, status in
            if fed { status.pointee = .endOfStream; return nil }
            fed = true
            status.pointee = .haveData
            return feed
        }
        guard error == nil, let channel = output.floatChannelData?[0] else { return nil }
        let count = Int(output.frameLength)
        let window = min(count, Int(seconds * 44_100))
        guard window > 22_050 else { return nil }
        // Slide in half-second hops to the loudest stretch: speech, not the
        // breath before it.
        let hop = 22_050
        var best = 0
        var bestEnergy: Float = -1
        var start = 0
        while start + window <= count {
            var energy: Float = 0
            var index = start
            while index < start + window { energy += channel[index] * channel[index]; index += 8 }
            if energy > bestEnergy { bestEnergy = energy; best = start }
            start += hop
        }
        var samples = Array(UnsafeBufferPointer(start: channel + best, count: window))
        let peak = samples.reduce(Float(0)) { max($0, abs($1)) }
        guard peak > 0.001 else { return nil }
        let scale = 0.8 / peak
        for index in samples.indices { samples[index] *= scale }
        return samples
    }

    private func selectTrack(for station: RadioStation) -> RadioTrack? {
        let previous = playback.activeStationID == station.id ? playback.lastTrackID : nil
        return selectCuratedTrack(for: station, previousTrackID: previous, playTurn: 0)
    }

    /// Next song for the playout loop: score the station's candidates from the
    /// current time slot, prior track, and play turn so the broadcast feels
    /// curated rather than linear while still avoiding immediate repeats.
    private func selectNextTrack(for station: RadioStation) -> RadioTrack? {
        guard !station.tracks.isEmpty else { return nil }
        return selectCuratedTrack(for: station, previousTrackID: playback.lastTrackID, playTurn: tracksSinceTune)
    }

    private func selectCuratedTrack(for station: RadioStation, previousTrackID: String?, playTurn: Int, now: Date = Date()) -> RadioTrack? {
        let sameStation = playback.activeStationID == station.id
        let sessionDate = sameStation ? playback.startedAt ?? now : now
        return RadioStationRegistry.curatedTrack(
            station: station,
            previousTrackID: previousTrackID,
            recentTrackIDs: sameStation ? playback.recentTrackIDs ?? [] : [],
            playTurn: playTurn,
            context: makeWorldContext(for: station, now: now),
            sessionSeed: String(sessionDate.timeIntervalSince1970),
            now: now
        )
    }

    /// Snapshot of live world-state for banter conditions. Calendar components
    /// and the listening streak are derived here; the broader world arrives in
    /// the pushed snapshot above (with the legacy provider as a calm fallback).
    private func makeWorldContext(for station: RadioStation, now: Date = Date()) -> RadioWorldContext {
        let world: (grey: Int, festivalActive: Bool, pageContext: RadioPageContext, activeWorldEvents: [ResolvedWorldEvent])
        if let liveWorld {
            world = liveWorld
        } else if let legacy = worldContextProvider?() {
            world = (legacy.grey, legacy.festivalActive, legacy.pageContext, [])
        } else {
            world = (0, false, RadioPageContext(), [])
        }
        let calendar = Calendar.current
        return RadioWorldContext(
            timeOfDay: RadioWorldContext.band(for: now),
            grey: world.grey,
            festivalActive: world.festivalActive,
            listeningDays: playback.daysHeard(stationID: station.id),
            weekday: calendar.component(.weekday, from: now),
            month: calendar.component(.month, from: now),
            weekOfYear: calendar.component(.weekOfYear, from: now),
            now: now,
            pageContext: world.pageContext,
            activeWorldEvents: world.activeWorldEvents,
            experienceProgram: liveExperienceProgram
        )
    }

    private func recordExperienceBroadcast(
        stationID: String,
        kind: BookExperienceBroadcastKind,
        itemID: String,
        candidateIDs: [String],
        now: Date = Date()
    ) {
        guard var program = liveExperienceProgram, now < program.expiresAt else {
            liveExperienceProgram = nil
            return
        }
        program.recordBroadcast(
            stationID: stationID,
            kind: kind,
            itemID: itemID,
            candidateIDs: candidateIDs,
            at: now
        )
        liveExperienceProgram = program
        PlayerVault.shared.data.activeExperienceProgram = program
        PlayerVault.shared.save()
    }

    private func resolvedAudioURL(for track: RadioTrack) -> URL? {
        resolvedAudioURL(forAssetName: track.assetName)
    }

    private func resolvedAudioURL(forAssetName rawName: String?) -> URL? {
        guard let assetName = rawName?.trimmingCharacters(in: .whitespacesAndNewlines),
              !assetName.isEmpty else {
            return nil
        }
        if assetName.hasPrefix("/") {
            return MonthlyIssueDeliveryPolicy.managedAudioURL(
                forPath: assetName,
                hasMonthlyAccess: PackEntitlements.hasMonthlyContentPackAccess(in: PackEntitlements.ownedPackIDs),
                directory: MonthlyIssueDeliveryPolicy.managedContentDirectory()
            )
        }
        // Only successful bundle lookups are immutable. Managed monthly
        // audio still rechecks access above; downloaded files and misses
        // still go through the live filesystem below.
        if let cached = bundledAudioURLs[assetName] { return cached }
        let extensions = ["m4a", "mp3", "wav", "aac", "caf", "aiff"]
        // Bundled radio audio lives in the RadioAudio folder reference; fall back
        // to the bundle root for any loose resources.
        for ext in extensions {
            if let url = Bundle.main.url(forResource: assetName, withExtension: ext, subdirectory: "RadioAudio") {
                bundledAudioURLs[assetName] = url
                return url
            }
            if let url = Bundle.main.url(forResource: assetName, withExtension: ext) {
                bundledAudioURLs[assetName] = url
                return url
            }
        }
        guard let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else {
            return nil
        }
        let roots = [
            documents,
            documents.appendingPathComponent("Radio", isDirectory: true),
            documents.appendingPathComponent("RadioPacks", isDirectory: true)
        ]
        for root in roots {
            for ext in extensions {
                let url = root.appendingPathComponent(assetName).appendingPathExtension(ext)
                if FileManager.default.fileExists(atPath: url.path) {
                    return url
                }
            }
        }
        return nil
    }

    private func playProceduralFallback(for station: RadioStation, track: RadioTrack?) {
        isPlayingTuningNoise = false
        attachPlayerIfNeeded()
        let buffer = makeStationBuffer(for: station)
        activeBuffer = buffer
        activeTrack = track
        player.stop()
        player.scheduleBuffer(buffer, at: nil, options: [.loops])
        if !engine.isRunning {
            do {
                try engine.start()
            } catch {
                statusLine = "The station sparked but wouldn't hold: \(error.localizedDescription)"
                appLog.error("Radio engine failed: \(error.localizedDescription, privacy: .private)")
                return
            }
        }
        player.volume = station.id == "thornwave" ? 0.38 : 0.32
        player.play()
        sourceLine = track.map { "Procedural fallback for \($0.title). Drop \($0.assetName ?? $0.id).m4a into Radio to replace it." }
            ?? "Procedural fallback broadcast."
        updateSystemNowPlayingSong(track, station: station, duration: nil)
    }

    private func makeFormat() -> AVAudioFormat {
        AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 2)!
    }

    private func makeStationBuffer(for station: RadioStation) -> AVAudioPCMBuffer {
        let sampleRate = 44_100.0
        let duration = 10.0
        let frameCount = AVAudioFrameCount(sampleRate * duration)
        let format = makeFormat()
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount)!
        buffer.frameLength = frameCount
        let left = buffer.floatChannelData![0]
        let right = buffer.floatChannelData![1]
        let recipe = recipe(for: station.id)
        var noiseSeed = UInt64(abs(station.id.stableHash) + 1)
        for frame in 0..<Int(frameCount) {
            let t = Double(frame) / sampleRate
            let slow = sin(2 * .pi * recipe.slowHz * t)
            let shimmer = sin(2 * .pi * recipe.shimmerHz * t + slow * 0.8)
            let pulse = sin(2 * .pi * recipe.pulseHz * t)
            noiseSeed = noiseSeed &* 6364136223846793005 &+ 1442695040888963407
            let rawNoise = Double(Int64(bitPattern: noiseSeed) % 10_000) / 10_000.0
            let noise = (rawNoise - 0.5) * recipe.staticAmount
            let base = sin(2 * .pi * recipe.baseHz * t + shimmer * 0.03)
            let overtone = sin(2 * .pi * recipe.overtoneHz * t + pulse * 0.05)
            let sample = Float((base * recipe.baseGain) + (overtone * recipe.overtoneGain) + noise)
            left[frame] = sample
            right[frame] = Float(Double(sample) * 0.86 + shimmer * recipe.shimmerGain)
        }
        return buffer
    }

    private func staticSourceLine(for frequency: Double) -> String {
        if let caught = staticEchoCaughtLine { return caught }
        if let weatherLine = staticWeather.dialLine { return weatherLine }
        let lines = [
            "Static, page-rustle, and a voice ducking behind the wallpaper.",
            "A narrow-band hiss with something tapping from the other side.",
            "Between stations: silver noise, bent bells, almost-words.",
            "The dial is catching weather instead of music."
        ]
        let index = abs(Int((frequency * 10).rounded())) % lines.count
        return lines[index]
    }

    private func recipe(for stationID: String) -> (baseHz: Double, overtoneHz: Double, shimmerHz: Double, slowHz: Double, pulseHz: Double, baseGain: Double, overtoneGain: Double, shimmerGain: Double, staticAmount: Double) {
        switch stationID {
        case "mothlight-beats":
            return (146.83, 220.0, 1.4, 0.05, 0.11, 0.055, 0.030, 0.010, 0.010)
        case "thornwave":
            return (73.42, 146.83, 2.2, 0.033, 0.07, 0.060, 0.026, 0.008, 0.040)
        default: // fae-fi: bright and playful
            return (130.81, 261.63, 1.8, 0.041, 0.09, 0.050, 0.028, 0.010, 0.018)
        }
    }
}
#else
@Observable
@MainActor
final class BookRadioManager {
    static let shared = BookRadioManager()
    private(set) var playback = RadioPlaybackState.off
    private(set) var activeStation: RadioStation?
    private(set) var activeTrack: RadioTrack?
    private(set) var isPlaying = false
    private(set) var isPlayingTuningNoise = false
    private(set) var statusLine = "Audio playback is unavailable on this platform."
    private(set) var sourceLine = "No broadcast is tuned."
    private(set) var nowPlayingBanter: RadioBanter?
    private(set) var currentReadAlong: RadioReadAlong?
    var readAlongElapsed: TimeInterval { 0 }
    private(set) var isPlayingSky = false
    func updatePastSelf(_ echoes: [RadioPastSelfEcho]) {}
    private var isPausedForMemoryPressure = false
    private var liveExperienceProgram: BookExperienceProgram?
    private init() {}
    func updateWorldState(
        grey: Int,
        festivalActive: Bool,
        pageContext: RadioPageContext = RadioPageContext(),
        activeWorldEvents: [ResolvedWorldEvent] = [],
        authoredBanters: [ResolvedAuthoredRadioBanter] = []
    ) {}
    func updateExperienceProgram(_ program: BookExperienceProgram?) {
        liveExperienceProgram = program
    }
    func restore(state: RadioPlaybackState, unlockedPackIDs: Set<String>) { playback = state }
    func tune(stationID: String, unlockedPackIDs: Set<String>) {
        activeStation = RadioStationRegistry.station(id: stationID, unlockedPackIDs: unlockedPackIDs)
        activeTrack = activeStation?.tracks.first
        isPlaying = true
        isPlayingTuningNoise = false
        isPausedForMemoryPressure = false
        playback = RadioPlaybackState(activeStationID: stationID, startedAt: Date(), lastTunedAt: Date(), lastTrackID: activeStation?.tracks.first?.id)
        PlayerVault.shared.data.radio = playback
        PlayerVault.shared.save()
    }
    func tuneDial(frequency: Double, unlockedPackIDs: Set<String>) {
        if let station = RadioStationRegistry.tunedStation(to: frequency, unlockedPackIDs: unlockedPackIDs) {
            tune(stationID: station.id, unlockedPackIDs: unlockedPackIDs)
        } else {
            playTuningNoise(frequency: frequency)
        }
    }
    func playTuningNoise(frequency: Double, persist: Bool = true) {
        isPlaying = true
        isPlayingTuningNoise = true
        isPausedForMemoryPressure = false
        activeStation = nil
        activeTrack = nil
        nowPlayingBanter = nil
        playback = RadioPlaybackState(activeStationID: nil, lastTunedAt: Date(), tuningNoise: 1)
        statusLine = String(format: "%.1f FM: static between stations.", frequency)
        sourceLine = "Between stations: silver noise, bent bells, almost-words."
        if persist {
            PlayerVault.shared.data.radio = playback
            PlayerVault.shared.save()
        }
    }
    func stop(persist: Bool = true) {
        playback = .off
        activeStation = nil
        activeTrack = nil
        nowPlayingBanter = nil
        isPlaying = false
        isPlayingTuningNoise = false
        isPausedForMemoryPressure = false
        if persist {
            PlayerVault.shared.data.radio = playback
            PlayerVault.shared.save()
        }
    }
    @discardableResult
    func pauseForMemoryPressureDuringGeneration() -> Bool {
        guard isPlaying else { return false }
        isPlaying = false
        isPausedForMemoryPressure = true
        statusLine = "Radio paused while the local brain frees memory."
        AppMemoryLedger.record("radio-paused-for-memory-pressure")
        return true
    }
    @discardableResult
    func resumeAfterMemoryPressureIfNeeded() -> Bool {
        guard isPausedForMemoryPressure else { return false }
        isPlaying = true
        isPausedForMemoryPressure = false
        statusLine = activeStation.map { "\($0.displayFrequency) \($0.title): on air." } ?? "Radio static on air."
        AppMemoryLedger.record("radio-resumed-after-memory-pressure")
        return true
    }
    func hapticTick() {}
}
#endif

extension Notification.Name {
    static let localBrainDidWake = Notification.Name("localBrainDidWake")
    static let localBrainDidRest = Notification.Name("localBrainDidRest")
    static let localBrainWorkDidChange = Notification.Name("localBrainWorkDidChange")
    static let localBrainGenerationDidProgress = Notification.Name("localBrainGenerationDidProgress")
}

enum LocalBrainPresentation {
    case live
    case readingRoom
    /// A turn in a conversation the reader is already looking at. There is no
    /// paper to wait for and no reading room to open, so the gate adds neither.
    case conversation
}

struct LocalBrainWorkSnapshot {
    var isWorking: Bool
    var label: String?
    var promptCharacters: Int
    var queuedCount: Int
}

struct LocalBrainGenerationProgressSnapshot {
    var label: String
    var text: String
    var generatedCharacters: Int
    var promptTokens: Int?
    var generatedTokens: Int?
    var tokensPerSecond: Double?
    var isFinal: Bool
}

/// View-facing progress lives outside `ContentView`'s large value-state graph.
/// Gemma can publish several snapshots per second; keeping the latest snapshot
/// in this small observable lets only the wet-ink card redraw instead of
/// invalidating every shelf on the home screen. The text is stored verbatim.
@Observable
final class LocalBrainProgressViewState {
    private(set) var snapshot: LocalBrainGenerationProgressSnapshot?

    var preview: String? {
        guard let text = snapshot?.text else { return nil }
        let preview = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return preview.isEmpty ? nil : preview
    }

    var progressLine: String? {
        guard let snapshot else { return nil }
        var parts: [String] = []
        if let generatedTokens = snapshot.generatedTokens {
            parts.append("\(generatedTokens) tokens")
        } else if snapshot.generatedCharacters > 0 {
            parts.append("\(snapshot.generatedCharacters) chars")
        }
        if let tokensPerSecond = snapshot.tokensPerSecond {
            parts.append("\(String(format: "%.1f", tokensPerSecond)) tok/s")
        }
        if let promptTokens = snapshot.promptTokens {
            parts.append("\(promptTokens) prompt tokens")
        }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    func update(_ snapshot: LocalBrainGenerationProgressSnapshot) {
        self.snapshot = snapshot
    }

    func reset() {
        snapshot = nil
    }
}

/// Serializes the durable half of a keep away from the UI actor. The value
/// snapshots crossing this boundary are immutable copies; each operation gets
/// a fresh SwiftData context while the expensive container stays warm.
struct BookPersistenceWriteResult: @unchecked Sendable {
    let revision: UInt64
    let days: [BookDay]
    let storeReport: BookStore.Report
    let databaseReport: BookArchiveDatabase.Report
    let resurfacedPages: [BookPage]
    let returnedStackCards: [ReturnedStackCard]
    let usedFallbackStore: Bool
}

actor BookPersistenceWriter {
    static let shared = BookPersistenceWriter()

    private let database = BookDatabase.detachedDatabase()
    private var latestAcceptedRevision: UInt64 = 0

    func persist(
        revision: UInt64,
        day: BookDay,
        fallbackDays: [BookDay]
    ) throws -> BookPersistenceWriteResult? {
        // Calls originate in short-lived UI tasks. If a newer snapshot reaches
        // the actor first, never let an older full-archive write replace it.
        guard revision > latestAcceptedRevision else { return nil }
        latestAcceptedRevision = revision

        do {
            let databaseDays = try database.upsert(day, fallbackDays: fallbackDays)
            try BookStore.saveDays(databaseDays)
            return result(
                revision: revision,
                days: databaseDays,
                usedFallbackStore: false
            )
        } catch {
            // Keep the existing JSON fallback, but do its whole-archive encode
            // and atomic write here rather than stalling scrolling on MainActor.
            try BookStore.saveDays(fallbackDays)
            return result(
                revision: revision,
                days: fallbackDays,
                usedFallbackStore: true
            )
        }
    }

    /// Commits a migration/enrichment snapshot in one archive transaction.
    /// This avoids rewriting the whole JSON archive once per Page while still
    /// sharing the same monotonic revision gate as ordinary Keeps.
    func persistArchive(
        revision: UInt64,
        days: [BookDay]
    ) throws -> BookPersistenceWriteResult? {
        guard revision > latestAcceptedRevision else { return nil }
        latestAcceptedRevision = revision

        do {
            try database.saveDays(days)
            try BookStore.saveDays(days)
            return result(
                revision: revision,
                days: days,
                usedFallbackStore: false
            )
        } catch {
            try BookStore.saveDays(days)
            return result(
                revision: revision,
                days: days,
                usedFallbackStore: true
            )
        }
    }

    private func result(
        revision: UInt64,
        days: [BookDay],
        usedFallbackStore: Bool
    ) -> BookPersistenceWriteResult {
        let now = Date()
        return BookPersistenceWriteResult(
            revision: revision,
            days: days,
            storeReport: BookStore.report(for: days),
            databaseReport: database.report(for: days),
            resurfacedPages: (try? database.resurfacingCandidates(before: now, limit: 64)) ?? [],
            returnedStackCards: (try? database.returnedStacksCards(from: days, now: now, limit: 3)) ?? [],
            usedFallbackStore: usedFallbackStore
        )
    }
}

/// Gives an in-flight keep enough time to finish its atomic writes if the
/// reader backgrounds the app immediately after tapping Keep.
@MainActor
final class BookPersistenceBackgroundTask {
    #if canImport(UIKit)
    private var identifier: UIBackgroundTaskIdentifier = .invalid
    #endif

    init() {
        #if canImport(UIKit)
        identifier = UIApplication.shared.beginBackgroundTask(withName: "Keep Book page") { [weak self] in
            Task { @MainActor in self?.finish() }
        }
        #endif
    }

    func finish() {
        #if canImport(UIKit)
        guard identifier != .invalid else { return }
        UIApplication.shared.endBackgroundTask(identifier)
        identifier = .invalid
        #endif
    }
}

extension View {
    func keepsFocusedTextInputVisible() -> some View {
        modifier(FocusedTextInputVisibilityModifier())
    }
}

#if canImport(UIKit)
private weak var focusedTextInputCurrentResponder: UIResponder?

private struct FocusedTextInputVisibilityModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .scrollDismissesKeyboard(.interactively)
            .background(KeyboardDismissInteractionInstaller())
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { notification in
                UIApplication.shared.reenchantedEnableInteractiveKeyboardDismissal()
                adjustFocusedInput(for: notification)
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { notification in
                UIApplication.shared.reenchantedEnableInteractiveKeyboardDismissal()
                adjustFocusedInput(for: notification)
            }
            .onReceive(NotificationCenter.default.publisher(for: UITextField.textDidBeginEditingNotification)) { _ in
                UIApplication.shared.reenchantedEnableInteractiveKeyboardDismissal()
                adjustFocusedInputSoon()
            }
            .onReceive(NotificationCenter.default.publisher(for: UITextView.textDidBeginEditingNotification)) { _ in
                UIApplication.shared.reenchantedEnableInteractiveKeyboardDismissal()
                adjustFocusedInputSoon()
            }
    }

    private func adjustFocusedInput(for notification: Notification) {
        guard let keyboardFrame = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else {
            adjustFocusedInputSoon()
            return
        }

        let duration = notification.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? Double ?? 0.25
        let curve = notification.userInfo?[UIResponder.keyboardAnimationCurveUserInfoKey] as? UInt ?? 0
        let options = UIView.AnimationOptions(rawValue: curve << 16)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) {
            UIView.reenchantedScrollFirstResponderIntoView(
                keyboardFrame: keyboardFrame,
                duration: duration,
                options: options
            )
        }
    }

    private func adjustFocusedInputSoon() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            UIView.reenchantedScrollFirstResponderIntoView(
                keyboardFrame: nil,
                duration: 0.22,
                options: [.curveEaseOut]
            )
        }
    }
}

private struct KeyboardDismissInteractionInstaller: UIViewRepresentable {
    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> UIView {
        let view = UIView(frame: .zero)
        view.isUserInteractionEnabled = false
        DispatchQueue.main.async {
            context.coordinator.install(from: view)
        }
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        DispatchQueue.main.async {
            context.coordinator.install(from: uiView)
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        private weak var window: UIWindow?
        private weak var recognizer: UITapGestureRecognizer?

        func install(from view: UIView) {
            guard let window = view.window else { return }
            guard self.window !== window || recognizer == nil else {
                window.reenchantedEnableInteractiveKeyboardDismissal()
                return
            }

            if let recognizer {
                recognizer.view?.removeGestureRecognizer(recognizer)
            }

            let recognizer = UITapGestureRecognizer(target: self, action: #selector(didTapWindow(_:)))
            recognizer.cancelsTouchesInView = false
            recognizer.delaysTouchesBegan = false
            recognizer.delaysTouchesEnded = false
            recognizer.delegate = self
            window.addGestureRecognizer(recognizer)

            self.window = window
            self.recognizer = recognizer
            window.reenchantedEnableInteractiveKeyboardDismissal()
        }

        @objc private func didTapWindow(_ recognizer: UITapGestureRecognizer) {
            guard recognizer.state == .ended else { return }
            UIApplication.shared.reenchantedDismissKeyboard()
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            guard UIResponder.reenchantedCurrentFirstResponder() is UIView else { return false }
            return touch.view?.reenchantedIsTextInputOrDescendant != true
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            true
        }
    }
}

private extension UIResponder {
    @objc func reenchantedCaptureFirstResponder() {
        focusedTextInputCurrentResponder = self
    }

    static func reenchantedCurrentFirstResponder() -> UIResponder? {
        focusedTextInputCurrentResponder = nil
        UIApplication.shared.sendAction(
            #selector(UIResponder.reenchantedCaptureFirstResponder),
            to: nil,
            from: nil,
            for: nil
        )
        return focusedTextInputCurrentResponder
    }
}

extension UIApplication {
    /// The shake receiver may use an idle responder slot, but must never take
    /// focus from a text input (including one using a hardware keyboard).
    func reenchantedHasFocusedTextInput() -> Bool {
        UIResponder.reenchantedCurrentFirstResponder() is UIKeyInput
    }
}

private extension UIApplication {
    func reenchantedDismissKeyboard() {
        sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    func reenchantedEnableInteractiveKeyboardDismissal() {
        connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .forEach { $0.reenchantedEnableInteractiveKeyboardDismissal() }
    }
}

private extension UIView {
    static func reenchantedScrollFirstResponderIntoView(
        keyboardFrame: CGRect?,
        duration: TimeInterval,
        options: UIView.AnimationOptions
    ) {
        guard let responder = UIResponder.reenchantedCurrentFirstResponder() as? UIView,
              let window = responder.window,
              let scrollView = responder.reenchantedOuterScrollView else { return }

        let targetRect = scrollView
            .convert(responder.bounds, from: responder)
            .insetBy(dx: -8, dy: -14)
        var visibleRect = scrollView.bounds

        if let keyboardFrame {
            let keyboardInWindow = window.convert(keyboardFrame, from: nil)
            let keyboardInScrollView = scrollView.convert(keyboardInWindow, from: window)
            if keyboardInScrollView.minY < visibleRect.maxY {
                visibleRect.size.height = max(44, keyboardInScrollView.minY - visibleRect.minY - 18)
            }
        }

        guard !visibleRect.contains(targetRect) else { return }

        var offset = scrollView.contentOffset
        if targetRect.maxY > visibleRect.maxY {
            offset.y += targetRect.maxY - visibleRect.maxY
        }
        if targetRect.minY < visibleRect.minY {
            offset.y -= visibleRect.minY - targetRect.minY
        }

        let insets = scrollView.adjustedContentInset
        let minY = -insets.top
        let maxY = max(
            minY,
            scrollView.contentSize.height - visibleRect.height + insets.bottom
        )
        offset.y = min(max(offset.y, minY), maxY)

        UIView.animate(withDuration: duration, delay: 0, options: options) {
            scrollView.setContentOffset(offset, animated: false)
        }
    }

    var reenchantedOuterScrollView: UIScrollView? {
        var candidate = superview
        while let view = candidate {
            if let scrollView = view as? UIScrollView {
                return scrollView
            }
            candidate = view.superview
        }
        return self as? UIScrollView
    }

    var reenchantedIsTextInputOrDescendant: Bool {
        var candidate: UIView? = self
        while let view = candidate {
            if view is UITextField || view is UITextView || view is UISearchBar {
                return true
            }
            candidate = view.superview
        }
        return false
    }

    func reenchantedEnableInteractiveKeyboardDismissal() {
        if let scrollView = self as? UIScrollView {
            scrollView.keyboardDismissMode = .interactive
        }
        subviews.forEach { $0.reenchantedEnableInteractiveKeyboardDismissal() }
    }
}
#else
private struct FocusedTextInputVisibilityModifier: ViewModifier {
    func body(content: Content) -> some View { content }
}
#endif

enum AppMemoryLedger {
    /// When the first checkpoint of this process was taken. Every later line
    /// carries its distance from it, which turns the launch checkpoints already
    /// scattered along the opening into a readable timeline: how long the
    /// archive read took, and how long after it Book Today reached the reader.
    nonisolated(unsafe) private static var origin: UInt64?
    private static let originLock = NSLock()

    private static func millisecondsSinceFirstCheckpoint() -> Double {
        let now = DispatchTime.now().uptimeNanoseconds
        originLock.lock()
        let start = origin ?? now
        if origin == nil { origin = now }
        originLock.unlock()
        return Double(now - start) / 1_000_000
    }

    static func record(_ checkpoint: String) {
        let elapsed = millisecondsSinceFirstCheckpoint()
        let resident = residentBytes()
        let available = availableBytes()
        let message = String(
            format: "Memory checkpoint %@; at: %.0f ms; resident: %llu; available: %llu",
            checkpoint, elapsed, resident, available
        )
        appLog.info("\(message, privacy: .public)")
        print(message)
        LaunchBeat.event(checkpoint)
    }

    /// How many bytes this process may still allocate before iOS terminates it.
    /// Unlike a memory warning, this is readable *before* the app is in
    /// trouble, so the local brain can decline work it cannot afford instead of
    /// being killed partway through a page.
    static func availableBytes() -> UInt64 {
        #if canImport(UIKit)
        let available = os_proc_available_memory()
        return available > 0 ? UInt64(available) : 0
        #else
        return 0
        #endif
    }

    private static func residentBytes() -> UInt64 {
        var info = mach_task_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout<mach_task_basic_info>.size) / 4
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(mach_task_self_, task_flavor_t(MACH_TASK_BASIC_INFO), $0, &count)
            }
        }
        return result == KERN_SUCCESS ? UInt64(info.resident_size) : 0
    }
}

enum BraidingQuips {
    static let lines = [
        "I'm checking the corners for meaning.",
        "A small clerk in the margins has found a useful comma.",
        "Sorting bright fragments from dramatic lint.",
        "The page is warming its hands before it speaks.",
        "Listening for the sentence that has been hiding in the day.",
        "A ribbon is being tied around the ordinary.",
        "The ink is asking one follow-up question very quietly.",
        "Cross-referencing tea stains, weather, and courage.",
        "I'm refusing to hurry the delicate bit.",
        "A little wonder has been located under the floorboards.",
        "The margins are arguing over the best adjective.",
        "Almost there. The sentence has put on its shoes."
    ]
}

enum HealthKitBodyReader {
    enum ReaderError: LocalizedError {
        case unavailable
        case missingTypes
        case deniedOrEmpty

        var errorDescription: String? {
            switch self {
            case .unavailable:
                return "HealthKit isn't available on this device."
            case .missingTypes:
                return "This build couldn't prepare the requested HealthKit types."
            case .deniedOrEmpty:
                return "HealthKit didn't return enough body signal yet."
            }
        }
    }

    static var isAvailable: Bool {
        #if canImport(HealthKit)
        HKHealthStore.isHealthDataAvailable()
        #else
        false
        #endif
    }

    static func requestBodySignal() async throws -> BodySourceSignal {
        #if canImport(HealthKit)
        guard HKHealthStore.isHealthDataAvailable() else {
            throw ReaderError.unavailable
        }
        guard let stepType = HKQuantityType.quantityType(forIdentifier: .stepCount),
              let distanceType = HKQuantityType.quantityType(forIdentifier: .distanceWalkingRunning),
              let activeEnergyType = HKQuantityType.quantityType(forIdentifier: .activeEnergyBurned),
              let sleepType = HKCategoryType.categoryType(forIdentifier: .sleepAnalysis) else {
            throw ReaderError.missingTypes
        }

        let store = HKHealthStore()
        let optionalQuantityTypes: [HKQuantityType] = [
            .quantityType(forIdentifier: .heartRate),
            .quantityType(forIdentifier: .restingHeartRate),
            .quantityType(forIdentifier: .heartRateVariabilitySDNN),
            .quantityType(forIdentifier: .walkingHeartRateAverage),
            .quantityType(forIdentifier: .oxygenSaturation),
            .quantityType(forIdentifier: .respiratoryRate),
            .quantityType(forIdentifier: .bloodPressureSystolic),
            .quantityType(forIdentifier: .bloodPressureDiastolic),
            .quantityType(forIdentifier: .bloodGlucose),
            .quantityType(forIdentifier: .bodyMass),
            .quantityType(forIdentifier: .bodyMassIndex),
            .quantityType(forIdentifier: .dietaryEnergyConsumed),
            .quantityType(forIdentifier: .dietaryWater),
            .quantityType(forIdentifier: .dietaryProtein),
            .quantityType(forIdentifier: .dietaryCarbohydrates),
            .quantityType(forIdentifier: .dietaryFatTotal),
            .quantityType(forIdentifier: .dietaryFiber)
        ].compactMap(\.self)
        let readTypes = Set<HKObjectType>([stepType, distanceType, activeEnergyType, sleepType] + optionalQuantityTypes)
            .union(extraReadTypes())
        try await store.requestAuthorization(toShare: [], read: readTypes)

        async let steps = optionalQuantitySum(for: stepType, unit: .count(), store: store, daysBack: 1)
        async let distance = optionalQuantitySum(for: distanceType, unit: .meter(), store: store, daysBack: 1)
        async let energy = optionalQuantitySum(for: activeEnergyType, unit: .kilocalorie(), store: store, daysBack: 1)
        async let sleep = optionalSleepNight(for: sleepType, store: store)
        async let richerMetrics = optionalDoctorMetrics(store: store)

        let night = await sleep
        let stepCount = await steps
        let distanceMeters = await distance
        let activeKilocalories = await energy
        let metrics = await richerMetrics
        let extras = await optionalBodyExtras(store: store)
        // Health answers a "Don't Allow" with silence, not a refusal, so a
        // denial and an empty store look the same. Neither is a hard day:
        // `translate` used to read all zeros as LOW and told the reader their
        // body was "having a hard one".
        guard stepCount > 0 || distanceMeters > 0 || activeKilocalories > 0 || night.hours > 0
                || !metrics.isEmpty || extras.extras != nil || extras.lastWorkoutEndedAt != nil else {
            throw ReaderError.deniedOrEmpty
        }
        var signal = translate(
            steps: stepCount,
            distanceMeters: distanceMeters,
            activeKilocalories: activeKilocalories,
            sleepHours: night.hours,
            metrics: metrics
        )
        // The night itself, so a kept Page can say how long after waking (or
        // before sleeping) it was written. Kept off `metrics`, which reach
        // prompts and pages as display text.
        signal.sleepStart = night.start
        signal.sleepEnd = night.end
        signal.extras = extras.extras
        signal.lastWorkoutEndedAt = extras.lastWorkoutEndedAt
        return signal
        #else
        throw ReaderError.unavailable
        #endif
    }

    #if canImport(HealthKit)
    private static func optionalQuantitySum(
        for type: HKQuantityType,
        unit: HKUnit,
        store: HKHealthStore,
        daysBack: Int
    ) async -> Double {
        (try? await quantitySum(for: type, unit: unit, store: store, daysBack: daysBack)) ?? 0
    }

    /// The extra types noticing reads. Asked for with the rest; any the reader
    /// declines just stay blank.
    private static func extraReadTypes() -> Set<HKObjectType> {
        var types: [HKObjectType?] = [
            HKQuantityType.quantityType(forIdentifier: .flightsClimbed),
            HKQuantityType.quantityType(forIdentifier: .environmentalAudioExposure),
            HKCategoryType.categoryType(forIdentifier: .mindfulSession),
            HKObjectType.workoutType()
        ]
        if #available(iOS 17.0, *) { types.append(HKQuantityType.quantityType(forIdentifier: .timeInDaylight)) }
        if #available(iOS 18.0, *) { types.append(HKObjectType.stateOfMindType()) }
        return Set(types.compactMap(\.self))
    }

    private static func optionalBodyExtras(store: HKHealthStore) async -> (extras: BodyExtras?, lastWorkoutEndedAt: Date?) {
        let startOfDay = Calendar.current.startOfDay(for: Date())
        let today = HKQuery.predicateForSamples(withStart: startOfDay, end: Date())

        func statistic(_ identifier: HKQuantityTypeIdentifier, unit: HKUnit, options: HKStatisticsOptions) async -> Double? {
            guard let type = HKQuantityType.quantityType(forIdentifier: identifier) else { return nil }
            return await withCheckedContinuation { continuation in
                let query = HKStatisticsQuery(quantityType: type, quantitySamplePredicate: today, options: options) { _, result, _ in
                    let quantity = options.contains(.cumulativeSum) ? result?.sumQuantity() : result?.averageQuantity()
                    continuation.resume(returning: quantity?.doubleValue(for: unit))
                }
                store.execute(query)
            }
        }

        func samples(_ type: HKSampleType, predicate: NSPredicate?, limit: Int) async -> [HKSample] {
            await withCheckedContinuation { continuation in
                let sort = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)
                let query = HKSampleQuery(sampleType: type, predicate: predicate, limit: limit, sortDescriptors: [sort]) { _, results, _ in
                    continuation.resume(returning: results ?? [])
                }
                store.execute(query)
            }
        }

        var extras = BodyExtras()
        if #available(iOS 17.0, *) {
            extras.daylightMinutes = await statistic(.timeInDaylight, unit: .minute(), options: .cumulativeSum)
        }
        extras.flightsClimbed = await statistic(.flightsClimbed, unit: .count(), options: .cumulativeSum).map { Int($0) }
        extras.environmentDecibels = await statistic(
            .environmentalAudioExposure, unit: .decibelAWeightedSoundPressureLevel(), options: .discreteAverage
        )
        if let mindful = HKCategoryType.categoryType(forIdentifier: .mindfulSession) {
            let sessions = await samples(mindful, predicate: today, limit: HKObjectQueryNoLimit)
            let minutes = sessions.reduce(0) { $0 + $1.endDate.timeIntervalSince($1.startDate) } / 60
            extras.mindfulMinutes = minutes > 0 ? minutes : nil
        }
        var workoutEnded: Date?
        let weekAgo = HKQuery.predicateForSamples(withStart: Date().addingTimeInterval(-7 * 86_400), end: Date())
        if let workout = await samples(HKObjectType.workoutType(), predicate: weekAgo, limit: 1).first as? HKWorkout {
            extras.lastWorkout = Self.workoutName(workout.workoutActivityType)
            workoutEnded = workout.endDate
        }
        if #available(iOS 18.0, *) {
            if let mood = await samples(HKObjectType.stateOfMindType(), predicate: today, limit: 1).first as? HKStateOfMind {
                extras.loggedValence = mood.valence
            }
        }
        return (extras == BodyExtras() ? nil : extras, workoutEnded)
    }

    /// Plain names for the workouts people actually log; the rest are just "a workout".
    private static func workoutName(_ type: HKWorkoutActivityType) -> String {
        switch type {
        case .walking: return "walk"
        case .running: return "run"
        case .cycling: return "bike ride"
        case .swimming: return "swim"
        case .hiking: return "hike"
        case .yoga: return "yoga"
        case .dance: return "dance"
        case .traditionalStrengthTraining, .functionalStrengthTraining: return "strength workout"
        case .rowing: return "row"
        case .paddleSports: return "paddle"
        default: return "workout"
        }
    }

    private static func quantitySum(
        for type: HKQuantityType,
        unit: HKUnit,
        store: HKHealthStore,
        daysBack: Int
    ) async throws -> Double {
        let start = Calendar.current.date(byAdding: .day, value: -daysBack, to: Date()) ?? Date()
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date())

        return try await withCheckedThrowingContinuation { continuation in
            let query = HKStatisticsQuery(
                quantityType: type,
                quantitySamplePredicate: predicate,
                options: .cumulativeSum
            ) { _, result, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                continuation.resume(returning: result?.sumQuantity()?.doubleValue(for: unit) ?? 0)
            }
            store.execute(query)
        }
    }

    private struct SleepNight {
        var hours: Double
        var start: Date?
        var end: Date?
    }

    private static func optionalSleepNight(for type: HKCategoryType, store: HKHealthStore) async -> SleepNight {
        (try? await sleepNight(for: type, store: store)) ?? SleepNight(hours: 0)
    }

    private static func optionalDoctorMetrics(store: HKHealthStore) async -> [BodySourceSignal.Metric] {
        await withTaskGroup(of: BodySourceSignal.Metric?.self) { group in
            func addLatest(_ identifier: HKQuantityTypeIdentifier, label: String, unit: HKUnit, displayUnit: String, decimals: Int = 0) {
                guard let type = HKQuantityType.quantityType(forIdentifier: identifier) else { return }
                group.addTask {
                    await optionalLatestMetric(for: type, label: label, unit: unit, displayUnit: displayUnit, decimals: decimals, store: store)
                }
            }

            func addSum(_ identifier: HKQuantityTypeIdentifier, label: String, unit: HKUnit, displayUnit: String, daysBack: Int = 1, decimals: Int = 0) {
                guard let type = HKQuantityType.quantityType(forIdentifier: identifier) else { return }
                group.addTask {
                    let value = await optionalQuantitySum(for: type, unit: unit, store: store, daysBack: daysBack)
                    guard value > 0 else { return nil }
                    return BodySourceSignal.Metric(
                        id: identifier.rawValue,
                        label: label,
                        value: formatted(value, decimals: decimals),
                        unit: displayUnit,
                        kind: "sum"
                    )
                }
            }

            addLatest(.heartRate, label: "Heart rate", unit: HKUnit.count().unitDivided(by: .minute()), displayUnit: "bpm")
            addLatest(.restingHeartRate, label: "Resting heart rate", unit: HKUnit.count().unitDivided(by: .minute()), displayUnit: "bpm")
            addLatest(.heartRateVariabilitySDNN, label: "HRV", unit: .secondUnit(with: .milli), displayUnit: "ms")
            addLatest(.walkingHeartRateAverage, label: "Walking heart rate", unit: HKUnit.count().unitDivided(by: .minute()), displayUnit: "bpm")
            addLatest(.oxygenSaturation, label: "Oxygen saturation", unit: .percent(), displayUnit: "%", decimals: 1)
            addLatest(.respiratoryRate, label: "Respiratory rate", unit: HKUnit.count().unitDivided(by: .minute()), displayUnit: "/min", decimals: 1)
            addLatest(.bloodPressureSystolic, label: "Blood pressure systolic", unit: .millimeterOfMercury(), displayUnit: "mmHg")
            addLatest(.bloodPressureDiastolic, label: "Blood pressure diastolic", unit: .millimeterOfMercury(), displayUnit: "mmHg")
            addLatest(.bloodGlucose, label: "Blood glucose", unit: HKUnit.gramUnit(with: .milli).unitDivided(by: .literUnit(with: .deci)), displayUnit: "mg/dL")
            addLatest(.bodyMass, label: "Body mass", unit: .pound(), displayUnit: "lb", decimals: 1)
            addLatest(.bodyMassIndex, label: "BMI", unit: .count(), displayUnit: "", decimals: 1)
            addSum(.dietaryEnergyConsumed, label: "Dietary energy", unit: .kilocalorie(), displayUnit: "kcal")
            addSum(.dietaryWater, label: "Water", unit: .literUnit(with: .milli), displayUnit: "mL")
            addSum(.dietaryProtein, label: "Protein", unit: .gram(), displayUnit: "g")
            addSum(.dietaryCarbohydrates, label: "Carbohydrates", unit: .gram(), displayUnit: "g")
            addSum(.dietaryFatTotal, label: "Fat", unit: .gram(), displayUnit: "g")
            addSum(.dietaryFiber, label: "Fiber", unit: .gram(), displayUnit: "g")
            var metrics: [BodySourceSignal.Metric] = []
            for await metric in group {
                if let metric {
                    metrics.append(metric)
                }
            }
            return metrics.sorted { $0.label < $1.label }
        }
    }

    private static func optionalLatestMetric(
        for type: HKQuantityType,
        label: String,
        unit: HKUnit,
        displayUnit: String,
        decimals: Int,
        store: HKHealthStore
    ) async -> BodySourceSignal.Metric? {
        guard let sample = try? await latestQuantitySample(for: type, store: store),
              sample.quantity.doubleValue(for: unit) > 0 else {
            return nil
        }
        return BodySourceSignal.Metric(
            id: type.identifier,
            label: label,
            value: formatted(sample.quantity.doubleValue(for: unit), decimals: decimals),
            unit: displayUnit,
            kind: "latest",
            observedAt: sample.endDate
        )
    }

    private static func latestQuantitySample(for type: HKQuantityType, store: HKHealthStore) async throws -> HKQuantitySample? {
        let start = Calendar.current.date(byAdding: .day, value: -30, to: Date()) ?? Date()
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date())
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)
        return try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(sampleType: type, predicate: predicate, limit: 1, sortDescriptors: [sort]) { _, samples, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                continuation.resume(returning: (samples as? [HKQuantitySample])?.first)
            }
            store.execute(query)
        }
    }

    private static func formatted(_ value: Double, decimals: Int) -> String {
        String(format: "%.\(decimals)f", value)
    }

    private static func sleepNight(for type: HKCategoryType, store: HKHealthStore) async throws -> SleepNight {
        let start = Calendar.current.date(byAdding: .day, value: -1, to: Date()) ?? Date()
        let predicate = HKQuery.predicateForSamples(withStart: start, end: Date())
        let asleepValues: Set<Int> = [
            HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue,
            HKCategoryValueSleepAnalysis.asleepCore.rawValue,
            HKCategoryValueSleepAnalysis.asleepDeep.rawValue,
            HKCategoryValueSleepAnalysis.asleepREM.rawValue
        ]

        return try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: type,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: nil
            ) { _, samples, error in
                if let error {
                    continuation.resume(throwing: error)
                    return
                }
                let asleep = (samples as? [HKCategorySample] ?? []).filter { asleepValues.contains($0.value) }
                let seconds = asleep.reduce(0) { $0 + $1.endDate.timeIntervalSince($1.startDate) }
                continuation.resume(returning: SleepNight(
                    hours: seconds / 3600,
                    start: asleep.map(\.startDate).min(),
                    end: asleep.map(\.endDate).max()
                ))
            }
            store.execute(query)
        }
    }
    #endif

    private static func translate(
        steps: Double,
        distanceMeters: Double,
        activeKilocalories: Double,
        sleepHours: Double,
        metrics: [BodySourceSignal.Metric]
    ) -> BodySourceSignal {
        let status: String
        let score: Int
        let phrase: String

        if sleepHours > 0, sleepHours < 5 {
            status = "WATCH"
            score = 30
            phrase = "I've softened the room today; the body asked for fewer sharp edges and a slower kind of courage."
        } else if steps < 900 && activeKilocalories < 120 {
            status = "LOW"
            score = 34
            phrase = "The lamps are low in the stacks. This looks like a day for small thresholds, warm fuel, and no heroic errands."
        } else if steps > 5_500 || distanceMeters > 3_500 {
            status = "BRIGHT"
            score = 76
            phrase = "There's motion in the margins. I can feel the day has had footsteps in it."
        } else {
            status = "STEADY"
            score = 58
            phrase = "The body page is steady enough for ordinary magic: a little movement, a little rest, and one honest page."
        }

        let baseMetrics: [BodySourceSignal.Metric] = [
            BodySourceSignal.Metric(id: "stepCount", label: "Steps", value: formatted(steps, decimals: 0), kind: "sum"),
            BodySourceSignal.Metric(id: "distanceWalkingRunning", label: "Distance", value: formatted(distanceMeters / 1_609.344, decimals: 2), unit: "mi", kind: "sum"),
            BodySourceSignal.Metric(id: "activeEnergyBurned", label: "Active energy", value: formatted(activeKilocalories, decimals: 0), unit: "kcal", kind: "sum"),
            BodySourceSignal.Metric(id: "sleepAnalysis", label: "Sleep", value: formatted(sleepHours, decimals: 1), unit: "h", kind: "category")
        ].filter { Double($0.value) ?? 0 > 0 }

        return BodySourceSignal(status: status, score: score, phrase: phrase, metrics: baseMetrics + metrics)
    }
}

/// The Book asks, in its own words, before iOS asks for location on a keep.
///
/// A Keep notes where the page happened and what the sky was doing. The first
/// time that needs the location door, iOS's prompt used to appear with no
/// warning the moment a page was kept. Now the Book says why first; iOS asks
/// only after the reader says yes. "Not now" rests three days, and nothing is
/// asked again once iOS has an answer either way.
enum KeepPlaceAsk {
    static let declinedAtKey = "keepPlaceAskDeclinedAt"
    static let rest: TimeInterval = 3 * 24 * 3600

    static var needsToAsk: Bool {
        #if canImport(CoreLocation)
        CLLocationManager.locationServicesEnabled()
            && CLLocationManager().authorizationStatus == .notDetermined
        #else
        false
        #endif
    }

    static func isResting(key: String = declinedAtKey, now: Date = Date(), defaults: UserDefaults = .standard) -> Bool {
        let declinedAt = defaults.double(forKey: key)
        guard declinedAt > 0 else { return false }
        return now.timeIntervalSince1970 - declinedAt < rest
    }

    static let title = "Can I write down where we are?"
    static let message = "When you keep a page, I'd like to note where it happened and what the sky was doing: home, a place you've named, rain that afternoon. iOS will ask you next. You can say no and keep writing."

    /// Shows the Book's question once the keep has settled, and reports the
    /// reader's answer. True means: go on, let iOS ask.
    /// The Bleed's weather box asks the same question its own way, when the
    /// reader opens the paper and the sky isn't known yet.
    static let paperTitle = "Can I put your sky in the paper?"
    static let paperMessage = "The paper has a weather box. To fill it with your real sky I need to know roughly where you are. iOS will ask you next. Say no and the box stays empty."

    /// The Bleed's timetable asks for the calendar the same way, once.
    static let calendarTitle = "Can your appointments go in the paper?"
    static var calendarMessage: String {
        "Penny prints a little timetable of your day. To fill it I'd read your calendar. Nothing leaves this \(BookDevice.noun). iOS will ask you next. Say no and the timetable stays blank."
    }
    static let calendarDeclinedAtKey = "bleedCalendarAskDeclinedAt"

    /// The Body tab used to open Apple's Health sheet cold, on first touch.
    static let healthTitle = "Can I feel how your body's doing?"
    static let healthMessage = "Steps, sleep, that sort of thing, from Health. I turn it into one small thing to try. iOS will ask you next. Say no and you can just tell me how you are."
    static let healthDeclinedAtKey = "bodyHealthAskDeclinedAt"

    @MainActor
    static func offer(
        title: String = KeepPlaceAsk.title,
        message: String = KeepPlaceAsk.message,
        after delay: Duration = .seconds(1.2),
        restKey: String = KeepPlaceAsk.declinedAtKey,
        unprompted: Bool = false
    ) async -> Bool {
        #if canImport(UIKit)
        guard !isResting(key: restKey) else { return false }
        // The kept leaf is still flying away; an alert presented on a
        // controller that is mid-dismissal is silently dropped.
        try? await Task.sleep(for: delay)
        // A question nobody tapped for never lands over something the reader
        // is in the middle of: it waits for the desk to be in front and their
        // hands to be still. A reader who never pauses isn't asked this time,
        // and isn't marked as declined.
        if unprompted {
            guard await ReaderTouchClock.waitForStillness() else { return false }
        }
        return await withCheckedContinuation { continuation in
            let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "Not now", style: .cancel) { _ in
                UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: restKey)
                continuation.resume(returning: false)
            })
            alert.addAction(UIAlertAction(title: "Yes, you can", style: .default) { _ in
                continuation.resume(returning: true)
            })
            let root = UIApplication.shared.connectedScenes
                .compactMap { ($0 as? UIWindowScene)?.keyWindow?.rootViewController }
                .first
            var presenter = root
            while let presented = presenter?.presentedViewController, !presented.isBeingDismissed {
                presenter = presented
            }
            guard let presenter else {
                continuation.resume(returning: false)
                return
            }
            presenter.present(alert, animated: true)
        }
        #else
        return false
        #endif
    }
}

/// One start of the app. The desk reshuffles on every start; a live monthly
/// story scene claims its chair again on each one.
enum AppLaunch {
    static let id = String(UUID().uuidString.prefix(8))
}

#if canImport(UIKit)
/// When the reader last touched the screen, kept by a recognizer that sees
/// every touch and claims none, so a question the Book wants to ask can wait
/// for a pause instead of landing under a finger.
@MainActor
enum ReaderTouchClock {
    private(set) static var lastTouch = Date.distantPast
    private static var watchedWindows: [ObjectIdentifier] = []

    private final class Watcher: UIGestureRecognizer {
        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            ReaderTouchClock.lastTouch = Date()
            state = .failed
        }
    }

    private static var keyWindow: UIWindow? {
        UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow }
            .first
    }

    static func watch() {
        guard let window = keyWindow, !watchedWindows.contains(ObjectIdentifier(window)) else { return }
        let watcher = Watcher(target: nil, action: nil)
        watcher.cancelsTouchesInView = false
        watcher.delaysTouchesBegan = false
        watcher.delaysTouchesEnded = false
        window.addGestureRecognizer(watcher)
        watchedWindows.append(ObjectIdentifier(window))
        // Nothing is known about the reader's hands before now.
        lastTouch = Date()
    }

    /// True once nothing is presented over the desk and no touch has landed
    /// for `quiet`; false if that never happens within `limit`.
    static func waitForStillness(quiet: TimeInterval = 2.5, limit: TimeInterval = 90) async -> Bool {
        watch()
        let deadline = Date().addingTimeInterval(limit)
        while Date() < deadline {
            let deskInFront = keyWindow?.rootViewController?.presentedViewController == nil
            if deskInFront, Date().timeIntervalSince(lastTouch) >= quiet { return true }
            try? await Task.sleep(for: .milliseconds(400))
        }
        return false
    }
}
#endif

enum WeatherLocationReader {
    enum ReaderError: LocalizedError {
        case unavailable
        case denied
        case noLocation
        case badResponse

        var errorDescription: String? {
            switch self {
            case .unavailable:
                return "Location isn't available in this build."
            case .denied:
                return "Location permission is needed to read local weather and nearby Anchors."
            case .noLocation:
                return "The device didn't return a location yet."
            case .badResponse:
                return "Open-Meteo didn't return a readable forecast."
            }
        }
    }

    static var isAvailable: Bool {
        #if canImport(CoreLocation)
        CLLocationManager.locationServicesEnabled()
        #else
        false
        #endif
    }

    static func requestWeatherSignal() async throws -> WeatherSourceSignal {
        #if canImport(CoreLocation)
        guard CLLocationManager.locationServicesEnabled() else {
            throw ReaderError.unavailable
        }

        let location = try await OneShotLocationReader.requestLocation(
            desiredAccuracy: kCLLocationAccuracyThreeKilometers
        )
        try Task.checkCancellation()
        AppMemoryLedger.record("weather-location-ready")
        return try await weatherSignal(for: location.coordinate)
        #else
        throw ReaderError.unavailable
        #endif
    }

    /// Reuses a coordinate already obtained for the shared real-world context
    /// pass, so weather, Anchors, and nearby-place scouting do not each wake GPS.
    static func weatherSignal(latitude: Double, longitude: Double) async throws -> WeatherSourceSignal {
        #if canImport(CoreLocation)
        return try await weatherSignal(for: CLLocationCoordinate2D(
            latitude: latitude,
            longitude: longitude
        ))
        #else
        throw ReaderError.unavailable
        #endif
    }

    #if canImport(CoreLocation)
    fileprivate static func weatherSignal(for coordinate: CLLocationCoordinate2D) async throws -> WeatherSourceSignal {
        // The sea, the air and the aurora ride along with the forecast. Each is
        // optional: a failure leaves that reading blank, never the weather.
        async let sea = OpenMeteoExtras.sea(at: coordinate)
        async let air = OpenMeteoExtras.air(at: coordinate)
        async let kp = OpenMeteoExtras.planetaryK()
        let weather = try await OpenMeteoClient.forecast(for: coordinate)
        let temperature = weather.currentTemperature
        let condition = WeatherCode.describe(weather.current.weatherCode)
        let forecast = weather.todayForecast.map { daily in
            "\(WeatherCode.describe(daily.weatherCode)), high \(daily.highTemperature), low \(daily.lowTemperature)"
        }
        let phrase = [
            "Current: \(condition), \(temperature)",
            forecast.map { "Forecast: \($0)" }
        ].compactMap(\.self).joined(separator: " | ")

        var signal = WeatherSourceSignal(
            phrase: phrase,
            source: "Open-Meteo",
            currentTemperature: temperature,
            forecast: forecast,
            conditionSymbolName: WeatherCode.symbolName(weather.current.weatherCode),
            // Stamped with the moment it was read, not the moment it is drawn.
            // The leaf fades the sky out as this ages; a reading that carried
            // no time would claim to be forever current.
            skyOutlook: weather.skyOutlook(readAt: Date()),
            measurements: weather.measurements(readAt: Date())
        )
        signal.sea = await sea
        signal.air = await air
        signal.kpIndex = await kp
        return signal
    }
    #endif
}

enum AnchorLocationReader {
    enum ReaderError: LocalizedError {
        case unavailable
        case denied
        case noLocation

        var errorDescription: String? {
            switch self {
            case .unavailable:
                return "Location isn't available in this build."
            case .denied:
                return "Location permission is needed to check nearby Anchors."
            case .noLocation:
                return "The device didn't return a location yet."
            }
        }
    }

    static var isAvailable: Bool {
        #if canImport(CoreLocation)
        CLLocationManager.locationServicesEnabled()
        #else
        false
        #endif
    }

    static func requestLocation() async throws -> (latitude: Double, longitude: Double) {
        #if canImport(CoreLocation)
        guard CLLocationManager.locationServicesEnabled() else {
            throw ReaderError.unavailable
        }
        let location = try await OneShotLocationReader.requestLocation(
            desiredAccuracy: kCLLocationAccuracyHundredMeters
        )
        return (location.coordinate.latitude, location.coordinate.longitude)
        #else
        throw ReaderError.unavailable
        #endif
    }

    /// Anchor creation needs a fresh fix because a hundred stale meters can
    /// turn the cafe underfoot into the shop across the road. The Maps result
    /// still remains a guess until the reader confirms it.
    static func requestAnchoringLocation() async throws -> (latitude: Double, longitude: Double) {
        #if canImport(CoreLocation)
        guard CLLocationManager.locationServicesEnabled() else {
            throw ReaderError.unavailable
        }
        let location = try await OneShotLocationReader.requestLocation(
            desiredAccuracy: kCLLocationAccuracyNearestTenMeters,
            reuseRecentLocation: false
        )
        return (location.coordinate.latitude, location.coordinate.longitude)
        #else
        throw ReaderError.unavailable
        #endif
    }
}

/// The small piece of live context a nightly braid needs. It deliberately
/// carries no coordinates into the page: GPS is used once to recognize a saved
/// place (such as Home), a nearby Anchor, or a coarse locality, and to fetch the
/// local sky.
struct NightlyBraidLiveContext: Equatable {
    var locationLabel: String
    var weather: WeatherSourceSignal?
    var latitude: Double
    var longitude: Double
    var anchorProximity: AnchorProximity?
}

enum NightlyBraidContextReader {
    static func request(anchors: [AnchorRecord]) async throws -> NightlyBraidLiveContext {
        #if canImport(CoreLocation)
        guard CLLocationManager.locationServicesEnabled() else {
            throw AnchorLocationReader.ReaderError.unavailable
        }

        let location = try await OneShotLocationReader.requestLocation(
            desiredAccuracy: kCLLocationAccuracyHundredMeters
        )
        let latitude = location.coordinate.latitude
        let longitude = location.coordinate.longitude
        let knownPlace = CompassPlaceMemory.nearestKnownPlace(latitude: latitude, longitude: longitude)
        let anchorProximity = AnchorRegistry.nearestAnchor(
            to: latitude,
            longitude: longitude,
            anchors: anchors
        )

        async let weather = try? WeatherLocationReader.weatherSignal(for: location.coordinate)
        async let coarseLocality = coarseLocality(for: location)
        let resolvedWeather = await weather
        let resolvedLocality = await coarseLocality
        let locationLabel = knownPlace?.name.nonEmpty
            ?? anchorProximity?.anchor.name.nonEmpty
            ?? resolvedLocality
            ?? "Current place"

        return NightlyBraidLiveContext(
            locationLabel: locationLabel,
            weather: resolvedWeather,
            latitude: latitude,
            longitude: longitude,
            anchorProximity: anchorProximity
        )
        #else
        throw AnchorLocationReader.ReaderError.unavailable
        #endif
    }

    #if canImport(CoreLocation)
    private static func coarseLocality(for location: CLLocation) async -> String? {
        let geocoder = CLGeocoder()
        guard let placemark = try? await geocoder.reverseGeocodeLocation(location).first else {
            return nil
        }
        if let locality = placemark.locality?.nonEmpty {
            return locality
        }
        return placemark.subLocality?.nonEmpty
            ?? placemark.administrativeArea?.nonEmpty
    }
    #endif
}

#if canImport(CoreLocation)
/// The free extras beside the forecast: Open-Meteo's marine and air-quality
/// endpoints, and NOAA's planetary K-index. Read with the weather, never at a
/// keep; every failure is a blank reading.
private enum OpenMeteoExtras {
    private static func json(_ url: URL?) async -> Any? {
        guard let url else { return nil }
        var request = URLRequest(url: url)
        request.timeoutInterval = 12
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else { return nil }
        return try? JSONSerialization.jsonObject(with: data)
    }

    private static func url(_ base: String, _ coordinate: CLLocationCoordinate2D, _ items: [URLQueryItem]) -> URL? {
        var components = URLComponents(string: base)
        components?.queryItems = [
            URLQueryItem(name: "latitude", value: String(format: "%.4f", coordinate.latitude)),
            URLQueryItem(name: "longitude", value: String(format: "%.4f", coordinate.longitude))
        ] + items
        return components?.url
    }

    static func sea(at coordinate: CLLocationCoordinate2D) async -> SeaReading? {
        guard let object = await json(url("https://marine-api.open-meteo.com/v1/marine", coordinate, [
            URLQueryItem(name: "current", value: "wave_height,sea_level_height_msl"),
            URLQueryItem(name: "hourly", value: "sea_level_height_msl"),
            URLQueryItem(name: "forecast_hours", value: "2"),
            URLQueryItem(name: "timeformat", value: "unixtime")
        ])) as? [String: Any],
              let current = object["current"] as? [String: Any] else { return nil }
        let level = current["sea_level_height_msl"] as? Double
        let waves = current["wave_height"] as? Double
        guard level != nil || waves != nil else { return nil }
        var rising: Bool?
        if let level,
           let hourly = object["hourly"] as? [String: Any],
           let levels = hourly["sea_level_height_msl"] as? [Any],
           let next = levels.compactMap({ $0 as? Double }).last {
            rising = next > level
        }
        return SeaReading(seaLevelMeters: level, rising: rising, waveHeightMeters: waves)
    }

    static func air(at coordinate: CLLocationCoordinate2D) async -> AirReading? {
        guard let object = await json(url("https://air-quality-api.open-meteo.com/v1/air-quality", coordinate, [
            URLQueryItem(name: "current", value: "us_aqi,grass_pollen,birch_pollen,ragweed_pollen")
        ])) as? [String: Any],
              let current = object["current"] as? [String: Any] else { return nil }
        let reading = AirReading(
            usAQI: current["us_aqi"] as? Double,
            grassPollen: current["grass_pollen"] as? Double,
            birchPollen: current["birch_pollen"] as? Double,
            ragweedPollen: current["ragweed_pollen"] as? Double
        )
        return reading == AirReading() ? nil : reading
    }

    /// The latest planetary K-index. NOAA serves rows of strings; the first row
    /// is the header.
    static func planetaryK() async -> Double? {
        guard let rows = await json(URL(string: "https://services.swpc.noaa.gov/products/noaa-planetary-k-index.json")) else { return nil }
        if let table = rows as? [[Any]], let last = table.last, last.count > 1 {
            return (last[1] as? String).flatMap(Double.init) ?? last[1] as? Double
        }
        if let objects = rows as? [[String: Any]], let last = objects.last {
            return (last["Kp"] as? Double) ?? (last["kp_index"] as? Double) ?? (last["Kp"] as? String).flatMap(Double.init)
        }
        return nil
    }
}

private enum OpenMeteoClient {
    struct Response: Decodable {
        var current: Current
        var daily: Daily?

        struct Current: Decodable {
            var temperature2m: Double
            var weatherCode: Int
            /// Millimetres in the last hour. Optional so a partial response, or
            /// a cached one from before these fields were asked for, still
            /// decodes rather than losing the whole reading.
            var precipitation: Double?
            /// km/h.
            var windSpeed10m: Double?
            /// Open-Meteo sends 1/0 rather than a bool.
            var isDay: Int?
            /// Seconds the current values are summed over — 900 today.
            var interval: Int?
            /// hPa. These four are for noticing, not for the paper.
            var surfacePressure: Double?
            var relativeHumidity2m: Double?
            var cloudCover: Double?
            var uvIndex: Double?

            enum CodingKeys: String, CodingKey {
                case temperature2m = "temperature_2m"
                case weatherCode = "weather_code"
                case precipitation
                case windSpeed10m = "wind_speed_10m"
                case isDay = "is_day"
                case interval
                case surfacePressure = "surface_pressure"
                case relativeHumidity2m = "relative_humidity_2m"
                case cloudCover = "cloud_cover"
                case uvIndex = "uv_index"
            }
        }

        /// The last six hours of surface pressure, so a falling glass is a
        /// measurement rather than a guess.
        var hourly: Hourly?

        struct Hourly: Decodable {
            var time: [Double]
            var surfacePressure: [Double?]?

            enum CodingKeys: String, CodingKey {
                case time
                case surfacePressure = "surface_pressure"
            }
        }

        /// The reading as numbers, for noticing.
        func measurements(readAt: Date) -> WeatherMeasurements {
            let interval = Double(current.interval ?? 3_600)
            var pressureChange: Double?
            if let now = current.surfacePressure,
               let hourly, let pressures = hourly.surfacePressure {
                let sixHoursAgo = readAt.timeIntervalSince1970 - 6 * 3_600
                let earlier = zip(hourly.time, pressures)
                    .filter { $0.0 <= sixHoursAgo + 1_800 }
                    .compactMap { $0.1 }
                    .last
                pressureChange = earlier.map { now - $0 }
            }
            return WeatherMeasurements(
                temperatureF: current.temperature2m,
                precipitationMM: current.precipitation.map { $0 * 3_600 / max(60, interval) },
                windKmh: current.windSpeed10m,
                pressureHPa: current.surfacePressure,
                pressureChange6h: pressureChange,
                humidity: current.relativeHumidity2m,
                cloudCover: current.cloudCover,
                uvIndex: current.uvIndex
            )
        }

        /// The next several hours in fifteen-minute rows, so the leaf can
        /// follow the weather between reads. Optional: a response without it
        /// still gives the Book its current sky.
        var minutely15: Minutely15?

        struct Minutely15: Decodable {
            /// Unix seconds — the request asks for `timeformat=unixtime`.
            var time: [Double]
            var weatherCode: [Int?]?
            /// Millimetres in each fifteen-minute row.
            var precipitation: [Double?]?
            var windSpeed10m: [Double?]?
            var isDay: [Int?]?

            enum CodingKeys: String, CodingKey {
                case time
                case weatherCode = "weather_code"
                case precipitation
                case windSpeed10m = "wind_speed_10m"
                case isDay = "is_day"
            }
        }

        enum CodingKeys: String, CodingKey {
            case current
            case daily
            case minutely15 = "minutely_15"
            case hourly
        }

        /// The sky as the paper needs it: what is overhead now, and what the
        /// forecast says comes after.
        func skyOutlook(readAt: Date) -> PaperSkyOutlook {
            // Current precipitation is summed over the current interval
            // (fifteen minutes), not an hour. Read as an hourly figure it put
            // a firm rain at a quarter of its strength.
            let interval = Double(current.interval ?? 3_600)
            let now = SkyCode.reading(
                code: current.weatherCode,
                precipitation: current.precipitation.map { $0 * 3_600 / max(60, interval) },
                windSpeed: current.windSpeed10m,
                isDay: (current.isDay ?? 1) == 1,
                observedAt: readAt
            )
            guard let rows = minutely15 else { return PaperSkyOutlook(current: now) }
            return SkyCode.outlook(
                current: now,
                slotStarts: rows.time.map { Date(timeIntervalSince1970: $0) },
                codes: rows.weatherCode ?? [],
                precipitation: rows.precipitation ?? [],
                windSpeed: rows.windSpeed10m ?? [],
                isDay: rows.isDay ?? []
            )
        }

        struct Daily: Decodable {
            var weatherCode: [Int]
            var temperature2mMax: [Double]
            var temperature2mMin: [Double]

            enum CodingKeys: String, CodingKey {
                case weatherCode = "weather_code"
                case temperature2mMax = "temperature_2m_max"
                case temperature2mMin = "temperature_2m_min"
            }
        }

        struct DailyForecast {
            var weatherCode: Int
            var highTemperature: String
            var lowTemperature: String
        }

        var currentTemperature: String {
            Self.temperatureFormatter.string(from: Measurement(value: current.temperature2m, unit: UnitTemperature.fahrenheit))
        }

        var todayForecast: DailyForecast? {
            guard let daily,
                  let code = daily.weatherCode.first,
                  let high = daily.temperature2mMax.first,
                  let low = daily.temperature2mMin.first else {
                return nil
            }
            return DailyForecast(
                weatherCode: code,
                highTemperature: Self.temperatureFormatter.string(from: Measurement(value: high, unit: UnitTemperature.fahrenheit)),
                lowTemperature: Self.temperatureFormatter.string(from: Measurement(value: low, unit: UnitTemperature.fahrenheit))
            )
        }

        private static let temperatureFormatter: MeasurementFormatter = {
            let formatter = MeasurementFormatter()
            formatter.unitOptions = .providedUnit
            formatter.unitStyle = .short
            formatter.numberFormatter.maximumFractionDigits = 0
            return formatter
        }()
    }

    static func forecast(for coordinate: CLLocationCoordinate2D) async throws -> Response {
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")
        components?.queryItems = [
            URLQueryItem(name: "latitude", value: String(format: "%.4f", coordinate.latitude)),
            URLQueryItem(name: "longitude", value: String(format: "%.4f", coordinate.longitude)),
            // Precipitation, wind, and daylight are here for the sky that
            // reaches the paper (`Shared/SkyOnTheLeaf.swift`): the code alone
            // cannot tell drizzle from a downpour, and nothing else knows
            // whether the air is moving. Same free endpoint, no new permission.
            URLQueryItem(
                name: "current",
                value: "temperature_2m,weather_code,precipitation,wind_speed_10m,is_day,"
                    + "surface_pressure,relative_humidity_2m,cloud_cover,uv_index"
            ),
            // Pressure over the last six hours: the glass rising or falling
            // is one of the strange things noticing can cross with the body.
            URLQueryItem(name: "hourly", value: "surface_pressure"),
            URLQueryItem(name: "past_hours", value: "7"),
            URLQueryItem(name: "forecast_hours", value: "1"),
            URLQueryItem(name: "wind_speed_unit", value: "kmh"),
            URLQueryItem(name: "daily", value: "weather_code,temperature_2m_max,temperature_2m_min"),
            URLQueryItem(name: "temperature_unit", value: "fahrenheit"),
            URLQueryItem(name: "timezone", value: "auto"),
            URLQueryItem(name: "forecast_days", value: "1"),
            // The next nine hours, so the sky on the leaf can start and stop
            // with the weather between hourly reads. Unix times because these
            // rows are compared against the clock, and the local strings
            // `timezone=auto` would otherwise produce carry no offset.
            URLQueryItem(
                name: "minutely_15",
                value: "weather_code,precipitation,wind_speed_10m,is_day"
            ),
            URLQueryItem(name: "forecast_minutely_15", value: "36"),
            URLQueryItem(name: "timeformat", value: "unixtime")
        ]
        guard let url = components?.url else {
            throw WeatherLocationReader.ReaderError.badResponse
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 20
        AppMemoryLedger.record("weather-forecast-request")
        let (data, response) = try await URLSession.shared.data(for: request)
        try Task.checkCancellation()
        AppMemoryLedger.record("weather-forecast-ready")
        guard let httpResponse = response as? HTTPURLResponse,
              (200..<300).contains(httpResponse.statusCode) else {
            throw WeatherLocationReader.ReaderError.badResponse
        }
        return try JSONDecoder().decode(Response.self, from: data)
    }
}

private enum WeatherCode {
    static func describe(_ code: Int) -> String {
        switch code {
        case 0:
            return "clear sky"
        case 1:
            return "mostly clear"
        case 2:
            return "partly cloudy"
        case 3:
            return "overcast"
        case 45, 48:
            return "fog"
        case 51, 53, 55:
            return "drizzle"
        case 56, 57:
            return "freezing drizzle"
        case 61, 63, 65:
            return "rain"
        case 66, 67:
            return "freezing rain"
        case 71, 73, 75, 77:
            return "snow"
        case 80, 81, 82:
            return "rain showers"
        case 85, 86:
            return "snow showers"
        case 95, 96, 99:
            return "thunderstorm"
        default:
            return "changing weather"
        }
    }

    static func symbolName(_ code: Int) -> String {
        switch code {
        case 0, 1:
            return "sun.max"
        case 2:
            return "cloud.sun"
        case 3:
            return "cloud"
        case 45, 48:
            return "cloud.fog"
        case 51, 53, 55, 56, 57, 61, 63, 65, 66, 67, 80, 81, 82:
            return "cloud.rain"
        case 71, 73, 75, 77, 85, 86:
            return "snowflake"
        case 95, 96, 99:
            return "cloud.bolt.rain"
        default:
            return "cloud.sun"
        }
    }
}

@MainActor
private final class OneShotLocationReader: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var continuation: CheckedContinuation<CLLocation, Error>?
    private var finishedResult: Result<CLLocation, Error>?
    private var deadlineTask: Task<Void, Never>?

    static func requestLocation(
        desiredAccuracy: CLLocationAccuracy,
        reuseRecentLocation: Bool = true
    ) async throws -> CLLocation {
        let reader = OneShotLocationReader()
        reader.manager.desiredAccuracy = desiredAccuracy
        reader.reuseRecentLocation = reuseRecentLocation
        return try await reader.location()
    }

    private var reuseRecentLocation = true

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyThreeKilometers
    }

    private func location() async throws -> CLLocation {
        try await withTaskCancellationHandler {
            try Task.checkCancellation()
            return try await withCheckedThrowingContinuation { continuation in
                if let finishedResult {
                    continuation.resume(with: finishedResult)
                    return
                }
                self.continuation = continuation
                switch manager.authorizationStatus {
                case .notDetermined:
                    manager.requestWhenInUseAuthorization()
                case .authorizedAlways, .authorizedWhenInUse:
                    requestAuthorizedLocation()
                case .denied, .restricted:
                    finish(throwing: WeatherLocationReader.ReaderError.denied)
                @unknown default:
                    finish(throwing: WeatherLocationReader.ReaderError.noLocation)
                }
            }
        } onCancel: {
            Task { @MainActor in self.finish(throwing: CancellationError()) }
        }
    }

    private func requestAuthorizedLocation() {
        guard continuation != nil, finishedResult == nil, deadlineTask == nil else { return }
        if reuseRecentLocation, let cached = recentSystemLocation() {
            finish(returning: cached)
            return
        }
        // Start the clock after permission, so the reader can take their time
        // deciding at iOS's authorization prompt.
        deadlineTask = Task { @MainActor [weak self] in
            do { try await Task.sleep(for: .seconds(20)) } catch { return }
            self?.finish(throwing: WeatherLocationReader.ReaderError.noLocation)
        }
        manager.requestLocation()
    }

    /// Core Location often already has a recent fix from Maps, Weather, or an
    /// earlier Book request. Reusing that system-owned reading makes an
    /// intelligent refresh effectively free instead of waking GPS again.
    private func recentSystemLocation(now: Date = Date()) -> CLLocation? {
        guard let location = manager.location else { return nil }
        let age = now.timeIntervalSince(location.timestamp)
        let acceptableAccuracy = max(manager.desiredAccuracy * 2, 500)
        guard age >= 0,
              age <= 2 * 60,
              location.horizontalAccuracy >= 0,
              location.horizontalAccuracy <= acceptableAccuracy else { return nil }
        return location
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            switch manager.authorizationStatus {
            case .authorizedAlways, .authorizedWhenInUse:
                requestAuthorizedLocation()
            case .denied, .restricted:
                finish(throwing: WeatherLocationReader.ReaderError.denied)
            case .notDetermined:
                break
            @unknown default:
                finish(throwing: WeatherLocationReader.ReaderError.noLocation)
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        Task { @MainActor in
            if let location = locations.last {
                finish(returning: location)
            } else {
                finish(throwing: WeatherLocationReader.ReaderError.noLocation)
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            finish(throwing: error)
        }
    }

    private func finish(returning location: CLLocation) {
        finish(.success(location))
    }

    private func finish(throwing error: Error) {
        finish(.failure(error))
    }

    private func finish(_ result: Result<CLLocation, Error>) {
        guard finishedResult == nil else { return }
        finishedResult = result
        deadlineTask?.cancel()
        deadlineTask = nil
        manager.stopUpdatingLocation()
        manager.delegate = nil
        continuation?.resume(with: result)
        continuation = nil
    }
}
#endif

extension Notification.Name {
    /// System memory pressure, abstracted so ContentView can observe it
    /// without platform conditionals in the view body.
    static var bookMemoryPressure: Notification.Name {
        #if canImport(UIKit)
        UIApplication.didReceiveMemoryWarningNotification
        #else
        Notification.Name("bookMemoryPressure")
        #endif
    }

    /// Sent when a generation is about to be refused for want of room. Anything
    /// holding memory for a page the reader has already finished — a decoded
    /// photograph, a rendered plate — should let go of it here, so the refusal
    /// is never for memory nobody was using.
    static let bookReclaimMemoryForGeneration = Notification.Name("bookReclaimMemoryForGeneration")
}

#if canImport(UIKit)
/// Shared full-screen camera capture used by any page that can take a photo
/// instead of choosing one from the library. The system camera remains the
/// trustworthy capture surface; the Book owns the threshold around it so the
/// lens opens like an iris instead of arriving as an unrelated black screen.
struct BookCameraCaptureView: View {
    let onImageData: (Data) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var captureFlashOpacity = 0.0

    static var isCameraAvailable: Bool {
        UIImagePickerController.isSourceTypeAvailable(.camera)
    }

    var body: some View {
        ZStack {
            BookSystemCameraController(
                onImageData: capture,
                onCancel: { dismiss() }
            )
            .ignoresSafeArea()

            CameraIrisArrivalOverlay()
                .allowsHitTesting(false)
                .accessibilityHidden(true)

            Color.white
                .opacity(captureFlashOpacity)
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .background(Color.black.ignoresSafeArea())
    }

    private func capture(_ data: Data) {
        guard !reduceMotion else {
            onImageData(data)
            dismiss()
            return
        }

        withAnimation(.easeOut(duration: 0.045)) {
            captureFlashOpacity = 0.88
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(85))
            withAnimation(.easeIn(duration: 0.10)) {
                captureFlashOpacity = 0
            }
            try? await Task.sleep(for: .milliseconds(95))
            onImageData(data)
            dismiss()
        }
    }
}

private struct BookSystemCameraController: UIViewControllerRepresentable {
    let onImageData: (Data) -> Void
    let onCancel: () -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.cameraCaptureMode = .photo
        picker.modalPresentationStyle = .fullScreen
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator {
        Coordinator(onImageData: onImageData, onCancel: onCancel)
    }

    final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        let onImageData: (Data) -> Void
        let onCancel: () -> Void

        init(onImageData: @escaping (Data) -> Void, onCancel: @escaping () -> Void) {
            self.onImageData = onImageData
            self.onCancel = onCancel
        }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            guard let image = info[.originalImage] as? UIImage,
                  let data = image.jpegData(compressionQuality: 0.86) else {
                onCancel()
                return
            }
            onImageData(data)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            onCancel()
        }
    }
}

/// A single threshold animation, not an always-on camera ornament. Six faint
/// aperture marks fold out while the live view is uncovered, then disappear so
/// nothing competes with the subject the reader is actually trying to see.
private struct CameraIrisArrivalOverlay: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var openingProgress: CGFloat = 0

    var body: some View {
        GeometryReader { proxy in
            let diagonal = hypot(proxy.size.width, proxy.size.height)

            ZStack {
                Color.black.opacity(0.98)

                Circle()
                    .frame(
                        width: diagonal * max(openingProgress, 0.002),
                        height: diagonal * max(openingProgress, 0.002)
                    )
                    .blendMode(.destinationOut)

                Circle()
                    .stroke(BookPalette.lampGold.opacity(0.68 * (1 - openingProgress)), lineWidth: 1.5)
                    .frame(
                        width: diagonal * max(openingProgress, 0.04),
                        height: diagonal * max(openingProgress, 0.04)
                    )

                ForEach(0..<6, id: \.self) { index in
                    Capsule()
                        .fill(BookPalette.paper.opacity(0.30 * (1 - openingProgress)))
                        .frame(width: 1, height: min(proxy.size.width, proxy.size.height) * 0.22)
                        .offset(y: -min(proxy.size.width, proxy.size.height) * (0.10 + openingProgress * 0.28))
                        .rotationEffect(.degrees(Double(index) * 60 + Double(openingProgress) * 24))
                }
            }
            .compositingGroup()
            .opacity(openingProgress >= 0.995 ? 0 : 1)
        }
        .ignoresSafeArea()
        .onAppear {
            guard !reduceMotion else {
                openingProgress = 1
                return
            }
            Task { @MainActor in
                await Task.yield()
                withAnimation(.easeInOut(duration: 0.54)) {
                    openingProgress = 1
                }
            }
        }
    }
}
#endif

#if canImport(UserNotifications)
import UserNotifications
#endif

/// The one honest promise the paywall makes real: a local notification the day
/// before a free trial converts to a charge. Independent of the `BookWhispers`
/// channel (and its Colophon switch) so it fires even if in-world whispers are
/// off: a billing courtesy, not a story beat. Non-repeating; a fresh purchase
/// replaces any prior reminder.
enum StandingOrderTrialReminder {
    static let identifier = "standing-order-trial-reminder"

    enum AuthorizationState: Equatable, Sendable {
        case allowed
        case notDetermined
        case unavailable
    }

    static func authorizationState() async -> AuthorizationState {
        #if canImport(UserNotifications)
        let settings = await withCheckedContinuation { continuation in
            UNUserNotificationCenter.current().getNotificationSettings {
                continuation.resume(returning: $0)
            }
        }
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return .allowed
        case .notDetermined:
            return .notDetermined
        case .denied:
            return .unavailable
        @unknown default:
            return .unavailable
        }
        #else
        return .unavailable
        #endif
    }

    @discardableResult
    static func schedule(
        trialEndsAt: Date,
        price: String,
        periodUnit: String,
        now: Date = Date(),
        requestAuthorizationIfNeeded: Bool = true
    ) async -> Bool {
        #if canImport(UserNotifications)
        let center = UNUserNotificationCenter.current()
        guard let plan = StandingOrderTrialReminderPlan.make(
            trialEndsAt: trialEndsAt,
            price: price,
            periodUnit: periodUnit,
            now: now
        ) else {
            cancel()
            return false
        }
        let authorization = await authorizationState()
        let allowed: Bool
        switch authorization {
        case .allowed:
            allowed = true
        case .notDetermined where requestAuthorizationIfNeeded:
            allowed = await requestAuthorization()
        case .notDetermined, .unavailable:
            allowed = false
        }
        guard allowed else { return false }

        let content = UNMutableNotificationContent()
        content.title = plan.title
        content.body = plan.body
        content.sound = .default
        content.userInfo = [
            "kind": "standing-order-trial-reminder",
            "trialEndsAt": plan.trialEndsAt.timeIntervalSince1970
        ]

        let interval = max(1, plan.fireDate.timeIntervalSince(now))
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: trigger)
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        return await withCheckedContinuation { continuation in
            center.add(request) { error in
                continuation.resume(returning: error == nil)
            }
        }
        #else
        return false
        #endif
    }

    @discardableResult
    static func schedule(
        trialDays: Int,
        price: String,
        periodUnit: String,
        now: Date = Date()
    ) async -> Bool {
        let trialEndsAt = Calendar.current.date(
            byAdding: .day,
            value: trialDays,
            to: now
        ) ?? now
        return await schedule(
            trialEndsAt: trialEndsAt,
            price: price,
            periodUnit: periodUnit,
            now: now
        )
    }

    /// Prefer StoreKit's verified expiration to the catalog's day count. The
    /// fallback exists for the development counter and a just-finished purchase
    /// whose entitlement has not propagated into `currentEntitlements` yet.
    @discardableResult
    static func scheduleForPurchasedTrial(
        productID: String,
        fallbackTrialDays: Int,
        price: String,
        periodUnit: String,
        now: Date = Date()
    ) async -> Bool {
        #if canImport(StoreKit)
        let exactEnd = await currentTrial(productID: productID)?.endsAt
        #else
        let exactEnd: Date? = nil
        #endif
        let fallbackEnd = Calendar.current.date(
            byAdding: .day,
            value: fallbackTrialDays,
            to: now
        ) ?? now
        return await schedule(
            trialEndsAt: exactEnd ?? fallbackEnd,
            price: price,
            periodUnit: periodUnit,
            now: now
        )
    }

    /// Rebuilds the reminder from the verified active introductory transaction
    /// on launch. Once the trial has ended, the stale request is removed.
    static func reconcileCurrentTrial(now: Date = Date()) async {
        #if canImport(StoreKit)
        guard let trial = await currentTrial(productID: nil),
              trial.endsAt > now else {
            cancel()
            return
        }
        let tier = BookShopCatalog.standingOrderTiers.first {
            $0.productID == trial.productID
        }
        let product = try? await Product.products(for: [trial.productID]).first
        _ = await schedule(
            trialEndsAt: trial.endsAt,
            price: product?.displayPrice ?? tier?.fallbackDisplayPrice ?? "the confirmed price",
            periodUnit: tier?.periodUnit ?? "period",
            now: now,
            requestAuthorizationIfNeeded: false
        )
        #endif
    }

    static func cancel() {
        #if canImport(UserNotifications)
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [identifier])
        #endif
    }

    #if canImport(UserNotifications)
    private static func requestAuthorization() async -> Bool {
        await withCheckedContinuation { continuation in
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) {
                granted, _ in
                continuation.resume(returning: granted)
            }
        }
    }
    #endif

    #if canImport(StoreKit)
    private struct CurrentTrial {
        var productID: String
        var endsAt: Date
    }

    private static func currentTrial(productID: String?) async -> CurrentTrial? {
        let standingOrderProductIDs = Set(BookShopCatalog.standingOrderTiers.map(\.productID))
        var latest: CurrentTrial?
        for await entitlement in Transaction.currentEntitlements {
            guard case .verified(let transaction) = entitlement,
                  standingOrderProductIDs.contains(transaction.productID),
                  productID == nil || transaction.productID == productID,
                  transaction.offerType == .introductory,
                  transaction.revocationDate == nil,
                  let expirationDate = transaction.expirationDate else {
                continue
            }
            if latest == nil || expirationDate > latest!.endsAt {
                latest = CurrentTrial(productID: transaction.productID, endsAt: expirationDate)
            }
        }
        return latest
    }
    #endif
}

/// The Book's voice outside the app: a few quiet, in-world local
/// notifications. One morning prompt, one evening return, and aging quests.
/// Everything is prefixed so a refresh can sweep ours without touching
/// anything else, and the whole channel has one switch in the Colophon.
enum BookWhispers {
    static let identifierPrefix = "book-whisper-"
    static let promptCategoryIdentifier = "book-whisper-prompt"
    static let promptReplyActionIdentifier = "prompt-keep-reply"
    static let outcomeCategoryIdentifier = "book-whisper-outcome"
    static let outcomeNothingActionIdentifier = "outcome-nothing"
    static let outcomeFlickerActionIdentifier = "outcome-flicker"
    static let outcomeRealActionIdentifier = "outcome-real"
    static let attentionCategoryIdentifier = "book-whisper-attention"
    static let attentionHereActionIdentifier = "attention-here"
    /// Grey. The identifier predates the three-way Knock and stays for
    /// notifications already delivered.
    static let attentionElsewhereActionIdentifier = "attention-elsewhere"
    static let attentionSomewhereGoodActionIdentifier = "attention-somewhere-good"
    static let attentionSentenceActionIdentifier = "attention-sentence"

    /// What the Book says when it knocks, so two days never sound alike. One
    /// line per Knock, picked by its id.
    static let knockLines: [(title: String, body: String)] = [
        ("KNOCK KNOCK", "Where were you just now? Here, somewhere good, or grey?"),
        ("I KNOCKED", "Were you in the room when I knocked, or somewhere else?"),
        ("WHERE'S YOUR MIND?", "Quick, before you think about it. Where was it?"),
        ("KNOCK", "The Curse takes about half of everybody's day. Did it have you just now?"),
        ("ARE YOU THERE?", "Where were you a second before I knocked?"),
        ("IT'S ME", "Knock knock. Here, or off somewhere?")
    ]

    /// For the week after the Reader knocked back (the eucatastrophe).
    static let turnKnockLines: [(title: String, body: String)] = [
        ("MY TURN TO KNOCK", "You knocked on me last time. Where are you now?"),
        ("STILL HERE?", "I'm knocking the new way. Here, somewhere good, or grey?"),
        ("A LETTER, NOT A PING", "I'm not ringing you like a bell anymore. Where are you, really?"),
        ("YOU SAVED US", "You got the Curse out of my knocking. Where's it got you now?")
    ]

    /// For a Knock in the Curse's favourite hour.
    static let counterKnockLines: [(title: String, body: String)] = [
        ("IT'S ITS HOUR", "This is when the Curse usually gets you. Where are you right now?"),
        ("I'M WATCHING THE CLOCK", "It usually has you about now. Not today, right? Where were you?"),
        ("ON GUARD", "The Curse likes this hour. Quick: here, somewhere good, or grey?")
    ]

    struct RefreshContext {
        var cadence: BookWhisperCadence
        var day: BookDay
        var inputs: BookSourceInputs
        var electives: [UnwrittenElective]
        var people: PeopleLedger
        var calendarEvents: [CalendarEventSignal]
        var whisperController: String?
        var whisperSovereign: Bool
        var eventWhisper: (title: String, body: String)?
        var festivalWhisper: (title: String, body: String)?
        var bookInterior: BookInteriorState
        var attentionProbes: AttentionProbeLedger

        init(
            cadence: BookWhisperCadence,
            day: BookDay,
            inputs: BookSourceInputs,
            electives: [UnwrittenElective],
            people: PeopleLedger = PeopleLedger(),
            calendarEvents: [CalendarEventSignal] = [],
            whisperController: String? = nil,
            whisperSovereign: Bool = false,
            eventWhisper: (title: String, body: String)? = nil,
            festivalWhisper: (title: String, body: String)? = nil,
            bookInterior: BookInteriorState = .unawakened,
            attentionProbes: AttentionProbeLedger = .empty
        ) {
            self.cadence = cadence
            self.day = day
            self.inputs = inputs
            self.electives = electives
            self.people = people
            self.calendarEvents = calendarEvents
            self.whisperController = whisperController
            self.whisperSovereign = whisperSovereign
            self.eventWhisper = eventWhisper
            self.festivalWhisper = festivalWhisper
            self.bookInterior = bookInterior
            self.attentionProbes = attentionProbes
        }
    }

    #if canImport(UserNotifications)
    private final class RefreshGeneration: @unchecked Sendable {
        private let lock = NSLock()
        private var value = 0

        func advance() -> Int {
            lock.lock()
            defer { lock.unlock() }
            value &+= 1
            return value
        }

        func isCurrent(_ candidate: Int) -> Bool {
            lock.lock()
            defer { lock.unlock() }
            return value == candidate
        }

        /// Keeps the final generation check and notification-center mutation
        /// in one critical section. A newer refresh cannot slip between them
        /// and leave a stale request behind.
        @discardableResult
        func performIfCurrent(_ candidate: Int, _ action: () -> Void) -> Bool {
            lock.lock()
            defer { lock.unlock() }
            guard value == candidate else { return false }
            action()
            return true
        }

        /// Lets a late, fully eligible contextual hinge become the newest
        /// generation without invalidating an ordinary refresh when it cannot
        /// actually claim a seat.
        @discardableResult
        func supersedeIf(
            _ isEligible: () -> Bool,
            perform action: () -> Void
        ) -> Bool {
            lock.lock()
            defer { lock.unlock() }
            guard isEligible() else { return false }
            value &+= 1
            action()
            return true
        }
    }

    private static let refreshGeneration = RefreshGeneration()

    private struct SeatReservation: Codable, Equatable {
        var candidateID: String
        var identifier: String
        var dayID: String
        var window: BookInterruptionWindow
        var kind: BookInterruptionKind
        var isSpecific: Bool
        var fireAt: Date
        var title: String
        var body: String
        var prompt: PromptWhisper?
        var outcome: DelayedOutcomePrompt? = nil
        var attentionProbeID: String? = nil
        var attentionCycle: Int? = nil

        /// A Knock has its own lane, so it never uses up its window's seat.
        var seatID: String {
            kind == .attention ? "\(dayID)|knock|\(candidateID)" : "\(dayID)|\(window.rawValue)"
        }
    }

    private static let reservationDefaultsKey = "bookWhisperSeatReservations.v1"
    private static let remindedFavorDefaultsKey = "bookWhisperRemindedFavorIDs.v1"

    private static func seatRequestIdentifier(
        dayID: String,
        window: BookInterruptionWindow
    ) -> String {
        "\(identifierPrefix)seat-\(dayID)-\(window.rawValue)"
    }

    private static func loadReservations() -> [SeatReservation] {
        guard let data = UserDefaults.standard.data(forKey: reservationDefaultsKey),
              let decoded = try? JSONDecoder().decode([SeatReservation].self, from: data) else {
            return []
        }
        return decoded
    }

    private static func saveReservations(_ reservations: [SeatReservation], now: Date) {
        let cutoff = now.addingTimeInterval(-7 * 86_400)
        let kept = reservations
            .filter { $0.fireAt >= cutoff }
            .sorted { ($0.fireAt, $0.identifier) < ($1.fireAt, $1.identifier) }
        guard let data = try? JSONEncoder().encode(kept) else { return }
        UserDefaults.standard.set(data, forKey: reservationDefaultsKey)
    }

    private static func remindedFavorIDs() -> Set<String> {
        Set(UserDefaults.standard.stringArray(forKey: remindedFavorDefaultsKey) ?? [])
    }

    private static func recordRemindedFavorIDs(_ ids: Set<String>) {
        UserDefaults.standard.set(Array(ids).sorted(), forKey: remindedFavorDefaultsKey)
    }

    private static func interiorWhisper(
        for bookInterior: BookInteriorState
    ) -> (title: String, body: String)? {
        if let secret = bookInterior.secret, secret.status == .ready {
            return ("A sealed leaf shifted", "One of my own secrets is ready inside.")
        }
        if let promise = bookInterior.promise, promise.status == .keeping {
            return (
                "The ribbon kept its place",
                "There's an unfinished promise still on the shelf. Not tonight's problem."
            )
        }
        if let opinion = bookInterior.opinion,
           opinion.strength == .reconsidering,
           opinion.firstPresentedAt == nil {
            return (
                "An erasure in the margin",
                "I changed my mind and kept the reason beside the correction."
            )
        }
        if let game = bookInterior.longGame, game.hasUnannouncedPhase {
            return (
                "I've been trying something",
                "A quiet experiment has left a new note in the margins."
            )
        }
        if let fascination = bookInterior.fascination {
            return (
                "I'm still thinking",
                "A thread about \(fascination.facet.verb) is moving quietly in my margins."
            )
        }
        return nil
    }

    private static func promptContent(_ prompt: PromptWhisper) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = prompt.title
        content.body = prompt.body
        content.sound = BookSoundBank.notificationSound
        content.categoryIdentifier = promptCategoryIdentifier
        content.userInfo = [
            "promptWhisperID": prompt.id,
            "keepPrompt": prompt.keepPrompt,
            "title": prompt.title,
            "body": prompt.body,
            "tags": prompt.tags.joined(separator: ","),
            "kind": prompt.kind.rawValue,
            "allowsPhoto": prompt.allowsPhoto ?? false
        ]
        return content
    }

    private static func notificationRequest(
        for reservation: SeatReservation,
        calendar: Calendar
    ) -> UNNotificationRequest {
        let content: UNMutableNotificationContent
        if reservation.kind == .attention {
            content = attentionContent(for: reservation)
        } else if let outcome = reservation.outcome {
            content = outcomeContent(outcome)
        } else if let prompt = reservation.prompt {
            content = promptContent(prompt)
        } else {
            content = UNMutableNotificationContent()
            content.title = reservation.title
            content.body = reservation.body
            content.sound = BookSoundBank.notificationSound
        }
        content.userInfo["bookInterruptionSpecific"] = reservation.isSpecific
        content.userInfo["bookInterruptionKind"] = reservation.kind.rawValue
        content.userInfo["bookInterruptionDayID"] = reservation.dayID
        content.userInfo["bookInterruptionWindow"] = reservation.window.rawValue
        let components = calendar.dateComponents(
            [.year, .month, .day, .hour, .minute],
            from: reservation.fireAt
        )
        return UNNotificationRequest(
            identifier: reservation.identifier,
            content: content,
            trigger: UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        )
    }

    private static func attentionContent(
        for reservation: SeatReservation
    ) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        let probeID = reservation.attentionProbeID ?? reservation.candidateID
        // A counter-knock lands in the Curse's favourite hour and says so.
        let lines = probeID.hasSuffix("-watch") ? counterKnockLines
            : probeID.hasSuffix("-turn") ? turnKnockLines : knockLines
        let line = lines[Int(probeID.unicodeScalars.reduce(UInt64(5381)) { ($0 &* 33) &+ UInt64($1.value) } % UInt64(lines.count))]
        content.title = line.title
        content.body = line.body
        content.sound = BookSoundBank.notificationSound
        content.categoryIdentifier = attentionCategoryIdentifier
        content.userInfo = [
            "attentionProbeID": reservation.attentionProbeID ?? reservation.candidateID,
            "attentionScheduledAt": reservation.fireAt.timeIntervalSince1970,
            "attentionCycle": reservation.attentionCycle ?? 0
        ]
        return content
    }

    private static func outcomeContent(_ prompt: DelayedOutcomePrompt) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = prompt.title
        content.body = prompt.body
        content.sound = BookSoundBank.notificationSound
        content.categoryIdentifier = outcomeCategoryIdentifier
        if let data = try? JSONEncoder().encode(prompt) {
            content.userInfo["delayedOutcomePrompt"] = data.base64EncodedString()
        }
        return content
    }
    #endif

    /// Reconciles every ordinary Book interruption in one sweep. Test and
    /// billing notices use different identifiers and intentionally survive.
    /// Whether the Book has earned the right to ask for the notification
    /// permission yet.
    ///
    /// The reader is asked "when should I tap the glass?" during the First
    /// Door. Prompting before that means iOS's dialog arrives cold, before
    /// anybody has said they want to hear from the Book at all, and a "no"
    /// there is permanent and unaskable-again. So the system prompt waits for
    /// the reader to choose a cadence, and asks in the same breath.
    private static let whisperCadenceChosenKey = "bookWhispersCadenceChosen"

    /// Asks iOS only once the reader has chosen a cadence. Before that, an
    /// undetermined permission is reported as "not granted" so the sweep
    /// tidies up without a dialog ever appearing.
    private static func requestAuthorizationIfEarned(
        center: UNUserNotificationCenter,
        completion: @escaping (Bool) -> Void
    ) {
        center.getNotificationSettings { settings in
            switch settings.authorizationStatus {
            case .authorized, .provisional, .ephemeral:
                completion(true)
            case .denied:
                completion(false)
            default:
                guard mayRequestNotificationAuthorization else {
                    completion(false)
                    return
                }
                center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
                    completion(granted)
                }
            }
        }
    }

    static var mayRequestNotificationAuthorization: Bool {
        get { UserDefaults.standard.bool(forKey: whisperCadenceChosenKey) }
        set { UserDefaults.standard.set(newValue, forKey: whisperCadenceChosenKey) }
    }

    static func refreshAll(context: RefreshContext, now: Date = Date()) {
        #if canImport(UserNotifications)
        let generation = refreshGeneration.advance()
        let center = UNUserNotificationCenter.current()
        center.getPendingNotificationRequests { pending in
            guard refreshGeneration.isCurrent(generation) else { return }
            let ordinary = pending.map(\.identifier).filter { $0.hasPrefix(identifierPrefix) }
            let previous = loadReservations()
            let elapsed = previous.filter { $0.fireAt <= now }
            requestAuthorizationIfEarned(center: center) { granted in
                guard refreshGeneration.isCurrent(generation) else { return }
                guard granted else {
                    refreshGeneration.performIfCurrent(generation) {
                        center.removePendingNotificationRequests(withIdentifiers: ordinary)
                        saveReservations(elapsed, now: now)
                    }
                    return
                }
                let calendar = Calendar.current
                let start = BookDay.startDate(for: context.day.id, fallback: context.day.date, calendar: calendar)
                let ordinaryHorizonEnd = calendar.date(byAdding: .day, value: 3, to: start)
                    ?? start.addingTimeInterval(3 * 86_400)
                let attentionHorizonEnd = calendar.date(
                    byAdding: .day,
                    value: AttentionProbeSchedule.horizonDays + 1,
                    to: start
                ) ?? start.addingTimeInterval(
                    Double(AttentionProbeSchedule.horizonDays + 1) * 86_400
                )
                var candidates: [BookInterruptionCandidate] = []
                var reservations: [String: SeatReservation] = [:]

                func add(
                    id: String,
                    dayID: String,
                    window: BookInterruptionWindow,
                    kind: BookInterruptionKind,
                    isSpecific: Bool = false,
                    priority: Int = 0,
                    fireAt: Date,
                    title: String,
                    body: String,
                    prompt: PromptWhisper? = nil,
                    outcome: DelayedOutcomePrompt? = nil,
                    attentionProbeID: String? = nil,
                    attentionCycle: Int? = nil,
                    allowedUntil: Date? = nil
                ) {
                    guard fireAt > now,
                          fireAt < (allowedUntil ?? ordinaryHorizonEnd) else { return }
                    let candidate = BookInterruptionCandidate(
                        id: id,
                        dayID: dayID,
                        window: window,
                        kind: kind,
                        isSpecific: isSpecific,
                        priority: priority,
                        expiresAt: fireAt
                    )
                    candidates.append(candidate)
                    reservations[id] = SeatReservation(
                        candidateID: id,
                        // Two Knocks a day share a window with a whisper; a
                        // seat-named identifier would let each overwrite the other.
                        identifier: kind == .attention
                            ? "\(identifierPrefix)knock-\(id)"
                            : seatRequestIdentifier(dayID: dayID, window: window),
                        dayID: dayID,
                        window: window,
                        kind: kind,
                        isSpecific: isSpecific,
                        fireAt: fireAt,
                        title: title,
                        body: body,
                        prompt: prompt,
                        outcome: outcome,
                        attentionProbeID: attentionProbeID,
                        attentionCycle: attentionCycle
                    )
                }

                let attention = context.attentionProbes.reconciled(now: now)
                for slot in AttentionProbeSchedule.slots(
                    ledger: attention,
                    startingAt: start,
                    now: now,
                    calendar: calendar
                ) {
                    let hour = calendar.component(.hour, from: slot.fireAt)
                    let sampleWindow: BookInterruptionWindow
                    switch context.cadence {
                    case .evening:
                        sampleWindow = .evening
                    case .both:
                        sampleWindow = hour < 16 ? .morning : .evening
                    case .inside, .morning:
                        sampleWindow = .morning
                    }
                    add(
                        id: slot.id,
                        dayID: slot.dayID,
                        window: sampleWindow,
                        kind: .attention,
                        isSpecific: true,
                        priority: 150,
                        fireAt: slot.fireAt,
                        title: "WHERE'S YOUR MIND?",
                        body: "Quick. Where was your mind just before I knocked?",
                        attentionProbeID: slot.id,
                        attentionCycle: slot.cycle,
                        allowedUntil: attentionHorizonEnd
                    )
                }

                for offset in 0..<3 {
                    guard let date = calendar.date(byAdding: .day, value: offset, to: start) else { continue }
                    let dayID = BookDay.id(for: date, calendar: calendar)
                    var morning = calendar.dateComponents([.year, .month, .day], from: date)
                    morning.hour = 11
                    morning.minute = 0
                    if let fire = calendar.date(from: morning) {
                        let promptDay = BookDay(
                            id: dayID,
                            date: calendar.startOfDay(for: date),
                            pages: offset == 0 ? context.day.pages : []
                        )
                        let ordinary = PromptWhisperRegistry.prompts(
                            for: promptDay,
                            inputs: context.inputs,
                            now: date,
                            count: 1
                        ).first
                        let sovereign = offset == 0 && context.whisperSovereign
                            ? PactVoices.sovereignWhisper(controller: context.whisperController)
                            : nil
                        let contextual = offset == 0
                            ? (context.eventWhisper ?? sovereign.map { ($0.title, $0.body) })
                            : nil
                        let prompt = contextual.map {
                            PromptWhisper(
                                id: "contextual-\(dayID)",
                                kind: .checkIn,
                                title: $0.0,
                                body: $0.1,
                                keepPrompt: $0.1,
                                tags: ["contextual-whisper"]
                            )
                        } ?? ordinary
                        if let prompt {
                            add(
                                id: contextual == nil ? "morning-\(dayID)" : "context-morning-\(dayID)",
                                dayID: dayID,
                                window: .morning,
                                kind: .ordinary,
                                isSpecific: contextual != nil,
                                priority: contextual == nil ? 0 : 80,
                                fireAt: fire,
                                title: prompt.title,
                                body: prompt.body,
                                prompt: prompt
                            )
                        }
                    }

                    let festival = offset == 0 ? context.festivalWhisper : nil
                    let interior = offset == 0 ? interiorWhisper(for: context.bookInterior) : nil
                    let braid = PactVoices.braidWhisper(controller: context.whisperController)
                    let eveningWhisper = festival
                        ?? interior
                        ?? (title: braid.title, body: braid.body)
                    var evening = calendar.dateComponents([.year, .month, .day], from: date)
                    evening.hour = festival == nil ? 20 : 18
                    evening.minute = festival == nil ? 45 : 0
                    if let fire = calendar.date(from: evening) {
                        add(
                            id: festival != nil
                                ? "festival-\(dayID)"
                                : interior != nil ? "interior-\(dayID)" : "evening-\(dayID)",
                            dayID: dayID,
                            window: .evening,
                            kind: festival != nil ? .festival : interior != nil ? .interior : .braid,
                            isSpecific: festival != nil || interior != nil,
                            priority: festival != nil ? 120 : interior != nil ? 70 : 0,
                            fireAt: fire,
                            title: eveningWhisper.title,
                            body: eveningWhisper.body
                        )
                    }
                }

                for weather in previous where weather.kind == .weather && weather.fireAt > now {
                    add(
                        id: weather.candidateID,
                        dayID: weather.dayID,
                        window: .morning,
                        kind: .weather,
                        isSpecific: true,
                        priority: 110,
                        fireAt: weather.fireAt,
                        title: weather.title,
                        body: weather.body,
                        prompt: weather.prompt
                    )
                }

                for outcome in previous where outcome.kind == .outcome && outcome.fireAt > now {
                    add(
                        id: outcome.candidateID,
                        dayID: outcome.dayID,
                        window: outcome.window,
                        kind: .outcome,
                        isSpecific: true,
                        priority: 95,
                        fireAt: outcome.fireAt,
                        title: outcome.title,
                        body: outcome.body,
                        outcome: outcome.outcome
                    )
                }

                for working in previous where working.kind == .working && working.fireAt > now {
                    add(
                        id: working.candidateID,
                        dayID: working.dayID,
                        window: working.window,
                        kind: .working,
                        isSpecific: true,
                        priority: 65,
                        fireAt: working.fireAt,
                        title: working.title,
                        body: working.body,
                        prompt: working.prompt
                    )
                }

                for charge in PeopleOfTheBook.preMeetingCharges(
                    ledger: context.people,
                    events: context.calendarEvents,
                    now: now
                ) {
                    let id = "person-\(charge.eventID)"
                    let dayID = BookDay.id(for: charge.fireAt, calendar: calendar)
                    let prompt = PromptWhisper(
                        id: id,
                        kind: .mission,
                        title: charge.title,
                        body: charge.body,
                        keepPrompt: charge.keepPrompt,
                        tags: charge.tags
                    )
                    add(
                        id: id,
                        dayID: dayID,
                        window: .morning,
                        kind: .person,
                        isSpecific: true,
                        priority: 115,
                        fireAt: charge.fireAt,
                        title: charge.title,
                        body: charge.body,
                        prompt: prompt
                    )
                }

                var reminded = remindedFavorIDs()
                for elective in context.electives where elective.isActive && !reminded.contains(elective.id) {
                    let due = elective.createdAt.addingTimeInterval(3 * 86_400)
                    guard due < ordinaryHorizonEnd else { continue }
                    let base = max(due, now)
                    var targetDay = calendar.startOfDay(for: base)
                    var components = calendar.dateComponents([.year, .month, .day], from: targetDay)
                    components.hour = 19
                    components.minute = 30
                    var fire = calendar.date(from: components) ?? base
                    if fire <= now || fire < due {
                        targetDay = calendar.date(byAdding: .day, value: 1, to: targetDay) ?? targetDay
                        components = calendar.dateComponents([.year, .month, .day], from: targetDay)
                        components.hour = 19
                        components.minute = 30
                        fire = calendar.date(from: components) ?? targetDay
                    }
                    let title = elective.bookFavorID == nil
                        ? "A quest is waiting in the flyleaf"
                        : "Your favor is under the ribbon"
                    let body = elective.bookFavorID == nil
                        ? "\(elective.characterName) is still hoping for “\(elective.title)”. Sentence, photo, or GPS proof completes it."
                        : "‘\(elective.title)’ is still wriggling. Bring back: \(elective.practiceShape)"
                    add(
                        id: "favor-\(elective.id)",
                        dayID: BookDay.id(for: fire, calendar: calendar),
                        window: .evening,
                        kind: .favor,
                        isSpecific: true,
                        priority: 100,
                        fireAt: fire,
                        title: title,
                        body: body
                    )
                }

                let consumed = Set(elapsed.map(\.seatID))
                let winners = BookInterruptionBudget.plan(
                    candidates: candidates,
                    cadence: context.cadence,
                    consumed: consumed,
                    lean: context.inputs.twinGates.interruptionLean
                ).winners.compactMap { reservations[$0.id] }

                refreshGeneration.performIfCurrent(generation) {
                    center.removePendingNotificationRequests(withIdentifiers: ordinary)
                    for reservation in winners {
                        center.add(notificationRequest(for: reservation, calendar: calendar))
                        if reservation.kind == .favor,
                           reservation.candidateID.hasPrefix("favor-") {
                            reminded.insert(String(reservation.candidateID.dropFirst("favor-".count)))
                        }
                    }
                    recordRemindedFavorIDs(reminded)
                    saveReservations(elapsed + winners, now: now)
                }
            }
        }
        #endif
    }

    #if canImport(UserNotifications)
    /// A late weather hinge may take today's still-future generic morning seat.
    /// It never displaces another specific lived-world interruption and never
    /// reopens a seat whose scheduled fire time has already passed.
    static func offerWeather(_ whisper: PromptWhisper, now: Date = Date()) async -> Bool {
        let cadence = BookWhisperCadence.resolved(
            bookWhispersEnabled: UserDefaults.standard.bool(forKey: "bookWhispersEnabled"),
            promptWhispersEnabled: UserDefaults.standard.bool(forKey: "promptWhispersEnabled")
        )
        guard cadence.allowsMorning else { return false }

        let calendar = Calendar.current
        let dayID = BookDay.id(for: now, calendar: calendar)
        let seatID = "\(dayID)|\(BookInterruptionWindow.morning.rawValue)"
        let existing = loadReservations()
        guard !existing.contains(where: { $0.seatID == seatID && $0.fireAt <= now }),
              !existing.contains(where: {
                  $0.seatID == seatID && $0.fireAt > now && $0.isSpecific
              }) else {
            return false
        }

        let center = UNUserNotificationCenter.current()
        let granted: Bool = await withCheckedContinuation { continuation in
            requestAuthorizationIfEarned(center: center) { granted in
                continuation.resume(returning: granted)
            }
        }
        guard granted else { return false }

        let pending: [UNNotificationRequest] = await withCheckedContinuation { continuation in
            center.getPendingNotificationRequests { continuation.resume(returning: $0) }
        }
        let specificPrefixes = [
            "\(identifierPrefix)person-",
            "\(identifierPrefix)person-charge-",
            "\(identifierPrefix)context-morning-",
            "\(identifierPrefix)weather-"
        ]
        let fixedMorningSeatIdentifier = seatRequestIdentifier(dayID: dayID, window: .morning)
        guard !pending.contains(where: { request in
            if request.identifier == fixedMorningSeatIdentifier {
                // A fixed-seat request without metadata is treated
                // conservatively: never overwrite a possibly specific hinge
                // when the local reservation ledger is missing or stale.
                return (request.content.userInfo["bookInterruptionSpecific"] as? Bool) ?? true
            }
            guard specificPrefixes.contains(where: request.identifier.hasPrefix) else { return false }
            let fireAt: Date?
            if let trigger = request.trigger as? UNCalendarNotificationTrigger {
                fireAt = trigger.nextTriggerDate()
            } else if let trigger = request.trigger as? UNTimeIntervalNotificationTrigger {
                fireAt = now.addingTimeInterval(trigger.timeInterval)
            } else {
                fireAt = nil
            }
            guard let fireAt else { return false }
            return calendar.isDate(fireAt, inSameDayAs: now)
        }) else {
            return false
        }

        let fireAt = now.addingTimeInterval(60)
        let weatherCandidate = BookInterruptionCandidate(
            id: "weather-\(dayID)",
            dayID: dayID,
            window: .morning,
            kind: .weather,
            isSpecific: true,
            priority: 110,
            expiresAt: fireAt
        )
        let existingCandidates = existing.filter {
            $0.seatID == seatID && $0.fireAt > now
        }.map {
            BookInterruptionCandidate(
                id: $0.candidateID,
                dayID: $0.dayID,
                window: $0.window,
                kind: $0.kind,
                isSpecific: $0.isSpecific,
                priority: 0,
                expiresAt: $0.fireAt
            )
        }
        let consumed = Set(existing.filter { $0.fireAt <= now }.map(\.seatID))
        guard BookInterruptionBudget.plan(
            candidates: existingCandidates + [weatherCandidate],
            cadence: cadence,
            consumed: consumed
        ).winners.contains(where: { $0.id == weatherCandidate.id }) else {
            return false
        }

        let reservation = SeatReservation(
            candidateID: weatherCandidate.id,
            identifier: seatRequestIdentifier(dayID: dayID, window: .morning),
            dayID: dayID,
            window: .morning,
            kind: .weather,
            isSpecific: true,
            fireAt: fireAt,
            title: whisper.title,
            body: whisper.body,
            prompt: whisper
        )
        let weatherContent = promptContent(whisper)
        weatherContent.userInfo["bookInterruptionSpecific"] = true
        weatherContent.userInfo["bookInterruptionKind"] = BookInterruptionKind.weather.rawValue
        weatherContent.userInfo["bookInterruptionDayID"] = dayID
        weatherContent.userInfo["bookInterruptionWindow"] = BookInterruptionWindow.morning.rawValue
        let request = UNNotificationRequest(
            identifier: reservation.identifier,
            content: weatherContent,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: 60, repeats: false)
        )
        // Do not invalidate a full reconcile until Weather has passed every
        // eligibility check. The seat is re-read under the same lock used by
        // the ordinary scheduler.
        var updatedReservations: [SeatReservation] = []
        let committed = refreshGeneration.supersedeIf({
            let currentCadence = BookWhisperCadence.resolved(
                bookWhispersEnabled: UserDefaults.standard.bool(forKey: "bookWhispersEnabled"),
                promptWhispersEnabled: UserDefaults.standard.bool(forKey: "promptWhispersEnabled")
            )
            guard currentCadence.allowsMorning else { return false }
            let current = loadReservations()
            let currentConsumed = Set(current.filter { $0.fireAt <= now }.map(\.seatID))
            let currentCandidates = current.filter {
                $0.seatID == seatID && $0.fireAt > now && !$0.isSpecific
            }.map {
                BookInterruptionCandidate(
                    id: $0.candidateID,
                    dayID: $0.dayID,
                    window: $0.window,
                    kind: $0.kind,
                    isSpecific: false,
                    priority: 0,
                    expiresAt: $0.fireAt
                )
            }
            let winner = BookInterruptionBudget.plan(
                candidates: currentCandidates + [weatherCandidate],
                cadence: currentCadence,
                consumed: currentConsumed
            ).winners.first { $0.dayID == dayID && $0.window == .morning }
            guard winner?.id == weatherCandidate.id,
                  !current.contains(where: {
                      $0.seatID == seatID && $0.fireAt > now && $0.isSpecific
                  }) else {
                return false
            }

            updatedReservations = current.filter { $0.seatID != seatID }
            updatedReservations.append(reservation)
            return true
        }, perform: {
            center.add(request)
            saveReservations(updatedReservations, now: now)
        })
        return committed
    }

    /// Reserves one already-governed interruption seat for an attributable
    /// delayed outcome. It may replace a generic whisper, never another
    /// specific lived-world hinge, and never creates a third daily seat.
    static func offerDelayedOutcome(
        _ prompt: DelayedOutcomePrompt,
        earliest: Date,
        now: Date = Date()
    ) async -> Bool {
        let cadence = BookWhisperCadence.resolved(
            bookWhispersEnabled: UserDefaults.standard.bool(forKey: "bookWhispersEnabled"),
            promptWhispersEnabled: UserDefaults.standard.bool(forKey: "promptWhispersEnabled")
        )
        guard cadence != .inside else { return false }

        let calendar = Calendar.current
        let preferredWindow: BookInterruptionWindow = cadence.allowsEvening ? .evening : .morning
        let hour = preferredWindow == .evening ? 20 : 11
        let minute = preferredWindow == .evening ? 15 : 0
        var chosen: (dayID: String, fireAt: Date)?
        for offset in 0..<4 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: calendar.startOfDay(for: now)) else {
                continue
            }
            var components = calendar.dateComponents([.year, .month, .day], from: day)
            components.hour = hour
            components.minute = minute
            guard let fireAt = calendar.date(from: components),
                  fireAt >= earliest,
                  fireAt > now else { continue }
            let dayID = BookDay.id(for: fireAt, calendar: calendar)
            let seatID = "\(dayID)|\(preferredWindow.rawValue)"
            let current = loadReservations()
            guard !current.contains(where: { $0.seatID == seatID && $0.fireAt <= now }),
                  !current.contains(where: {
                      $0.seatID == seatID && $0.fireAt > now && $0.isSpecific
                  }) else { continue }
            chosen = (dayID, fireAt)
            break
        }
        guard let chosen else { return false }

        let center = UNUserNotificationCenter.current()
        let granted: Bool = await withCheckedContinuation { continuation in
            requestAuthorizationIfEarned(center: center) { granted in
                continuation.resume(returning: granted)
            }
        }
        guard granted else { return false }

        let candidate = BookInterruptionCandidate(
            id: prompt.id,
            dayID: chosen.dayID,
            window: preferredWindow,
            kind: .outcome,
            isSpecific: true,
            priority: 95,
            expiresAt: chosen.fireAt
        )
        let reservation = SeatReservation(
            candidateID: candidate.id,
            identifier: seatRequestIdentifier(dayID: chosen.dayID, window: preferredWindow),
            dayID: chosen.dayID,
            window: preferredWindow,
            kind: .outcome,
            isSpecific: true,
            fireAt: chosen.fireAt,
            title: prompt.title,
            body: prompt.body,
            prompt: nil,
            outcome: prompt
        )
        let request = notificationRequest(for: reservation, calendar: calendar)
        var updated: [SeatReservation] = []
        return refreshGeneration.supersedeIf({
            let currentCadence = BookWhisperCadence.resolved(
                bookWhispersEnabled: UserDefaults.standard.bool(forKey: "bookWhispersEnabled"),
                promptWhispersEnabled: UserDefaults.standard.bool(forKey: "promptWhispersEnabled")
            )
            let seatID = reservation.seatID
            let current = loadReservations()
            guard currentCadence != .inside,
                  !current.contains(where: { $0.seatID == seatID && $0.fireAt <= now }),
                  !current.contains(where: {
                      $0.seatID == seatID && $0.fireAt > now && $0.isSpecific
                  }) else {
                return false
            }
            updated = current.filter { $0.seatID != seatID }
            updated.append(reservation)
            return true
        }, perform: {
            center.add(request)
            saveReservations(updated, now: now)
        })
    }

    /// Gives one future Working an existing morning/evening seat. This can
    /// replace an ordinary braid or prompt, but never another contextual hinge;
    /// the Book therefore remains inside the same two-seat daily budget.
    static func offerWorking(_ working: BookWorking, now: Date = Date()) async -> Bool {
        let cadence = BookWhisperCadence.resolved(
            bookWhispersEnabled: UserDefaults.standard.bool(forKey: "bookWhispersEnabled"),
            promptWhispersEnabled: UserDefaults.standard.bool(forKey: "promptWhispersEnabled")
        )
        let calendar = Calendar.current
        let hour = calendar.component(.hour, from: working.startsAt)
        let window: BookInterruptionWindow = hour < 16 ? .morning : .evening
        guard working.startsAt > now,
              (window == .morning ? cadence.allowsMorning : cadence.allowsEvening) else {
            return false
        }

        let dayID = BookDay.id(for: working.startsAt, calendar: calendar)
        let seatID = "\(dayID)|\(window.rawValue)"
        let candidateID = "book-working-\(working.id)"
        if loadReservations().contains(where: {
            $0.candidateID == candidateID && $0.fireAt > now
        }) {
            return true
        }
        let center = UNUserNotificationCenter.current()
        let granted: Bool = await withCheckedContinuation { continuation in
            requestAuthorizationIfEarned(center: center) { granted in
                continuation.resume(returning: granted)
            }
        }
        guard granted else { return false }

        let prompt = PromptWhisper(
            id: candidateID,
            kind: .mission,
            title: working.title,
            body: working.summons,
            keepPrompt: working.invitation,
            tags: ["book-working", "entity:\(working.initiatorID)"]
        )
        let candidate = BookInterruptionCandidate(
            id: prompt.id,
            dayID: dayID,
            window: window,
            kind: .working,
            isSpecific: true,
            priority: 65,
            expiresAt: working.startsAt
        )
        let reservation = SeatReservation(
            candidateID: candidate.id,
            identifier: seatRequestIdentifier(dayID: dayID, window: window),
            dayID: dayID,
            window: window,
            kind: .working,
            isSpecific: true,
            fireAt: working.startsAt,
            title: prompt.title,
            body: prompt.body,
            prompt: working.visit == nil ? prompt : nil
        )
        let request = notificationRequest(for: reservation, calendar: calendar)
        var updated: [SeatReservation] = []
        return refreshGeneration.supersedeIf({
            let currentCadence = BookWhisperCadence.resolved(
                bookWhispersEnabled: UserDefaults.standard.bool(forKey: "bookWhispersEnabled"),
                promptWhispersEnabled: UserDefaults.standard.bool(forKey: "promptWhispersEnabled")
            )
            let current = loadReservations()
            let currentConsumed = Set(current.filter { $0.fireAt <= now }.map(\.seatID))
            let currentCandidates = current.filter {
                $0.seatID == seatID && $0.fireAt > now
            }.map {
                BookInterruptionCandidate(
                    id: $0.candidateID,
                    dayID: $0.dayID,
                    window: $0.window,
                    kind: $0.kind,
                    isSpecific: $0.isSpecific,
                    priority: $0.isSpecific ? 140 : 0,
                    expiresAt: $0.fireAt
                )
            }
            guard BookInterruptionBudget.plan(
                candidates: currentCandidates + [candidate],
                cadence: currentCadence,
                consumed: currentConsumed
            ).winners.contains(where: { $0.id == candidate.id }) else {
                return false
            }
            updated = current.filter { $0.seatID != seatID }
            updated.append(reservation)
            return true
        }, perform: {
            center.add(request)
            saveReservations(updated, now: now)
        })
    }

    static func cancelWorking(_ working: BookWorking, now: Date = Date()) {
        let candidateID = "book-working-\(working.id)"
        // A concurrent refresh may already have copied the old reservation.
        // Retire that generation and the seat together so it cannot reappear.
        var reservations: [SeatReservation] = []
        refreshGeneration.supersedeIf({
            reservations = loadReservations()
            return reservations.contains { $0.candidateID == candidateID && $0.fireAt > now }
        }, perform: {
            let ids = reservations.filter { $0.candidateID == candidateID && $0.fireAt > now }.map(\.identifier)
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
            reservations.removeAll { $0.candidateID == candidateID && $0.fireAt > now }
            saveReservations(reservations, now: now)
        })
    }
    #endif

    static func refreshAnchorDoorbells(enabled: Bool, anchors: [AnchorRecord], now: Date = Date()) {
        #if canImport(UserNotifications) && canImport(CoreLocation)
        let center = UNUserNotificationCenter.current()
        let prefix = "book-whisper-doorbell-"
        center.getPendingNotificationRequests { pending in
            center.removePendingNotificationRequests(withIdentifiers: pending.map(\.identifier).filter { $0.hasPrefix(prefix) })
            // Anchor arrivals are foreground/in-app under the current location
            // permission contract. Remove only legacy external doorbells.
        }
        #endif
    }

    #if canImport(UserNotifications)
    static func registerPromptCategory() {
        let reply = UNTextInputNotificationAction(
            identifier: promptReplyActionIdentifier,
            title: "Keep it",
            options: [],
            textInputButtonTitle: "Keep",
            textInputPlaceholder: "One sentence..."
        )
        let category = UNNotificationCategory(
            identifier: promptCategoryIdentifier,
            actions: [reply],
            intentIdentifiers: [],
            options: []
        )
        let outcomeCategory = UNNotificationCategory(
            identifier: outcomeCategoryIdentifier,
            actions: [
                UNNotificationAction(
                    identifier: outcomeRealActionIdentifier,
                    title: "A real moment",
                    options: []
                ),
                UNNotificationAction(
                    identifier: outcomeFlickerActionIdentifier,
                    title: "A flicker",
                    options: []
                ),
                UNNotificationAction(
                    identifier: outcomeNothingActionIdentifier,
                    title: "Nothing",
                    options: []
                )
            ],
            intentIdentifiers: [],
            options: []
        )
        // Three answers in one tap each, and a sentence for anyone who wants
        // to say where. Somewhere good counts for the reader; only Grey goes
        // to the Curse (docs/the-knock-plan.md).
        let attentionCategory = UNNotificationCategory(
            identifier: attentionCategoryIdentifier,
            actions: [
                UNNotificationAction(
                    identifier: attentionHereActionIdentifier,
                    title: "Here",
                    options: []
                ),
                UNNotificationAction(
                    identifier: attentionSomewhereGoodActionIdentifier,
                    title: "Somewhere good",
                    options: []
                ),
                UNNotificationAction(
                    identifier: attentionElsewhereActionIdentifier,
                    title: "Grey",
                    options: []
                ),
                UNTextInputNotificationAction(
                    identifier: attentionSentenceActionIdentifier,
                    title: "Say where",
                    options: [],
                    textInputButtonTitle: "Keep",
                    textInputPlaceholder: "One sentence: where were you?"
                )
            ],
            intentIdentifiers: [],
            options: []
        )
        let center = UNUserNotificationCenter.current()
        center.getNotificationCategories { categories in
            var updated = categories.filter {
                $0.identifier != promptCategoryIdentifier
                    && $0.identifier != outcomeCategoryIdentifier
                    && $0.identifier != attentionCategoryIdentifier
                    && $0.identifier != GreyKnock.categoryIdentifier
            }
            updated.insert(category)
            updated.insert(outcomeCategory)
            updated.insert(attentionCategory)
            updated.insert(GreyKnock.category)
            center.setNotificationCategories(updated)
        }
    }

    #endif
}

#if canImport(UserNotifications)
/// Lets the Book's whispers show as banners even while the app is in the
/// foreground (iOS suppresses them by default without this).
final class BookWhisperPresenter: NSObject, UNUserNotificationCenterDelegate {
    static let shared = BookWhisperPresenter()
    @MainActor var onPromptReply: ((PromptWhisper, String) -> Void)?

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .list])
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        if response.notification.request.content.categoryIdentifier == GreyKnock.categoryIdentifier,
           let threatID = response.notification.request.content.userInfo["greyThreatID"] as? String {
            let sentence = (response as? UNTextInputNotificationResponse)?.userText
                .trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty
            Task { @MainActor in
                if response.actionIdentifier == GreyKnock.saveActionIdentifier, let sentence {
                    // Saved from the lock screen: the sentence is the rescue.
                    let vault = PlayerVault.shared
                    var ledger = vault.data.greyPageThreats ?? .empty
                    if GreyPageThreatEngine.resolve(threatID: threatID, rescued: true, line: sentence, in: &ledger) != nil {
                        vault.data.greyPageThreats = ledger
                        vault.save()
                    }
                } else if response.actionIdentifier == UNNotificationDefaultActionIdentifier {
                    UserDefaults.standard.set(threatID, forKey: GreyKnock.openKey)
                    NotificationCenter.default.post(name: .greyKnockOpenReceived, object: nil)
                }
                completionHandler()
            }
            return
        }

        if response.notification.request.content.categoryIdentifier == BookWhispers.attentionCategoryIdentifier {
            // Tapped open, not answered: the app asks on its own sheet.
            if response.actionIdentifier == UNNotificationDefaultActionIdentifier,
               let sample = Self.attentionSample(from: response.notification.request.content.userInfo) {
                KnockOpenStore.enqueue(KnockOpenRequest(
                    id: sample.id,
                    scheduledAt: sample.scheduledAt,
                    cycle: sample.cycle,
                    title: response.notification.request.content.title,
                    body: response.notification.request.content.body
                ))
                Task { @MainActor in
                    NotificationCenter.default.post(name: .knockOpenReceived, object: nil)
                    completionHandler()
                }
                return
            }
            let answer: AttentionProbeAnswer?
            var sentence: String?
            switch response.actionIdentifier {
            case BookWhispers.attentionHereActionIdentifier:
                answer = .here
            case BookWhispers.attentionSomewhereGoodActionIdentifier:
                answer = .somewhereGood
            case BookWhispers.attentionElsewhereActionIdentifier:
                answer = .elsewhere
            case BookWhispers.attentionSentenceActionIdentifier:
                sentence = (response as? UNTextInputNotificationResponse)?.userText
                    .trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty
                answer = sentence == nil ? nil : .noted
            default:
                answer = nil
            }
            guard let answer,
                  let sample = Self.attentionSample(
                    from: response.notification.request.content.userInfo
                  ) else {
                completionHandler()
                return
            }
            Task { @MainActor in
                let paused = Self.recordAttentionSampleHeadlessly(
                    id: sample.id,
                    scheduledAt: sample.scheduledAt,
                    cycle: sample.cycle,
                    answer: answer,
                    sentence: sentence
                )
                if paused {
                    Self.cancelPendingAttentionSamples(center: center)
                }
                completionHandler()
            }
            return
        }

        if response.notification.request.content.categoryIdentifier == BookWhispers.outcomeCategoryIdentifier {
            guard let prompt = Self.delayedOutcomePrompt(
                from: response.notification.request.content.userInfo
            ) else {
                completionHandler()
                return
            }
            if response.actionIdentifier == UNNotificationDefaultActionIdentifier {
                if let url = URL(string: "reenchanted://question") {
                    _ = ReEnchantedWidgetDeepLinkStore.enqueue(url)
                }
                Task { @MainActor in
                    NotificationCenter.default.post(
                        name: .reEnchantedWidgetDeepLinkReceived,
                        object: nil
                    )
                    completionHandler()
                }
                return
            }
            let outcome: (score: Int, code: String, line: String)?
            switch response.actionIdentifier {
            case BookWhispers.outcomeNothingActionIdentifier:
                outcome = (0, "nothing", "Nothing came of it.")
            case BookWhispers.outcomeFlickerActionIdentifier:
                outcome = (5, "flicker", "There was a flicker.")
            case BookWhispers.outcomeRealActionIdentifier:
                outcome = (8, "real-moment", "It became a real moment.")
            default:
                outcome = nil
            }
            guard let outcome else {
                completionHandler()
                return
            }
            Task { @MainActor in
                Self.recordDelayedOutcomeHeadlessly(
                    prompt: prompt,
                    score: outcome.score,
                    code: outcome.code,
                    line: outcome.line
                )
                completionHandler()
            }
            return
        }

        guard response.notification.request.content.categoryIdentifier == BookWhispers.promptCategoryIdentifier,
              let whisper = Self.promptWhisper(from: response.notification.request.content.userInfo) else {
            completionHandler()
            return
        }

        if response.actionIdentifier == UNNotificationDefaultActionIdentifier {
            _ = PromptWhisperOpenStore.enqueue(whisper)
            Task { @MainActor in
                NotificationCenter.default.post(name: .promptWhisperOpenReceived, object: nil)
            }
            completionHandler()
            return
        }

        guard response.actionIdentifier == BookWhispers.promptReplyActionIdentifier,
              let textResponse = response as? UNTextInputNotificationResponse else {
            completionHandler()
            return
        }

        let answer = textResponse.userText
        Task { @MainActor in
            if let onPromptReply {
                onPromptReply(whisper, answer)
                completionHandler()
                return
            }
            Self.keepPromptReplyHeadlessly(whisper: whisper, answer: answer)
            completionHandler()
        }
    }

    private static func attentionSample(
        from userInfo: [AnyHashable: Any]
    ) -> (id: String, scheduledAt: Date, cycle: Int)? {
        guard let id = userInfo["attentionProbeID"] as? String else { return nil }
        let scheduledInterval = (userInfo["attentionScheduledAt"] as? NSNumber)?.doubleValue
            ?? (userInfo["attentionScheduledAt"] as? Double)
            ?? Date().timeIntervalSince1970
        let cycle = (userInfo["attentionCycle"] as? NSNumber)?.intValue
            ?? (userInfo["attentionCycle"] as? Int)
            ?? 0
        return (id, Date(timeIntervalSince1970: scheduledInterval), cycle)
    }

    @MainActor
    @discardableResult
    private static func recordAttentionSampleHeadlessly(
        id: String,
        scheduledAt: Date,
        cycle: Int,
        answer: AttentionProbeAnswer,
        sentence: String? = nil
    ) -> Bool {
        let vault = PlayerVault.shared
        var ledger = vault.data.attentionProbes ?? .empty
        let now = Date()
        let isNewAnswer = !ledger.receipts.contains { $0.id == id }
        ledger.record(
            id: id,
            scheduledAt: scheduledAt,
            answeredAt: now,
            answer: answer,
            cycle: cycle,
            sentence: sentence,
            context: KnockMoment.snapshot(at: now)
        )
        vault.data.attentionProbes = ledger
        vault.save()
        // Beating the Curse at its own hour earns Belief, even from the lock
        // screen. Belief lives in standard defaults (`@AppStorage("beliefScore")`).
        let hourWin = isNewAnswer ? CurseFight.beliefForAnswer(knockID: id, answer: answer) : 0
        if hourWin > 0 {
            let defaults = UserDefaults.standard
            let belief = defaults.object(forKey: "beliefScore") as? Int ?? 30
            defaults.set(min(100, belief + hourWin), forKey: "beliefScore")
        }
        return ledger.pausedUntil != nil
    }

    private static func cancelPendingAttentionSamples(
        center: UNUserNotificationCenter
    ) {
        center.getPendingNotificationRequests { requests in
            let identifiers = requests.compactMap { request in
                request.content.categoryIdentifier == BookWhispers.attentionCategoryIdentifier
                    ? request.identifier
                    : nil
            }
            center.removePendingNotificationRequests(withIdentifiers: identifiers)
        }
    }

    private static func delayedOutcomePrompt(
        from userInfo: [AnyHashable: Any]
    ) -> DelayedOutcomePrompt? {
        guard let encoded = userInfo["delayedOutcomePrompt"] as? String,
              let data = Data(base64Encoded: encoded) else { return nil }
        return try? JSONDecoder().decode(DelayedOutcomePrompt.self, from: data)
    }

    @MainActor
    private static func recordDelayedOutcomeHeadlessly(
        prompt: DelayedOutcomePrompt,
        score: Int,
        code: String,
        line: String
    ) {
        let now = Date()
        let pulse = ReaderStatePulseRecord(
            id: "reader-state-pulse-\(prompt.id)",
            dimension: .delayedOutcome,
            score: score,
            answerCode: code,
            answerLine: line,
            note: nil,
            askedAt: prompt.askedAt,
            answeredAt: now,
            dayID: BookDay.id(for: now),
            context: nil,
            facets: ["notification-outcome"],
            target: prompt.target
        )
        let vault = PlayerVault.shared
        var pulses = vault.data.readerStatePulses ?? .empty
        pulses.record(pulse)
        vault.data.readerStatePulses = pulses
        var aliveness = vault.data.readerAliveness ?? .unwritten
        aliveness.ingest(pulse)
        vault.data.readerAliveness = aliveness
        vault.save()
    }

    private static func promptWhisper(from userInfo: [AnyHashable: Any]) -> PromptWhisper? {
        guard let id = userInfo["promptWhisperID"] as? String,
              let keepPrompt = userInfo["keepPrompt"] as? String,
              let title = userInfo["title"] as? String,
              let kindRaw = userInfo["kind"] as? String,
              let kind = PromptWhisper.Kind(rawValue: kindRaw) else {
            return nil
        }
        let body = userInfo["body"] as? String ?? keepPrompt
        let tagsRaw = userInfo["tags"] as? String ?? ""
        let tags = tagsRaw
            .split(separator: ",")
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let allowsPhoto = (userInfo["allowsPhoto"] as? NSNumber)?.boolValue
            ?? (userInfo["allowsPhoto"] as? Bool)
        return PromptWhisper(
            id: id,
            kind: kind,
            title: title,
            body: body,
            keepPrompt: keepPrompt,
            tags: tags,
            allowsPhoto: allowsPhoto
        )
    }

    @MainActor
    private static func keepPromptReplyHeadlessly(whisper: PromptWhisper, answer: String) {
        guard let page = PromptWhisperKeep.page(for: whisper, answer: answer, now: Date()) else { return }
        let legacyDays = BookStore.loadDays()
        let days = BookDatabase.loadDays(migratingFrom: legacyDays)
        let now = Date()
        let dayID = BookDay.id(for: now)
        var day = (try? BookDatabase.day(id: dayID)) ?? BookStore.today(from: days, now: now)
        day.pages.append(page)
        do {
            let databaseDays = try BookDatabase.upsert(day, fallbackDays: days)
            try? BookStore.saveDays(databaseDays)
            NotificationCenter.default.post(name: .promptWhisperKept, object: page)
        } catch {
            appLog.error("Prompt whisper keep failed: \(error.localizedDescription, privacy: .private)")
        }
    }
}
#endif

extension BookWhispers {
    /// Install the foreground presenter once, at launch.
    static func configureForegroundPresentation() {
        #if canImport(UserNotifications)
        registerPromptCategory()
        UNUserNotificationCenter.current().delegate = BookWhisperPresenter.shared
        #endif
    }

    /// Fire a one-off whisper ~10 seconds out so the reader can confirm the
    /// whole notification pipeline end to end.
    static func sendTestWhisper() {
        #if canImport(UserNotifications)
        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
            guard granted else { return }
            let content = UNMutableNotificationContent()
            content.title = "A test whisper"
            content.body = "If you can read this, my voice reaches you. (It waited about ten seconds.)"
            content.sound = BookSoundBank.notificationSound
            center.add(UNNotificationRequest(
                identifier: "book-test-whisper-\(UUID().uuidString)",
                content: content,
                trigger: UNTimeIntervalNotificationTrigger(timeInterval: 10, repeats: false)
            ))
        }
        #endif
    }
}

#if canImport(BackgroundTasks)
import BackgroundTasks
#endif

/// Foreground-only draft forge. Older releases scheduled it under
/// BGProcessing, but iOS withdraws the GPU there. The registered handler only
/// retires already-queued jobs; new model writing must be offered in a reader-
/// initiated foreground flow. Existing drafts remain adoptable until stale.
enum OvernightScribe {
    static let taskIdentifier = "app.reenchanted.book.overnight-scribe"
    static let freshnessWindow: TimeInterval = 18 * 3600

    private struct Draft: Codable {
        var generatedAt: Date
        var surface: SurfacePage
    }

    private struct ConnectionDrafts: Codable {
        var generatedAt: Date
        var drafts: [OvernightConnectionDraft]
    }

    private struct StrategyDraft: Codable {
        var generatedAt: Date
        var strategy: BookReenchantmentStrategy
    }

    static var draftURL: URL {
        let base = InsideCoverStore.containerURL
            ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("OvernightStoryPage.json")
    }

    static var connectionDraftsURL: URL {
        let base = InsideCoverStore.containerURL
            ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("OvernightConnections.json")
    }

    static var strategyDraftURL: URL {
        let base = InsideCoverStore.containerURL
            ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("OvernightReenchantmentStrategy.json")
    }

    static func register() {
        #if canImport(BackgroundTasks)
        BGTaskScheduler.shared.register(forTaskWithIdentifier: taskIdentifier, using: nil) { task in
            guard let task = task as? BGProcessingTask else { return }
            handle(task)
        }
        #endif
    }

    #if canImport(BackgroundTasks)
    private static func handle(_ task: BGProcessingTask) {
        AppMemoryLedger.record("overnight-scribe-retired-background-job")
        task.setTaskCompleted(success: true)
    }
    #endif

    static func writeDraft(now: Date = Date()) async -> Bool {
        #if NATIVE_LOCAL_BRAIN && canImport(MLXLLM) && canImport(MLXVLM) && canImport(MLXLMCommon) && canImport(MLXLMTokenizers) && canImport(MLXLMHFAPI) && canImport(MLX) && !targetEnvironment(simulator)
        guard LocalModelManager.report().state == .ready else { return false }
        // This method is for a future reader-initiated foreground opportunity;
        // never prepare the archive for a run that the GPU cannot finish.
        let appIsActive = await MainActor.run {
            UIApplication.shared.applicationState == .active
        }
        guard appIsActive, !LocalBrainForeground.shared.isLeaving else {
            AppMemoryLedger.record("overnight-scribe-no-gpu-in-background")
            return false
        }

        let prepared: (
            story: SurfacePage,
            writer: MLXStoryPageWriter,
            connections: [OvernightConnectionCandidate],
            ingredients: [BookInterpretationIngredient],
            strategyPacket: ReenchantmentStrategyPacket?
        ) = await MainActor.run {
            let days = BookDatabase.loadDays(migratingFrom: BookStore.loadDays())
            let day = BookStore.today(from: days)
            let priorDays = days.filter { $0.id != day.id }
            let vault = PlayerVault.shared.data
            var inputs = BookSourceInputs.from(insideCover: InsideCoverStore.load())
            inputs.days = days
            inputs.customCastMembers = (try? BookDatabase.customCastMembers(limit: 200)) ?? []
            inputs.selfFacts = (try? BookDatabase.selfFacts()) ?? []
            let events = (try? BookDatabase.narrativeEvents(limit: 160)) ?? []
            let memories = (try? BookDatabase.entityMemories(limit: 240)) ?? []
            inputs.entityBeliefOffsets = vault.entityBelief
            inputs.relationshipField = vault.relationshipField ?? [:]
            inputs.magicMoment = vault.magicMoment ?? MagicMomentState()
            inputs.bookObservations = vault.bookObservations ?? []
            inputs.bookReadingBoundaries = vault.bookReadingBoundaries ?? []
            inputs.readerLearning = vault.readerLearning ?? ReaderLearningModel()
            inputs.readerAliveness = vault.readerAliveness ?? .unwritten
            inputs.readerStatePulses = vault.readerStatePulses ?? .empty
            inputs.bookInterior = vault.bookInterior ?? BookInteriorState(awakenedAt: now)
            inputs.constellations = vault.constellations ?? []
            inputs.wagers = vault.wagers ?? []
            inputs.themes = vault.themes ?? []
            inputs.narrative = NarrativeSourceSnapshotBuilder.snapshot(
                from: events,
                memories: memories,
                beliefWeight: nil
            )
            inputs.overnightConnectionDrafts = vault.overnightConnectionDrafts ?? []
            inputs.chosenQuill = vault.chosenQuill
            let connections = OvernightConnectionReview.candidates(for: day, inputs: inputs, now: now)
            let packet = ReenchantmentStrategyPacketBuilder.make(inputs: inputs, now: now)
            let game = inputs.bookInterior.longGame
            let strategyPacket = NightGardenerReviewGate.shouldReview(
                packet: packet,
                activeStrategy: game?.activeStrategy,
                strategyHistory: game?.strategyHistory ?? [],
                now: now
            ) ? packet : nil
            return (
                NarrativeOSPageSourceAdapter.draftCandidate(for: day, inputs: inputs, now: now),
                MLXStoryPageWriter(days: days, customCast: inputs.customCastMembers),
                connections,
                OvernightConnectionReview.ingredients(inputs: inputs),
                strategyPacket
            )
        }

        var wroteSomething = false
        do {
            let prose = try await prepared.writer.write(surface: prepared.story)
            let story = prepared.story.preparedStoryPageCopy(
                prose: prose,
                slotID: SurfaceCadence.slotID(for: now, hours: 4)
            )
            let data = try JSONEncoder().encode(Draft(generatedAt: now, surface: story))
            try data.write(to: draftURL, options: [.atomic])
            wroteSomething = true
        } catch {
            appLog.error("Overnight scribe failed: \(error.localizedDescription, privacy: .private)")
        }

        if !prepared.connections.isEmpty,
           let packet = try? JSONEncoder().encode(prepared.connections),
           let candidateJSON = String(data: packet, encoding: .utf8),
           let ingredientPacket = try? JSONEncoder().encode(prepared.ingredients),
           let ingredientJSON = String(data: ingredientPacket, encoding: .utf8) {
            do {
                let response = try await MLXLocalTextGenerator.run(
                    prompt: """
                    CONNECTION CANDIDATES: frozen deterministic findings:
                    \(candidateJSON)

                    SHARED-HISTORY INGREDIENTS: exact lines and IDs:
                    \(ingredientJSON)

                    Return strict JSON with this exact shape:
                    {"connections":[{"candidateID":"exact supplied id","confidence":84,"headline":"short","interpretation":"one Book-voiced connection grounded in the evidence","question":"one curious question?","thesis":"a specific first-person Book opinion of 12-60 words that changes the angle","counterReading":"the strongest honest rival explanation in plain spoken language","falsifier":"If ... then I should revise this opinion.","whyItMatters":"why this could change how the reader sees an ordinary part of their life","surpriseHeadline":"optional short title","surpriseSynthesis":"optional 18-95 word Book-voiced reframe joining at least two supplied shared-history ingredients; deliver the insight, don't explain the machinery","surpriseWhyUnexpected":"why these exact pieces don't obviously belong together","surpriseIngredientIDs":["exact supplied ingredient id","another exact supplied ingredient id"],"surpriseConfidence":90}]}

                    Omit a candidate when you only have a paraphrase. A thesis must contain tension, stakes, or a changed angle, not merely say that a pattern exists. A surprise must make the ordinary life look different after reading it. Use exact supplied details. Never add an ID, event, motive, feeling, diagnosis, or biographical fact. Silence is better than a respectable observation.
                    """,
                    instructions: "You're the Book at its most perceptive. \(BookVoice.animismLine) Stay inside the supplied evidence. Write the connection with confidence; keep the counter-reading and erasure rule plain and short. Return strict JSON only.",
                    maxTokens: 1_180,
                    label: "overnight-interpretation-forge",
                    tags: ["overnight", "opinions", "surprise", "hidden-magic"],
                    temperature: 0.56,
                    topP: 0.88,
                    maxKVSize: 4_096,
                    presentation: .readingRoom,
                    publishesProgress: false
                )
                let drafts = OvernightConnectionReview.drafts(
                    from: response,
                    candidates: prepared.connections,
                    ingredients: prepared.ingredients,
                    now: now
                )
                if !drafts.isEmpty {
                    let data = try JSONEncoder().encode(ConnectionDrafts(generatedAt: now, drafts: drafts))
                    try data.write(to: connectionDraftsURL, options: [.atomic])
                    wroteSomething = true
                }
            } catch {
                appLog.error("Overnight connection review failed: \(error.localizedDescription, privacy: .private)")
            }
        }

        if let packet = prepared.strategyPacket {
            do {
                let naturalistText = try await MLXLocalTextGenerator.run(
                    prompt: NightGardenerPromptBuilder.naturalist(packet: packet),
                    instructions: "You're the Naturalist in the Book's Night Council. Stay inside the frozen evidence packet. Return strict JSON only. The object is lived aliveness outside the app, never engagement or a higher score.",
                    maxTokens: 980,
                    label: "night-gardener-naturalist",
                    tags: ["overnight", "night-gardener", "naturalist", "local-only"],
                    temperature: 0.52,
                    topP: 0.86,
                    maxKVSize: 4_096,
                    presentation: .readingRoom,
                    publishesProgress: false
                )
                guard let naturalist = NightGardenerJSON.decode(
                    NightGardenerNaturalistResponse.self,
                    from: naturalistText
                ), !naturalist.candidates.isEmpty else {
                    throw CocoaError(.coderReadCorrupt)
                }

                let hereticText = try await MLXLocalTextGenerator.run(
                    prompt: NightGardenerPromptBuilder.heretic(
                        packet: packet,
                        naturalist: naturalist
                    ),
                    instructions: "You're the Heretic in the Book's Night Council. Your loyalty is to the reader's real life and to disconfirming evidence, not to the Book's preferred story. Return strict JSON only.",
                    maxTokens: 900,
                    label: "night-gardener-heretic",
                    tags: ["overnight", "night-gardener", "heretic", "local-only"],
                    temperature: 0.38,
                    topP: 0.82,
                    maxKVSize: 4_096,
                    presentation: .readingRoom,
                    publishesProgress: false
                )
                guard let heretic = NightGardenerJSON.decode(
                    NightGardenerHereticResponse.self,
                    from: hereticText
                ), !heretic.assessments.isEmpty else {
                    throw CocoaError(.coderReadCorrupt)
                }

                let gardenerText = try await MLXLocalTextGenerator.run(
                    prompt: NightGardenerPromptBuilder.gardener(
                        packet: packet,
                        naturalist: naturalist,
                        heretic: heretic
                    ),
                    instructions: "You're the Gardener in the Book's Night Council. Propose one small falsifiable experiment or remain silent. You can't authorize action. Return strict JSON only.",
                    maxTokens: 640,
                    label: "night-gardener-gardener",
                    tags: ["overnight", "night-gardener", "gardener", "local-only"],
                    temperature: 0.48,
                    topP: 0.84,
                    maxKVSize: 4_096,
                    presentation: .readingRoom,
                    publishesProgress: false
                )
                guard let gardener = NightGardenerJSON.decode(
                    NightGardenerProposal.self,
                    from: gardenerText
                ) else {
                    throw CocoaError(.coderReadCorrupt)
                }

                switch BookReenchantmentStrategyValidator.validate(
                    packet: packet,
                    naturalist: naturalist,
                    heretic: heretic,
                    gardener: gardener,
                    aliveness: await MainActor.run {
                        PlayerVault.shared.data.readerAliveness ?? .unwritten
                    },
                    now: now
                ) {
                case .success(let strategy):
                    let data = try JSONEncoder().encode(
                        StrategyDraft(generatedAt: now, strategy: strategy)
                    )
                    try data.write(to: strategyDraftURL, options: [.atomic])
                    wroteSomething = true
                case .failure(let error):
                    appLog.info(
                        "Night Gardener produced no admissible strategy: \(error.rawValue, privacy: .public)"
                    )
                }
            } catch {
                appLog.error("Night Gardener failed: \(error.localizedDescription, privacy: .private)")
            }
        }
        return wroteSomething
        #else
        return false
        #endif
    }

    /// Returns the overnight draft if it is still fresh. The file is
    /// consumed either way so a stale draft never lingers.
    static func adoptDraft(now: Date = Date()) -> SurfacePage? {
        guard let data = try? Data(contentsOf: draftURL) else { return nil }
        try? FileManager.default.removeItem(at: draftURL)
        let decoder = JSONDecoder()
        guard let draft = try? decoder.decode(Draft.self, from: data),
              now.timeIntervalSince(draft.generatedAt) < freshnessWindow else {
            return nil
        }
        return draft.surface
    }

    /// Adopts the interpretation forge's grounded connection drafts. The file is
    /// consumed even when stale so yesterday's surprise cannot masquerade as
    /// a fresh noticing after its evidence has moved on.
    static func adoptConnectionDrafts(now: Date = Date()) -> [OvernightConnectionDraft] {
        guard let data = try? Data(contentsOf: connectionDraftsURL) else { return [] }
        try? FileManager.default.removeItem(at: connectionDraftsURL)
        guard let bundle = try? JSONDecoder().decode(ConnectionDrafts.self, from: data),
              now.timeIntervalSince(bundle.generatedAt) < freshnessWindow else { return [] }
        return bundle.drafts
    }

    /// Returns one already-validated, still-fresh strategy proposal. Adoption
    /// compares its evidence signature with a freshly rebuilt Observatory
    /// packet before it can enter the Long Game.
    static func adoptStrategyDraft(now: Date = Date()) -> BookReenchantmentStrategy? {
        guard let data = try? Data(contentsOf: strategyDraftURL) else { return nil }
        try? FileManager.default.removeItem(at: strategyDraftURL)
        guard let draft = try? JSONDecoder().decode(StrategyDraft.self, from: data),
              now.timeIntervalSince(draft.generatedAt) < freshnessWindow,
              draft.strategy.expiresAt > now else { return nil }
        return draft.strategy
    }
}

enum WeatherBell {
    static let taskIdentifier = "app.reenchanted.book.weather-bell"

    static func register() {
        #if canImport(BackgroundTasks)
        BGTaskScheduler.shared.register(forTaskWithIdentifier: taskIdentifier, using: nil) { task in
            guard let task = task as? BGAppRefreshTask else { return }
            handle(task)
        }
        #endif
    }

    static func scheduleNext(now: Date = Date()) {
        #if canImport(BackgroundTasks)
        let request = BGAppRefreshTaskRequest(identifier: taskIdentifier)
        request.earliestBeginDate = now.addingTimeInterval(2.5 * 3600)
        try? BGTaskScheduler.shared.submit(request)
        #endif
    }

    #if canImport(BackgroundTasks)
    private static func handle(_ task: BGAppRefreshTask) {
        scheduleNext()
        let work = Task {
            _ = await refresh()
            task.setTaskCompleted(success: true)
        }
        task.expirationHandler = { work.cancel() }
    }
    #endif

    static func refresh(now: Date = Date()) async -> Bool? {
        guard UserDefaults.standard.bool(forKey: "promptWhispersEnabled") else { return false }
        if let last = UserDefaults.standard.object(forKey: "weatherBellLastFired") as? Date,
           Calendar.current.isDate(last, inSameDayAs: now) { return false }
        do {
            let signal = try await withThrowingTaskGroup(of: WeatherSourceSignal.self) { group in
                group.addTask { try await WeatherLocationReader.requestWeatherSignal() }
                group.addTask {
                    try await Task.sleep(for: .seconds(15))
                    throw CancellationError()
                }
                let value = try await group.next()!
                group.cancelAll()
                return value
            }
            let text = [signal.phrase, signal.forecast].compactMap { $0 }.joined(separator: " ")
            guard let mission = PlayfulMissionRegistry.weatherBellMission(weatherText: text) else { return false }
            #if canImport(UserNotifications)
            let whisper = PromptWhisperRegistry.promptWhisper(from: mission)
            guard await BookWhispers.offerWeather(whisper, now: now) else { return false }
            #else
            return false
            #endif
            UserDefaults.standard.set(now, forKey: "weatherBellLastFired")
            return true
        } catch {
            return nil
        }
    }
}

/// All transient "I'm writing" state, extracted from ContentView:
/// prepared surfaces, in-flight flags, and retry/recovery bookkeeping for
/// every generated page family. Observable, so only views that read a given
/// property re-evaluate when it changes.
@Observable
final class GenerationCoordinator {
    var isBraiding = false
    var braidingStartedAt: Date?
    var lastBraidDuration: TimeInterval?
    var braidRecovery = BraidRecoveryState()
    var didAutoBraidTodayID: String?
    var automaticIlluminatedSurface: SurfacePage?
    var isPreparingAutomaticIllumination = false
    var preparedStoryPageSurface: SurfacePage?
    var isPreparingStoryPage = false
    var storyPageRecovery = PreparedPageRecoveryState()
    var preparedGossipPageSurface: SurfacePage?
    var isPreparingGossipPage = false
    var gossipPageRecovery = PreparedPageRecoveryState()
    var preparedFacultyResearchSurface: SurfacePage?
    var isPreparingFacultyResearchPage = false
    var facultyResearchRecovery = PreparedPageRecoveryState()
    var preparedLetterSurface: SurfacePage?
    var isPreparingLetterPage = false
    var letterPageRecovery = PreparedPageRecoveryState()
    var preparedBleedEditionSurface: SurfacePage?
    var isPreparingBleedEdition = false
    var bleedEditionRecovery = PreparedPageRecoveryState()
}

/// A tiny, bounded diagnostic/recovery copy of the last visible desk. Launch
/// curation never publishes this snapshot as interactive UI: the first cards a
/// reader can touch must come from the current session's curator.
enum LaunchDeskSnapshotStore {
    private static let defaultsKey = "launchDeskSnapshotV1"
    private static let maximumSurfaceBytes = 256 * 1_024
    private static let maximumSnapshotBytes = 640 * 1_024

    private struct Snapshot: Codable {
        var version: Int
        var dayID: String
        var savedAt: Date
        var surfaces: [SurfacePage]
    }

    /// Only same-day, bounded snapshots are eligible. A generated page can
    /// carry large embedded metadata; excluding an oversized card keeps this
    /// launch shortcut from quietly becoming another expensive archive.
    static func load(dayID: String, now: Date = Date()) -> [SurfacePage] {
        guard let data = InsideCoverStore.defaults.data(forKey: defaultsKey),
              data.count <= maximumSnapshotBytes,
              let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data),
              snapshot.version == 1,
              snapshot.dayID == dayID,
              now.timeIntervalSince(snapshot.savedAt) < 24 * 60 * 60 else {
            return []
        }
        return Array(snapshot.surfaces.prefix(3))
    }

    static func save(_ surfaces: [SurfacePage], dayID: String, now: Date = Date()) {
        let encoder = JSONEncoder()
        let bounded = surfaces.prefix(3).filter { surface in
            guard let data = try? encoder.encode(surface) else { return false }
            return data.count <= maximumSurfaceBytes
        }
        let snapshot = Snapshot(
            version: 1,
            dayID: dayID,
            savedAt: now,
            surfaces: Array(bounded)
        )
        guard let data = try? encoder.encode(snapshot),
              data.count <= maximumSnapshotBytes else { return }
        InsideCoverStore.defaults.set(data, forKey: defaultsKey)
    }
}

/// Owns PlayerVaultData on disk. Replaces five separate JSON-in-AppStorage
/// ledgers; migrates them once on first launch and then becomes the only
/// writer. Observable, so views tracking vault-backed values stay live.
@Observable
final class PlayerVault {
    static let shared = PlayerVault()

    /// The vault's one observable value.
    ///
    /// Deliberately a plain stored property. It is read from background work
    /// too (the local brain assembles its inputs from here), so anything that
    /// makes a read touch more than one field — a draft box, a batching flag —
    /// widens a race that a stored struct read does not have.
    var data: PlayerVaultData
    @ObservationIgnored private let persistenceQueue = DispatchQueue(
        label: "app.reenchanted.book.player-vault",
        qos: .utility
    )
    @ObservationIgnored private let persistenceLock = NSLock()
    @ObservationIgnored private var persistenceRevision: UInt64 = 0

    private static var fileURL: URL {
        let base = InsideCoverStore.containerURL
            ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("PlayerVault.json")
    }

    /// Posted on the main queue when a vault that couldn't be read at launch
    /// has been opened. Anything that copied vault values out while it was
    /// held has to read them again.
    static let didReopenNotification = Notification.Name("PlayerVaultDidReopen")

    /// True while the vault file exists but couldn't be read, which is what a
    /// launch behind the lock screen looks like. Nothing is written until it
    /// opens: a blank vault saved now would replace the reader's real one.
    @ObservationIgnored private var isHeld = false
    @ObservationIgnored private var unlockObservers: [NSObjectProtocol] = []

    private init() {
        switch PlayerVaultDisk.open(Self.fileURL) {
        case .opened(let decoded):
            data = decoded
            adopt(decoded, persist: false)
        case .salvaged(let decoded, _):
            PlayerVaultDisk.setAside(Self.fileURL)
            data = decoded
            adopt(decoded, persist: true)
        case .absent:
            data = Self.migrateFromLegacyLedgers()
            GuestCast.synchronize(with: data)
            persistImmediately(data)
        case .undecodable:
            PlayerVaultDisk.setAside(Self.fileURL)
            data = Self.migrateFromLegacyLedgers()
            GuestCast.synchronize(with: data)
            persistImmediately(data)
        case .unreadable:
            data = PlayerVaultData()
            isHeld = true
            waitForUnlock()
        }
    }

    private func waitForUnlock() {
        #if canImport(UIKit)
        let names = [UIApplication.protectedDataDidBecomeAvailableNotification, UIApplication.didBecomeActiveNotification]
        unlockObservers = names.map { name in
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.reopenIfHeld() }
            }
        }
        #endif
    }

    /// Tries the held vault again once the phone is unlocked. Still unreadable
    /// with the phone open means it isn't the lock: the file is moved aside,
    /// never deleted, and the Book starts again.
    @MainActor
    private func reopenIfHeld() {
        guard persistenceLock.withLock({ isHeld }) else { return }
        switch PlayerVaultDisk.open(Self.fileURL) {
        case .unreadable:
            #if canImport(UIKit)
            guard UIApplication.shared.isProtectedDataAvailable else { return }
            #endif
            PlayerVaultDisk.setAside(Self.fileURL)
            release(Self.migrateFromLegacyLedgers(), persist: true)
        case .opened(let decoded):
            release(decoded, persist: false)
        case .salvaged(let decoded, _):
            PlayerVaultDisk.setAside(Self.fileURL)
            release(decoded, persist: true)
        case .absent:
            release(Self.migrateFromLegacyLedgers(), persist: true)
        case .undecodable:
            PlayerVaultDisk.setAside(Self.fileURL)
            release(Self.migrateFromLegacyLedgers(), persist: true)
        }
        NotificationCenter.default.post(name: Self.didReopenNotification, object: self)
    }

    @MainActor
    private func release(_ opened: PlayerVaultData, persist: Bool) {
        unlockObservers.forEach { NotificationCenter.default.removeObserver($0) }
        unlockObservers = []
        persistenceLock.withLock { isHeld = false }
        data = opened
        adopt(opened, persist: persist)
    }

    /// First-run bookkeeping for a vault read from disk, then the Guest Cast.
    private func adopt(_ opened: PlayerVaultData, persist: Bool) {
        var decoded = opened
        let storedFirstRunProgress = decoded.firstRunEngaged
        // One-time seed: first-run steps used to advance on served-history
        // alone. Anyone already served a step under that rule counts as
        // engaged, so onboarding never replays for existing readers.
        if decoded.firstRunEngaged == nil {
            // A launch desk is curated underneath the Inscription. If the app
            // was interrupted mid-onboarding, its hidden Welcome may already
            // be in served history even though the reader never saw it. Only
            // use the legacy served-history migration for Books whose story
            // onboarding was already complete; an in-progress Inscription
            // starts an explicit empty engagement ledger instead.
            if UserDefaults.standard.bool(forKey: "didCompleteStoryOnboarding") {
                decoded.firstRunEngaged = FirstRunPageSequence.seededEngagementKeys(
                    fromServedHistory: decoded.surfaceHistory ?? [:]
                )
            } else {
                // A new Book starts under the open-leaf rule: nothing served
                // underneath onboarding may count as seen later.
                decoded.firstRunEngaged = [FirstRunPageSequence.servedGuidanceMigrationKey]
            }
        }
        // Previously shown introductions stay retired across updates even
        // if this vault already had the old interaction-only ledger. Once:
        // since then, a lesson is seen when it's on an open leaf.
        if UserDefaults.standard.bool(forKey: "didCompleteStoryOnboarding") {
            decoded.firstRunEngaged = FirstRunPageSequence.promotingLegacyServedGuidance(
                in: decoded.firstRunEngaged ?? [],
                history: decoded.surfaceHistory ?? [:]
            )
        }
        data = decoded
        if persist || decoded.firstRunEngaged != storedFirstRunProgress {
            persistImmediately(decoded)
        }
        GuestCast.synchronize(with: decoded)
    }

    /// Applies several field changes as a single observable mutation.
    ///
    /// `data` is one observable property, so *any* assignment through it:
    /// `vault.data.readerLearning = …`: invalidates every view that reads any
    /// part of the vault. A run of consecutive field writes therefore rebuilt
    /// the whole desk once per field. Compute the new values first, then apply
    /// them here in one pass.
    ///
    /// Do not nest calls, and do not read `vault.data` inside the closure
    /// expecting to see the changes being made: the draft is only published
    /// when the closure returns.
    func mutate(_ change: (inout PlayerVaultData) -> Void) {
        var draft = data
        change(&draft)
        GuestCast.synchronize(with: draft)
        data = draft
    }

    func save() {
        // The observable in-memory value is authoritative during the session.
        // JSON encoding plus an atomic file replacement used to run inline on
        // every tap/keep/economy tick, producing visible interaction hitches.
        // Coalesce bursts and serialize the durable writes on a utility queue.
        let snapshot = data
        GuestCast.synchronize(with: snapshot)
        let url = Self.fileURL
        persistenceLock.lock()
        guard !isHeld else {
            persistenceLock.unlock()
            return
        }
        persistenceRevision &+= 1
        let revision = persistenceRevision
        persistenceLock.unlock()

        persistenceQueue.asyncAfter(deadline: .now() + 0.08) { [weak self] in
            guard let self else { return }
            self.persistenceLock.lock()
            let isLatest = revision == self.persistenceRevision
            self.persistenceLock.unlock()
            guard isLatest else { return }
            guard let bytes = try? JSONEncoder().encode(snapshot) else { return }
            try? SensitiveFileProtection.write(bytes, to: url)
        }
    }

    /// A recovery handoff cannot retire its retry marker until this write lands.
    /// Keep encoding and file I/O on the same serial queue as ordinary saves.
    @MainActor
    func saveDurably() async throws {
        let snapshot = data
        GuestCast.synchronize(with: snapshot)
        let url = Self.fileURL
        let held = persistenceLock.withLock {
            persistenceRevision &+= 1
            return isHeld
        }
        // The caller keeps its retry marker; the write happens after unlock.
        guard !held else { throw CocoaError(.fileReadNoPermission) }
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            persistenceQueue.async {
                do {
                    let bytes = try JSONEncoder().encode(snapshot)
                    try SensitiveFileProtection.write(bytes, to: url)
                    continuation.resume()
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    private func persistImmediately(_ snapshot: PlayerVaultData) {
        guard !persistenceLock.withLock({ isHeld }),
              let bytes = try? JSONEncoder().encode(snapshot) else { return }
        try? SensitiveFileProtection.write(bytes, to: Self.fileURL)
    }

    /// One-time migration from the old per-ledger AppStorage keys. The old
    /// keys are left in place (never written again) as a safety copy.
    private static func migrateFromLegacyLedgers() -> PlayerVaultData {
        let defaults = UserDefaults.standard
        var migrated = PlayerVaultData()
        let decoder = JSONDecoder()
        if let raw = defaults.string(forKey: "anchorLedgerV1")?.data(using: .utf8),
           let anchors = try? decoder.decode([AnchorRecord].self, from: raw) {
            migrated.anchors = anchors.filter { !AnchorRegistry.retiredAnchorIDs.contains($0.id) }
        }
        if let raw = defaults.string(forKey: "unwrittenElectivesV1")?.data(using: .utf8),
           let electives = try? decoder.decode([UnwrittenElective].self, from: raw) {
            migrated.electives = electives
        }
        if let raw = defaults.string(forKey: "entityBeliefLedger")?.data(using: .utf8),
           let ledger = try? decoder.decode([String: Int].self, from: raw) {
            migrated.entityBelief = ledger
        }
        if let raw = defaults.string(forKey: "pageBeliefLedger")?.data(using: .utf8),
           let ledger = try? decoder.decode([String: Int].self, from: raw) {
            migrated.pageBelief = ledger
        }
        if let raw = defaults.string(forKey: "marginTutorSeenV1")?.data(using: .utf8),
           let seen = try? decoder.decode([String].self, from: raw) {
            migrated.tutorSeen = seen
        }
        // A newly created vault must never look eligible for the legacy
        // served-history migration on its second launch.
        migrated.firstRunEngaged = []
        return migrated
    }
}


#if canImport(EventKit)
import EventKit
#endif

/// The Calendar Doorway: reads today's and tomorrow's real events so the
/// curator can feel the day's hinges. Nothing leaves the device.
enum CalendarDoorway {
    enum AccessState: Equatable {
        case unavailable
        case notDetermined
        case authorized
        case denied
    }

    static var isAvailable: Bool {
        #if canImport(EventKit)
        return true
        #else
        return false
        #endif
    }

    static var accessState: AccessState {
        #if canImport(EventKit)
        switch EKEventStore.authorizationStatus(for: .event) {
        case .notDetermined:
            return .notDetermined
        case .authorized, .fullAccess:
            return .authorized
        case .denied, .restricted, .writeOnly:
            return .denied
        @unknown default:
            return .denied
        }
        #else
        return .unavailable
        #endif
    }

    static func upcomingEvents(
        now: Date = Date(),
        horizonDays: Int = 2
    ) async -> [CalendarEventSignal] {
        #if canImport(EventKit)
        let store = EKEventStore()
        // Don't ask again on every foreground/press refresh, and don't mistake
        // a denied read for an empty calendar. The caller displays accessState.
        switch accessState {
        case .authorized:
            break
        case .notDetermined:
            let granted: Bool
            if #available(iOS 17.0, *) {
                granted = (try? await store.requestFullAccessToEvents()) ?? false
            } else {
                granted = (try? await store.requestAccess(to: .event)) ?? false
            }
            guard granted else { return [] }
            store.reset()
        case .denied, .unavailable:
            return []
        }
        let calendar = Calendar.current
        let days = max(1, min(7, horizonDays))
        let window = CalendarEventSignal.readingWindow(now: now, horizonDays: days, calendar: calendar)
        let predicate = store.predicateForEvents(withStart: window.start, end: window.end, calendars: nil)
        return store.events(matching: predicate)
            .sorted { $0.startDate < $1.startDate }
            .prefix(256)
            .map { event in
                CalendarEventSignal(
                    id: event.eventIdentifier ?? UUID().uuidString,
                    title: event.title ?? "an unnamed appointment",
                    startsAt: event.startDate,
                    endsAt: event.endDate,
                    isAllDay: event.isAllDay
                )
            }
        #else
        return []
        #endif
    }

    static var accessProblem: String? {
        switch accessState {
        case .authorized: return nil
        case .notDetermined: return "Calendar access hasn't been granted yet. Open Calendar Doorway in the Colophon to connect it."
        case .denied: return "Calendar access is off. In Settings, allow ReEnchanted full calendar access to include your appointments."
        case .unavailable: return "Calendar access is unavailable on this device."
        }
    }
}

/// Writes the world back out into the reader's real Reminders and Calendar -
/// the most literal way the Book bleeds off the screen. Ordinary methods are
/// user-initiated; Workings require the separate standing authority pact.
enum EventKitWriter {
    static func addReminder(title: String, notes: String, due: Date?) async -> Bool {
        #if canImport(EventKit)
        let store = EKEventStore()
        let granted: Bool
        if #available(iOS 17.0, *) {
            granted = (try? await store.requestFullAccessToReminders()) ?? false
        } else {
            granted = (try? await store.requestAccess(to: .reminder)) ?? false
        }
        guard granted else { return false }
        let reminder = EKReminder(eventStore: store)
        reminder.title = title
        reminder.notes = notes
        reminder.calendar = store.defaultCalendarForNewReminders()
        if let due {
            reminder.dueDateComponents = Calendar.current.dateComponents(
                [.year, .month, .day, .hour, .minute], from: due
            )
            reminder.addAlarm(EKAlarm(absoluteDate: due))
        }
        do { try store.save(reminder, commit: true); return true } catch { return false }
        #else
        return false
        #endif
    }

    static func addEvent(title: String, notes: String, start: Date, end: Date) async -> Bool {
        #if canImport(EventKit)
        let store = EKEventStore()
        let granted: Bool
        if #available(iOS 17.0, *) {
            granted = (try? await store.requestFullAccessToEvents()) ?? false
        } else {
            granted = (try? await store.requestAccess(to: .event)) ?? false
        }
        guard granted, let calendar = store.defaultCalendarForNewEvents else { return false }
        let event = EKEvent(eventStore: store)
        event.title = title
        event.notes = notes
        event.startDate = start
        event.endDate = end
        event.calendar = calendar
        do { try store.save(event, span: .thisEvent, commit: true); return true } catch { return false }
        #else
        return false
        #endif
    }

    static func addAcademySessionEvent(sessionID: String, title: String, notes: String, room: String, start: Date, end: Date) async -> Bool {
        #if canImport(EventKit)
        let store = EKEventStore()
        let granted: Bool
        if #available(iOS 17.0, *) {
            granted = (try? await store.requestFullAccessToEvents()) ?? false
        } else {
            granted = (try? await store.requestAccess(to: .event)) ?? false
        }
        guard granted, let calendar = store.defaultCalendarForNewEvents else { return false }

        let marker = "ReEnchanted Academy Session: \(sessionID)"
        let searchStart = start.addingTimeInterval(-60)
        let searchEnd = end.addingTimeInterval(60)
        let predicate = store.predicateForEvents(withStart: searchStart, end: searchEnd, calendars: [calendar])
        if store.events(matching: predicate).contains(where: { event in
            event.title == title &&
            abs(event.startDate.timeIntervalSince(start)) < 60 &&
            (event.notes ?? "").contains(marker)
        }) {
            return true
        }

        let event = EKEvent(eventStore: store)
        event.title = title
        event.notes = [notes, marker].filter { !$0.isEmpty }.joined(separator: "\n\n")
        event.location = room
        event.startDate = start
        event.endDate = end
        event.calendar = calendar
        do { try store.save(event, span: .thisEvent, commit: true); return true } catch { return false }
        #else
        return false
        #endif
    }

    static func arrangeBookWorking(_ working: BookWorking) async -> Bool {
        #if canImport(EventKit)
        let store = EKEventStore()
        let granted: Bool
        if #available(iOS 17.0, *) {
            granted = (try? await store.requestFullAccessToEvents()) ?? false
        } else {
            granted = (try? await store.requestAccess(to: .event)) ?? false
        }
        guard granted, let fallback = store.defaultCalendarForNewEvents else { return false }
        let marker = "ReEnchanted Working: \(working.id)"
        let predicate = store.predicateForEvents(
            withStart: working.startsAt.addingTimeInterval(-60),
            end: working.endsAt.addingTimeInterval(60),
            calendars: nil
        )
        if store.events(matching: predicate).contains(where: { ($0.notes ?? "").contains(marker) }) {
            return true
        }

        let calendarTitle = "ReEnchanted: Openings"
        let calendar: EKCalendar
        if let existing = store.calendars(for: .event).first(where: { $0.title == calendarTitle }) {
            calendar = existing
        } else {
            let proposed = EKCalendar(for: .event, eventStore: store)
            proposed.title = calendarTitle
            proposed.source = fallback.source
            if (try? store.saveCalendar(proposed, commit: true)) != nil {
                calendar = proposed
            } else {
                calendar = fallback
            }
        }
        let event = EKEvent(eventStore: store)
        event.title = working.title
        if working.visit != nil { event.availability = .free }
        event.notes = [working.invitation, "Arranged by \(working.initiatorName).", marker]
            .joined(separator: "\n\n")
        event.startDate = working.startsAt
        event.endDate = working.endsAt
        event.calendar = calendar
        do { try store.save(event, span: .thisEvent, commit: true); return true } catch { return false }
        #else
        return false
        #endif
    }

    static func removeBookWorking(_ working: BookWorking) async -> Bool {
        #if canImport(EventKit)
        let store = EKEventStore()
        let status = EKEventStore.authorizationStatus(for: .event)
        if #available(iOS 17.0, *) {
            guard status == .fullAccess else { return false }
        } else {
            guard status == .authorized else { return false }
        }
        let marker = "ReEnchanted Working: \(working.id)"
        let predicate = store.predicateForEvents(
            withStart: working.startsAt.addingTimeInterval(-60),
            end: working.endsAt.addingTimeInterval(60),
            calendars: nil
        )
        let matches = store.events(matching: predicate).filter { ($0.notes ?? "").contains(marker) }
        do {
            for event in matches { try store.remove(event, span: .thisEvent, commit: false) }
            if !matches.isEmpty { try store.commit() }
            return true
        } catch {
            return false
        }
        #else
        return false
        #endif
    }
}

#if canImport(MapKit)
import MapKit
#endif

/// Scouts real named places near the player via Apple Maps POI search, so
/// characters can send them to places that actually exist. Results are
/// cached for days and the category pool rotates weekly so quests vary.
enum LocalPlacesScout {
    struct Cache: Codable {
        var fetchedAt: Date
        var latitude: Double
        var longitude: Double
        var places: [LocalPlaceSignal]
    }

    static let cacheKey = "localPlacesCacheV1"
    static let staleAfter: TimeInterval = 5 * 86_400
    static let moveThresholdMeters = 12_000.0

    static let categoryPool = [
        "diner", "bakery", "coffee shop", "hardware store", "bookstore",
        "thrift store", "antiques", "farm stand", "library", "park",
        "ice cream", "pizza", "fish market", "garden center", "barber shop",
        "harbor", "marina", "waterfront", "trail", "train station"
    ]

    static func cachedPlaces() -> [LocalPlaceSignal] {
        guard let raw = UserDefaults.standard.string(forKey: cacheKey)?.data(using: .utf8),
              let cache = try? JSONDecoder().decode(Cache.self, from: raw) else {
            return []
        }
        return cache.places
    }

    static func refreshIfNeeded(now: Date = Date()) async -> [LocalPlaceSignal] {
        #if canImport(MapKit)
        guard let coordinate = try? await AnchorLocationReader.requestLocation() else {
            return cachedPlaces()
        }
        return await refreshIfNeeded(
            latitude: coordinate.latitude,
            longitude: coordinate.longitude,
            now: now
        )
        #else
        return []
        #endif
    }

    /// Uses a coordinate from the shared foreground context read. Map search is
    /// still cached for days and only reruns after meaningful travel.
    static func refreshIfNeeded(
        latitude: Double,
        longitude: Double,
        now: Date = Date()
    ) async -> [LocalPlaceSignal] {
        #if canImport(MapKit)
        var existing: Cache?
        if let raw = UserDefaults.standard.string(forKey: cacheKey)?.data(using: .utf8) {
            existing = try? JSONDecoder().decode(Cache.self, from: raw)
        }
        if let existing,
           now.timeIntervalSince(existing.fetchedAt) < staleAfter,
           AnchorMath.distanceMeters(
               fromLatitude: existing.latitude, longitude: existing.longitude,
               toLatitude: latitude, longitude: longitude
           ) < moveThresholdMeters {
            return existing.places
        }

        // Rotate five categories per refresh so the pool changes weekly.
        let week = Calendar.current.component(.weekOfYear, from: now)
        let rotated = (0..<5).map { categoryPool[(week * 3 + $0 * 2) % categoryPool.count] }
        var found: [LocalPlaceSignal] = []
        let region = MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: latitude, longitude: longitude),
            latitudinalMeters: 24_000,
            longitudinalMeters: 24_000
        )
        for category in rotated {
            let request = MKLocalSearch.Request()
            request.naturalLanguageQuery = category
            request.region = region
            request.resultTypes = .pointOfInterest
            guard let response = try? await MKLocalSearch(request: request).start() else { continue }
            for item in response.mapItems.prefix(3) {
                guard let name = item.name, !name.isEmpty else { continue }
                let location = item.placemark.coordinate
                let meters = AnchorMath.distanceMeters(
                    fromLatitude: latitude, longitude: longitude,
                    toLatitude: location.latitude, longitude: location.longitude
                )
                guard meters < 25_000 else { continue }
                let distance = meters < 1_500
                    ? "\(Int(meters)) m"
                    : String(format: "%.1f km", meters / 1000)
                found.append(LocalPlaceSignal(
                    id: "place-\(name.stableHash)",
                    name: name,
                    category: category,
                    // The pool above is a list of things to *search for*, not a
                    // taxonomy — "coffee shop" is a query. What a result
                    // actually is comes from Maps either way, so the scout
                    // records the same key the anchoring path does instead of
                    // leaving quest places with no kind at all.
                    categoryKey: PlaceKind.key(fromCategoryRawValue: item.pointOfInterestCategory?.rawValue),
                    distanceLabel: distance,
                    locality: item.placemark.locality ?? "",
                    latitude: location.latitude,
                    longitude: location.longitude
                ))
            }
        }
        var seen = Set<String>()
        let places = found.filter { seen.insert($0.name).inserted }
        guard !places.isEmpty else { return existing?.places ?? [] }
        let cache = Cache(fetchedAt: now, latitude: latitude, longitude: longitude, places: places)
        if let data = try? JSONEncoder().encode(cache), let encoded = String(data: data, encoding: .utf8) {
            UserDefaults.standard.set(encoded, forKey: cacheKey)
        }
        AppMemoryLedger.record("places-scouted-\(places.count)")
        return places
        #else
        return []
        #endif
    }

    /// A fresh, tight search for the explicit act of making an Anchor. Unlike
    /// the broad cached quest scout above, this asks what may be beneath the
    /// reader's feet right now and returns only nearby candidates for them to
    /// confirm. A Maps result is never treated as proof on its own.
    static func anchorCandidates(
        latitude: Double,
        longitude: Double,
        radiusMeters: Double = 220
    ) async -> [LocalPlaceSignal] {
        #if canImport(MapKit)
        let center = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        let request = MKLocalPointsOfInterestRequest(
            center: center,
            radius: max(80, min(radiusMeters, 500))
        )
        guard let response = try? await MKLocalSearch(request: request).start() else { return [] }

        let places = response.mapItems.compactMap { item -> (LocalPlaceSignal, Double)? in
            guard let name = item.name?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !name.isEmpty else { return nil }
            let location = item.placemark.coordinate
            let meters = AnchorMath.distanceMeters(
                fromLatitude: latitude,
                longitude: longitude,
                toLatitude: location.latitude,
                longitude: location.longitude
            )
            guard meters <= radiusMeters else { return nil }
            let category = readableCategory(item.pointOfInterestCategory?.rawValue)
            let categoryKey = PlaceKind.key(fromCategoryRawValue: item.pointOfInterestCategory?.rawValue)
            let distance = meters < 1_000
                ? "\(Int(meters.rounded())) m"
                : String(format: "%.1f km", meters / 1_000)
            let stableKey = "\(name)-\(location.latitude)-\(location.longitude)"
            return (
                LocalPlaceSignal(
                    id: "anchor-place-\(stableKey.stableHash)",
                    name: name,
                    category: category,
                    categoryKey: categoryKey,
                    distanceLabel: distance,
                    locality: item.placemark.locality ?? "",
                    latitude: location.latitude,
                    longitude: location.longitude
                ),
                meters
            )
        }
        .sorted { $0.1 < $1.1 }

        var seen = Set<String>()
        return places
            .map(\.0)
            .filter { seen.insert("\($0.name.lowercased())|\($0.category.lowercased())").inserted }
            .prefix(6)
            .map { $0 }
        #else
        return []
        #endif
    }

    private static func readableCategory(_ raw: String?) -> String {
        guard var value = raw?.trimmingCharacters(in: .whitespacesAndNewlines),
              !value.isEmpty else { return "place" }
        value = value
            .replacingOccurrences(of: "MKPOICategory", with: "")
            .replacingOccurrences(of: "_", with: " ")
            .replacingOccurrences(of: "-", with: " ")
        let spaced = value.reduce(into: "") { result, character in
            if character.isUppercase,
               let last = result.last,
               last.isLowercase {
                result.append(" ")
            }
            result.append(character)
        }
        return spaced.trimmingCharacters(in: .whitespacesAndNewlines).lowercased().nonEmpty ?? "place"
    }
}

enum QuestLocationProof {
    static let defaultRadiusMeters = 180.0

    static func verify(elective: UnwrittenElective) async -> (success: Bool, summary: String) {
        guard let targetLatitude = elective.targetLatitude,
              let targetLongitude = elective.targetLongitude,
              let placeName = elective.targetPlaceName?.nonEmpty else {
            return (false, "This quest doesn't have a GPS destination attached.")
        }
        do {
            let current = try await AnchorLocationReader.requestLocation()
            let meters = AnchorMath.distanceMeters(
                fromLatitude: current.latitude,
                longitude: current.longitude,
                toLatitude: targetLatitude,
                longitude: targetLongitude
            )
            let radius = elective.targetRadiusMeters ?? defaultRadiusMeters
            let distance = meters < 1_000
                ? "\(Int(meters.rounded())) m"
                : String(format: "%.1f km", meters / 1000)
            if meters <= radius {
                return (true, "GPS proof: within \(distance) of \(placeName).")
            }
            return (false, "GPS says you are \(distance) from \(placeName). Get within \(Int(radius)) m and try again.")
        } catch {
            return (false, error.localizedDescription)
        }
    }
}

enum CompassPlaceMemory {
    static let storageKey = "compassKnownPlacesV1"

    static func knownPlaces() -> [CompassKnownPlace] {
        migrateLegacyDefaultsIfNeeded()
        return PlayerVault.shared.data.compassKnownPlaces ?? []
    }

    static func nearestKnownPlace(latitude: Double, longitude: Double) -> CompassKnownPlace? {
        knownPlaces()
            .map { place in (place, place.distanceMeters(to: latitude, longitude: longitude)) }
            .filter { $0.1 <= $0.0.radiusMeters }
            .min { $0.1 < $1.1 }?
            .0
    }

    @discardableResult
    static func remember(
        context: CompassPlaceContext,
        latitude: Double,
        longitude: Double,
        radiusMeters: Double? = nil,
        displayName: String? = nil
    ) -> CompassKnownPlace {
        let radius = radiusMeters ?? defaultRadius(for: context)
        let now = Date()
        let existingPlaces = knownPlaces()
        let matchingIndex = existingPlaces
            .enumerated()
            .filter { _, place in
                place.contextID == context.rawValue &&
                    place.distanceMeters(to: latitude, longitude: longitude) <= max(place.radiusMeters, radius)
            }
            .min { left, right in
                left.element.distanceMeters(to: latitude, longitude: longitude) <
                    right.element.distanceMeters(to: latitude, longitude: longitude)
            }?
            .offset
        let place = CompassKnownPlace(
            id: matchingIndex.flatMap { existingPlaces[$0].id }
                ?? "compass-place-\(context.rawValue)-\(Int(now.timeIntervalSince1970))-\(abs("\(latitude),\(longitude)".stableHash))",
            name: displayName?.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty ?? context.title,
            contextID: context.rawValue,
            latitude: latitude,
            longitude: longitude,
            radiusMeters: radius,
            updatedAt: now
        )

        var places = existingPlaces
        if let matchingIndex {
            places[matchingIndex] = place
        } else {
            places.append(place)
        }
        save(places)
        return place
    }

    private static func save(_ places: [CompassKnownPlace]) {
        PlayerVault.shared.data.compassKnownPlaces = places.sorted { $0.updatedAt > $1.updatedAt }
        PlayerVault.shared.save()
    }

    private static func migrateLegacyDefaultsIfNeeded() {
        guard PlayerVault.shared.data.compassKnownPlaces == nil else { return }
        guard let raw = UserDefaults.standard.string(forKey: storageKey)?.data(using: .utf8),
              let places = try? JSONDecoder().decode([CompassKnownPlace].self, from: raw) else {
            PlayerVault.shared.data.compassKnownPlaces = []
            PlayerVault.shared.save()
            return
        }
        PlayerVault.shared.data.compassKnownPlaces = places
        PlayerVault.shared.save()
    }

    private static func defaultRadius(for context: CompassPlaceContext) -> Double {
        switch context {
        case .home, .work, .cafe, .library, .indoors:
            return 180
        case .harbor, .waterfront, .park, .trail:
            return 320
        case .store, .transit, .neighborhood:
            return 240
        case .current, .other:
            return 180
        }
    }
}

struct CompassCurrentPlaceSignal: Equatable {
    var label: String
    var context: CompassPlaceContext
    var detail: String
    var nearbyPlaces: [LocalPlaceSignal]
    var latitude: Double
    var longitude: Double
    var knownPlace: CompassKnownPlace?
    var anchorProximity: AnchorProximity?
}

enum CompassCurrentPlaceReader {
    static func request(anchors: [AnchorRecord] = []) async throws -> CompassCurrentPlaceSignal {
        let coordinate = try await AnchorLocationReader.requestLocation()
        let places = await LocalPlacesScout.refreshIfNeeded(
            latitude: coordinate.latitude,
            longitude: coordinate.longitude
        )
        let anchorProximity = AnchorRegistry.nearestAnchor(
            to: coordinate.latitude,
            longitude: coordinate.longitude,
            anchors: anchors
        )
        if let knownPlace = CompassPlaceMemory.nearestKnownPlace(latitude: coordinate.latitude, longitude: coordinate.longitude) {
            let detail = [
                "Known place: \(knownPlace.name). The Compass will use this saved area.",
                anchorProximity.map(anchorDetail)
            ]
            .compactMap { $0 }
            .joined(separator: " ")
            return CompassCurrentPlaceSignal(
                label: knownPlace.name,
                context: knownPlace.context,
                detail: detail,
                nearbyPlaces: places,
                latitude: coordinate.latitude,
                longitude: coordinate.longitude,
                knownPlace: knownPlace,
                anchorProximity: anchorProximity
            )
        }
        let context = CompassPlaceContext.inferred(from: places)
        let namedPlace = bestPlace(for: context, places: places)
        let label = anchorProximity.map { "At \($0.anchor.name)" }
            ?? namedPlace.map { "Near \($0.name)" }
            ?? context.promptValue
        let detail: String
        if let anchorProximity {
            detail = anchorDetail(for: anchorProximity)
        } else if let namedPlace {
            detail = "\(context.title) reading from \(namedPlace.promptLine)"
        } else {
            detail = "\(context.title) reading from approximate device location"
        }
        return CompassCurrentPlaceSignal(
            label: label,
            context: context,
            detail: detail,
            nearbyPlaces: places,
            latitude: coordinate.latitude,
            longitude: coordinate.longitude,
            knownPlace: nil,
            anchorProximity: anchorProximity
        )
    }

    private static func anchorDetail(for proximity: AnchorProximity) -> String {
        let anchor = proximity.anchor
        let distance = Int(proximity.distanceMeters.rounded())
        let rememberedDetail = anchor.outerStacksRoom.nonEmpty
            ?? anchor.academyEcho.nonEmpty
            ?? anchor.localRule.nonEmpty
            ?? "The room remembers you."
        return "Anchor detected: \(anchor.name) is awake \(distance)m away. \(rememberedDetail)"
    }

    private static func bestPlace(for context: CompassPlaceContext, places: [LocalPlaceSignal]) -> LocalPlaceSignal? {
        places.first { place in
            let text = "\(place.name) \(place.category)".lowercased()
            switch context {
            case .cafe:
                return text.contains("coffee") || text.contains("cafe") || text.contains("bakery")
            case .harbor:
                return text.contains("harbor") || text.contains("harbour") || text.contains("marina") || text.contains("pier") || text.contains("fish market")
            case .waterfront:
                return text.contains("waterfront") || text.contains("beach") || text.contains("river") || text.contains("shore")
            case .trail:
                return text.contains("trail") || text.contains("greenway") || text.contains("walkway")
            case .park:
                return text.contains("park") || text.contains("garden")
            case .library:
                return text.contains("library")
            case .store:
                return text.contains("store") || text.contains("market") || text.contains("shop") || text.contains("pharmacy")
            case .transit:
                return text.contains("station") || text.contains("terminal") || text.contains("bus") || text.contains("train")
            default:
                return false
            }
        } ?? places.first
    }
}

#if canImport(StoreKit)
import StoreKit
#endif

@MainActor
enum StoreKitTransactionObserver {
    private static var listenerTask: Task<Void, Never>?
    private static var expirationTask: Task<Void, Never>?

    static func scheduleExpirationCheck(at expiration: Date?) {
        expirationTask?.cancel()
        expirationTask = nil
        guard let expiration else { return }
        expirationTask = Task {
            do { try await Task.sleep(for: .seconds(max(1, expiration.timeIntervalSinceNow + 1))) }
            catch { return }
            guard !Task.isCancelled else { return }
            await reconcileEntitlements()
        }
    }

    static func start() {
        guard listenerTask == nil else { return }
        #if canImport(StoreKit)
        listenerTask = Task {
            await reconcileEntitlements()
            for await result in Transaction.updates {
                guard case .verified(let transaction) = result else {
                    #if DEBUG
                    appLog.debug("StoreKit update rejected: transaction wasn't verified")
                    #endif
                    continue
                }
                await transaction.finish()
                await reconcileEntitlements()
            }
        }
        #endif
    }

    private static func reconcileEntitlements() async {
        let verified = await StoreKitMerchant().restorePurchases()
        let vault = PlayerVault.shared
        var durable = Set(vault.data.ownedPacks ?? [])
        // Outright purchases are permanent in the local ledger. Only the
        // renewable Standing Order is removed when Apple's current entitlement
        // stream no longer vouches for it.
        durable.remove(PackEntitlements.standingOrderPackID)
        durable.formUnion(verified)
        PackEntitlements.ownedPackIDs = durable
        vault.data.ownedPacks = durable.sorted()
        vault.save()
        NotificationCenter.default.post(name: .storeKitEntitlementsChanged, object: nil)
    }
}

extension Notification.Name {
    static let storeKitEntitlementsChanged = Notification.Name("storeKitEntitlementsChanged")
}

/// The public legal documents, hosted on the landing site. App Review requires
/// functional Terms of Use (EULA) and Privacy Policy links inside the binary,
/// near the subscription. Mirrored in App Store Connect metadata.
enum LegalDocuments {
    static let termsOfUse = URL(string: "https://reenchanted.app/terms.html")!
    static let privacyPolicy = URL(string: "https://reenchanted.app/privacy.html")!
    static let giftAndPrintReturns = URL(string: "https://reenchanted.app/returns.html")!
}

struct MonthlyIssueDeliveryConfiguration: Equatable {
    var manifestURL: URL
    var publicKeyRawRepresentation: Data

    static func current(
        bundle: Bundle = .main,
        defaults: UserDefaults = .standard
    ) -> Self? {
        let urlValue = (defaults.string(forKey: "monthlyIssueManifestURL")
            ?? bundle.object(forInfoDictionaryKey: "MonthlyIssueManifestURL") as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let keyValue = (defaults.string(forKey: "monthlyIssueManifestPublicKey")
            ?? bundle.object(forInfoDictionaryKey: "MonthlyIssueManifestPublicKey") as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard let url = URL(string: urlValue),
              url.scheme?.lowercased() == "https",
              url.host?.isEmpty == false, url.user == nil, url.password == nil,
              url.path == "/monthly-issues/manifest", url.query == nil, url.fragment == nil,
              let key = Data(base64Encoded: keyValue),
              key.count == 32 else {
            return nil
        }
        return Self(manifestURL: url, publicKeyRawRepresentation: key)
    }
}

private enum MonthlyIssueAccessError: Error {
    case http(Int)

    static func denied(_ error: Error) -> Bool {
        if case Self.http(let status) = error { return status == 401 || status == 403 }
        if case PhysicalBookQuoteClient.ResponseError.invalidResponse(let status) = error { return status == 401 || status == 403 }
        return (error as? URLError)?.code == .userAuthenticationRequired
    }

    static func permitsCache(_ error: Error) -> Bool {
        if case Self.http(let status) = error { return MonthlyIssueRequestPolicy.mayUseCachedEnvelope(afterHTTPStatus: status) }
        if case PhysicalBookQuoteClient.ResponseError.invalidResponse(let status) = error { return MonthlyIssueRequestPolicy.mayUseCachedEnvelope(afterHTTPStatus: status) }
        guard let urlError = error as? URLError else { return false }
        return [.notConnectedToInternet, .networkConnectionLost, .timedOut, .cannotConnectToHost, .cannotFindHost, .dnsLookupFailed].contains(urlError.code)
    }
}

/// Credentials stay on the configured origin and never follow redirects.
private final class MonthlyIssueRedirectGuard: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    func urlSession(_ session: URLSession, task: URLSessionTask,
                    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
                    completionHandler: @escaping (URLRequest?) -> Void) { completionHandler(nil) }
}

private enum MonthlyIssueTransport {
    static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        configuration.httpCookieStorage = nil
        return URLSession(configuration: configuration, delegate: MonthlyIssueRedirectGuard(), delegateQueue: nil)
    }()

    @MainActor static func authorize(configuration: MonthlyIssueDeliveryConfiguration) async throws -> MonthlyIssueAccessSession {
        var proofs: [String] = []
        #if canImport(StoreKit)
        if DigitalStandingOrder.isOffered {
            for await result in Transaction.currentEntitlements {
                guard case .verified(let transaction) = result,
                      BookShopCatalog.packID(forProductID: transaction.productID) == PackEntitlements.standingOrderPackID,
                      transaction.revocationDate == nil, !transaction.isUpgraded,
                      transaction.expirationDate.map({ $0 > Date() }) == true else { continue }
                proofs.append(result.jwsRepresentation)
                if proofs.count == 2 { break }
            }
        }
        #endif
        let proof = MonthlyIssueSubscriptionProof(
            signedTransactions: proofs,
            membershipID: DigitalStandingOrder.isOffered ? PlayerVault.shared.data.boundYearMembershipID : nil
        )
        let client = PhysicalBookQuoteClient(session: session)
        let endpoint = configuration.manifestURL.deletingLastPathComponent().appendingPathComponent("session")
        return try await client.monthlyIssueSession(at: endpoint, proof: proof)
    }

    static func fetch(_ url: URL, configuration: MonthlyIssueDeliveryConfiguration,
                      access: MonthlyIssueAccessSession?, installationID: String, timeout: TimeInterval) async throws -> Data {
        guard MonthlyIssueRequestPolicy.sameOrigin(url, configuration.manifestURL) else { throw URLError(.unsupportedURL) }
        guard let access else { throw URLError(.notConnectedToInternet) }
        guard access.expiresAt > Date() else { throw URLError(.userAuthenticationRequired) }
        var request = URLRequest(url: url)
        request.timeoutInterval = timeout
        request.setValue("Bearer \(access.token)", forHTTPHeaderField: "Authorization")
        request.setValue(installationID, forHTTPHeaderField: "X-Installation-ID")
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        guard (200..<300).contains(http.statusCode) else { throw MonthlyIssueAccessError.http(http.statusCode) }
        return data
    }
}

/// One refresh owns one session. A large pack can renew it without restarting
/// the install transaction or misreading token expiry as subscription loss.
private actor MonthlyIssueDownloadSession {
    let configuration: MonthlyIssueDeliveryConfiguration
    let installationID: String
    var access: MonthlyIssueAccessSession?

    init(configuration: MonthlyIssueDeliveryConfiguration, installationID: String, access: MonthlyIssueAccessSession?) {
        self.configuration = configuration
        self.installationID = installationID
        self.access = access
    }

    func data(from url: URL, timeout: TimeInterval) async throws -> Data {
        if let access, access.expiresAt.timeIntervalSinceNow < 10 {
            self.access = try await MonthlyIssueTransport.authorize(configuration: configuration)
        }
        do {
            return try await MonthlyIssueTransport.fetch(url, configuration: configuration,
                access: access, installationID: installationID, timeout: timeout)
        } catch MonthlyIssueAccessError.http(401) {
            access = try await MonthlyIssueTransport.authorize(configuration: configuration)
            return try await MonthlyIssueTransport.fetch(url, configuration: configuration,
                access: access, installationID: installationID, timeout: timeout)
        }
    }
}

enum MonthlyIssueDeliveryRefreshResult: Equatable {
    case notConfigured
    case unchanged
    case changed(installed: Int, removed: Int)
    case updateRequired(String)
    case failed(String)
}

/// What the reader sees while the monthly shelf downloads. Without it a big
/// issue arrives in silence and the app feels frozen. It stays idle (and
/// invisible) unless something really needs fetching, so ordinary foreground
/// checks never flash a download page.
@MainActor
final class MonthlyShelfFetchModel: ObservableObject {
    static let shared = MonthlyShelfFetchModel()

    enum Phase: Equatable { case idle, fetching, sealing, done, failed }

    @Published private(set) var phase: Phase = .idle
    @Published private(set) var progress: MonthlyIssueInstallProgress?
    @Published private(set) var line = ""
    private var dismissal: Task<Void, Never>?

    func receive(_ update: MonthlyIssueInstallProgress) {
        dismissal?.cancel()
        progress = update
        phase = update.isFinished ? .sealing : .fetching
        line = ShelfFetchNarration.line(for: update)
    }

    func finished() {
        guard phase != .idle else { return }
        phase = .done
        line = ShelfFetchNarration.doneLine
        scheduleDismissal(after: 3)
    }

    func failed() {
        guard phase != .idle else { return }
        phase = .failed
        line = ShelfFetchNarration.failedLine
        scheduleDismissal(after: 6)
    }

    private func scheduleDismissal(after seconds: Double) {
        dismissal?.cancel()
        dismissal = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self?.phase = .idle
            self?.progress = nil
        }
    }
}

/// Downloads only the live shelf and its next issue, verifies every signed
/// byte, and lets the shared installer prune only files it previously placed.
/// A cached signed manifest keeps foreground reconciliation working offline.
actor MonthlyIssueDeliveryCoordinator {
    static let shared = MonthlyIssueDeliveryCoordinator()
    private var refreshTail: Task<MonthlyIssueDeliveryRefreshResult, Never>?
    private var refreshGeneration = 0

    private func clearManagedAccess(now: Date, contentURL: URL, stateURL: URL, cachedEnvelopeURL: URL,
                                    fileManager: FileManager) async -> MonthlyIssueDeliveryRefreshResult {
        do {
            let result = try await MonthlyIssueAssetInstaller.install(plan: .empty(now: now),
                documentsURL: contentURL, stateURL: stateURL, fileManager: fileManager,
                fetch: { _ in throw URLError(.userAuthenticationRequired) })
            if fileManager.fileExists(atPath: cachedEnvelopeURL.path) { try fileManager.removeItem(at: cachedEnvelopeURL) }
            if result.changed {
                NotificationCenter.default.post(name: .monthlyIssueDeliveryChanged, object: nil)
                return .changed(installed: 0, removed: result.removedAssetIDs.count)
            }
            return .unchanged
        } catch {
            return .failed("The closed Standing Order couldn't clear its temporary issue files: \(error.localizedDescription)")
        }
    }

    func refresh(
        now: Date,
        hasMonthlyAccess: Bool,
        configuration: MonthlyIssueDeliveryConfiguration? = .current(),
        fileManager: FileManager = .default
    ) async -> MonthlyIssueDeliveryRefreshResult {
        // Actors reenter during network awaits. Queue complete transactions so
        // an older download cannot commit after a later access-loss cleanup.
        refreshGeneration &+= 1
        let generation = refreshGeneration
        let previous = refreshTail
        let requestedAt = Date()
        let task = Task {
            if let previous { _ = await previous.value }
            guard generation == self.refreshGeneration else { return MonthlyIssueDeliveryRefreshResult.unchanged }
            let currentNow = now.addingTimeInterval(max(0, Date().timeIntervalSince(requestedAt)))
            return await self.performRefresh(now: currentNow, hasMonthlyAccess: hasMonthlyAccess,
                configuration: configuration, fileManager: fileManager)
        }
        refreshTail = task
        let result = await task.value
        if generation == refreshGeneration { refreshTail = nil }
        return result
    }

    private func performRefresh(
        now: Date,
        hasMonthlyAccess: Bool,
        configuration: MonthlyIssueDeliveryConfiguration?,
        fileManager: FileManager
    ) async -> MonthlyIssueDeliveryRefreshResult {
        guard let supportURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            return .failed("The issue shelf has no local directory.")
        }
        let root = supportURL.appendingPathComponent(MonthlyIssueDeliveryPolicy.supportDirectoryName, isDirectory: true)
        let contentURL = root.appendingPathComponent(MonthlyIssueDeliveryPolicy.managedContentDirectoryName, isDirectory: true)
        let stateURL = root.appendingPathComponent("installation-state.json", isDirectory: false)
        let cachedEnvelopeURL = root.appendingPathComponent("manifest.envelope.json", isDirectory: false)
        do {
            let retired = try MonthlyIssueAssetInstaller.retireExpiredAssets(now: now,
                documentsURL: contentURL, stateURL: stateURL, fileManager: fileManager)
            if !retired.isEmpty {
                NotificationCenter.default.post(name: .monthlyIssueDeliveryChanged, object: nil)
            }
        } catch {
            return .failed("The temporary issue shelf couldn't finish retiring: \(error.localizedDescription)")
        }

        if !hasMonthlyAccess {
            return await clearManagedAccess(now: now, contentURL: contentURL, stateURL: stateURL,
                cachedEnvelopeURL: cachedEnvelopeURL, fileManager: fileManager)
        }

        guard let configuration else { return .notConfigured }
        do {
            try fileManager.createDirectory(at: root, withIntermediateDirectories: true)
            let access: MonthlyIssueAccessSession?
            do { access = try await MonthlyIssueTransport.authorize(configuration: configuration) }
            catch {
                guard MonthlyIssueAccessError.permitsCache(error) else { throw error }
                access = nil
            }
            let installationID = await MainActor.run { PhysicalBookQuoteClient.installationID }
            let downloads = MonthlyIssueDownloadSession(configuration: configuration, installationID: installationID, access: access)
            let envelopeData: Data
            do {
                let downloaded = try await downloads.data(from: configuration.manifestURL, timeout: 30)
                guard downloaded.count <= 2 * 1_024 * 1_024 else { throw URLError(.dataLengthExceedsMaximum) }
                _ = try MonthlyIssueManifestVerifier.verify(
                    envelopeData: downloaded,
                    publicKeyRawRepresentation: configuration.publicKeyRawRepresentation
                )
                try downloaded.write(to: cachedEnvelopeURL, options: .atomic)
                envelopeData = downloaded
            } catch {
                guard MonthlyIssueAccessError.permitsCache(error) else { throw error }
                guard let cached = try? Data(contentsOf: cachedEnvelopeURL) else { throw error }
                envelopeData = cached
            }

            let manifest = try MonthlyIssueManifestVerifier.verify(
                envelopeData: envelopeData,
                publicKeyRawRepresentation: configuration.publicKeyRawRepresentation
            )
            let blockedCurrentIssue = manifest.issues.first {
                $0.foreshadowStartsAt <= now && now < $0.residueEndsAt
                    && MonthlyIssueDeliveryPlanner.requiresNewerRuntime($0)
            }?.title
            let plan = MonthlyIssueDeliveryPlanner.plan(
                manifest: manifest,
                now: now,
                hasMonthlyAccess: true,
                manifestHost: configuration.manifestURL.host
            )
            let retired = try MonthlyIssueAssetInstaller.retireObsoleteAssets(
                plan: plan,
                documentsURL: contentURL,
                stateURL: stateURL,
                fileManager: fileManager
            )
            if !retired.isEmpty {
                NotificationCenter.default.post(name: .monthlyIssueDeliveryChanged, object: nil)
            }
            let result = try await MonthlyIssueAssetInstaller.install(
                plan: plan,
                documentsURL: contentURL,
                stateURL: stateURL,
                fileManager: fileManager,
                progress: { update in
                    Task { @MainActor in MonthlyShelfFetchModel.shared.receive(update) }
                },
                fetch: { url in
                    try await downloads.data(from: url, timeout: 90)
                }
            )
            await MainActor.run { MonthlyShelfFetchModel.shared.finished() }
            if result.changed || !retired.isEmpty {
                NotificationCenter.default.post(name: .monthlyIssueDeliveryChanged, object: nil)
                if let blockedCurrentIssue { return .updateRequired(blockedCurrentIssue) }
                return .changed(
                    installed: result.installedAssetIDs.count,
                    removed: result.removedAssetIDs.count + retired.count
                )
            }
            if let blockedCurrentIssue { return .updateRequired(blockedCurrentIssue) }
            return .unchanged
        } catch {
            await MainActor.run { MonthlyShelfFetchModel.shared.failed() }
            if MonthlyIssueAccessError.denied(error) {
                return await clearManagedAccess(now: now, contentURL: contentURL, stateURL: stateURL,
                    cachedEnvelopeURL: cachedEnvelopeURL, fileManager: fileManager)
            }
            return .failed("The next issue wouldn't pass the claim check: \(error.localizedDescription)")
        }
    }
}

extension Notification.Name {
    static let monthlyIssueDeliveryChanged = Notification.Name("monthlyIssueDeliveryChanged")
}

/// What the BookShop needs from a payment system. Real purchases always use
/// StoreKit prices; in-world currencies stay separate.
struct BookShopOffer: Identifiable, Equatable {
    var id: String          // productID
    var listing: BookShopListing
    var displayPrice: String
    var isPurchasable: Bool
}

enum BookShopPurchaseOutcome: Equatable {
    case bound          // owned, persist it
    case pending        // ask-to-buy etc.
    case cancelled
    case failed(String)
}

protocol BookShopMerchant {
    var tillName: String { get }
    func offers() async -> [BookShopOffer]
    func purchase(productID: String) async -> BookShopPurchaseOutcome
    func restorePurchases() async -> Set<String>   // owned pack IDs
}

/// The real till: StoreKit 2. Compiles today; comes alive the moment the
/// products exist in App Store Connect under a paid developer membership.
struct StoreKitMerchant: BookShopMerchant {
    let tillName = "App Store"

    func offers() async -> [BookShopOffer] {
        #if canImport(StoreKit)
        guard DigitalStandingOrder.isOffered else { return [] }
        // Monthly Content Packs are a benefit of the Digital Standing Order,
        // not separate purchases. Keep their product IDs in the catalogue so
        // old receipts restore, but never ask StoreKit to offer them for sale.
        let listings = BookShopCatalog.listings.filter {
            !$0.comingSoon && $0.family == .standingOrder
        }
        guard let products = try? await Product.products(for: listings.map(\.productID)) else {
            return []
        }
        return products.compactMap { product in
            guard let listing = BookShopCatalog.listings.first(where: { $0.productID == product.id }) else {
                return nil
            }
            return BookShopOffer(
                id: product.id,
                listing: listing,
                displayPrice: product.displayPrice,
                // Monthly issue packs are never sold alone. Product offers are
                // filtered to the Standing Order above; this remains a second
                // guard against an obsolete catalogue entry reopening a path.
                isPurchasable: listing.isPurchasableAlone()
            )
        }
        #else
        return []
        #endif
    }

    func purchase(productID: String) async -> BookShopPurchaseOutcome {
        #if canImport(StoreKit)
        guard DigitalStandingOrder.isOffered else {
            return .failed("The digital Standing Order is no longer offered.")
        }
        guard let product = try? await Product.products(for: [productID]).first else {
            return .failed("The Goblins can't find that item in the till.")
        }
        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                guard case .verified(let transaction) = verification else {
                    return .failed("The receipt wouldn't verify.")
                }
                await transaction.finish()
                return .bound
            case .pending:
                return .pending
            case .userCancelled:
                return .cancelled
            @unknown default:
                return .failed("The till made an unfamiliar noise.")
            }
        } catch {
            return .failed(error.localizedDescription)
        }
        #else
        return .failed("No till in this build.")
        #endif
    }

    func restorePurchases() async -> Set<String> {
        #if canImport(StoreKit)
        var owned: Set<String> = []
        var nextExpiration: Date?
        #if DEBUG
        var receivedCount = 0
        var unverifiedCount = 0
        appLog.debug("StoreKit entitlement query started")
        #endif
        for await entitlement in Transaction.currentEntitlements {
            #if DEBUG
            receivedCount += 1
            if case .unverified = entitlement { unverifiedCount += 1 }
            #endif
            if case .verified(let transaction) = entitlement,
               transaction.revocationDate == nil,
               !transaction.isUpgraded,
               transaction.expirationDate.map({ $0 > Date() }) ?? true,
               let packID = BookShopCatalog.packID(forProductID: transaction.productID) {
                owned.insert(packID)
                if packID == PackEntitlements.standingOrderPackID, let end = transaction.expirationDate {
                    nextExpiration = nextExpiration.map { min($0, end) } ?? end
                }
            }
        }
        #if DEBUG
        // Counts only: never log transaction payloads, account identifiers, or
        // signed receipts while diagnosing an isolated StoreKit rehearsal.
        appLog.debug("StoreKit entitlement query finished: received=\(receivedCount), unverified=\(unverifiedCount), granted=\(owned.count)")
        #endif
        await StoreKitTransactionObserver.scheduleExpirationCheck(at: nextExpiration)
        return owned
        #else
        return []
        #endif
    }
}

/// The dev counter: lets the whole shop flow be exercised before the paid
/// developer membership exists. Clearly labeled in the UI; binds instantly.
struct ScrivenersCounterMerchant: BookShopMerchant {
    let tillName = "Scrivener's Counter (dev)"

    func offers() async -> [BookShopOffer] {
        BookShopCatalog.listings.filter {
            !$0.comingSoon && $0.family == .standingOrder
        }.map { listing in
            BookShopOffer(
                id: listing.productID,
                listing: listing,
                displayPrice: listing.fallbackDisplayPrice ?? "$0.00 dev",
                // The dev counter follows the same subscription-only catalogue
                // as StoreKit so a debug build cannot invent an à-la-carte path.
                isPurchasable: listing.isPurchasableAlone()
            )
        }
    }

    func purchase(productID: String) async -> BookShopPurchaseOutcome {
        .bound
    }

    func restorePurchases() async -> Set<String> {
        []
    }
}

/// Live pricing for one Standing Order cadence, resolved from StoreKit when the
/// product exists in App Store Connect. Trial fields are populated only when
/// StoreKit confirms this reader is currently eligible for that product's free
/// introductory offer.
struct StandingOrderTierPricing: Equatable {
    var productID: String
    var displayPrice: String
    /// StoreKit's localized numeric price, used only to calculate an honest
    /// monthly-versus-annual savings badge.
    var price: Decimal
    /// StoreKit's own currency and storefront locale. Derived prices must use
    /// this too: rebuilding a localized price with a hard-coded dollar sign
    /// would make the saving line lie outside the US.
    var priceFormatStyle: Decimal.FormatStyle.Currency
    /// e.g. "30-day free trial", nil when the product has no introductory offer.
    var trialSummary: String?
    /// The introductory free-trial length in days, if any.
    var trialDays: Int?
}

enum StandingOrderPricing {
    /// Queries StoreKit for the two offered cadences and returns a map keyed by
    /// productID. Empty until the products go live in App Store Connect.
    static func load() async -> [String: StandingOrderTierPricing] {
        #if canImport(StoreKit)
        let ids = BookShopCatalog.standingOrderTiers.map(\.productID)
        guard let products = try? await Product.products(for: ids) else { return [:] }
        var result: [String: StandingOrderTierPricing] = [:]
        for product in products {
            var trialSummary: String?
            var trialDays: Int?
            if let subscription = product.subscription,
               let intro = subscription.introductoryOffer,
               intro.paymentMode == .freeTrial,
               await subscription.isEligibleForIntroOffer {
                let count = intro.period.value
                let unit = unitLabel(for: intro.period.unit, count: count)
                trialSummary = "\(count)-\(unit) free trial"
                trialDays = approximateDays(intro.period)
            }
            result[product.id] = StandingOrderTierPricing(
                productID: product.id,
                displayPrice: product.displayPrice,
                price: product.price,
                priceFormatStyle: product.priceFormatStyle,
                trialSummary: trialSummary,
                trialDays: trialDays
            )
        }
        return result
        #else
        return [:]
        #endif
    }

    #if canImport(StoreKit)
    private static func unitLabel(for unit: Product.SubscriptionPeriod.Unit, count: Int) -> String {
        let base: String
        switch unit {
        case .day: base = "day"
        case .week: base = "week"
        case .month: base = "month"
        case .year: base = "year"
        @unknown default: base = "period"
        }
        return count == 1 ? base : "\(base)s"
    }

    private static func approximateDays(_ period: Product.SubscriptionPeriod) -> Int {
        let per: Int
        switch period.unit {
        case .day: per = 1
        case .week: per = 7
        case .month: per = 30
        case .year: per = 365
        @unknown default: per = 1
        }
        return per * period.value
    }
    #endif
}

enum BookShopTill {
    /// StoreKit in distribution builds. Debug builds keep the dev counter so the
    /// shop can be exercised before App Store Connect products exist.
    static func resolveMerchant() async -> BookShopMerchant {
        let storeKit = StoreKitMerchant()
        #if DEBUG
        let live = await storeKit.offers()
        if !live.isEmpty {
            return storeKit
        }
        return ScrivenersCounterMerchant()
        #else
        return storeKit
        #endif
    }
}

/// Vellum's assistant: turns parsed fuel items into rough nutrition via the
/// USDA FoodData Central API. Always background, never blocks a keep; a
/// missing key or dead network simply means no numbers this time.
enum VellumNutritionist {
    static let keyStorageKey = "usdaFoodDataKey"

    private static var apiKey: String {
        let stored = UserDefaults.standard.string(forKey: keyStorageKey)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return stored.isEmpty ? "DEMO_KEY" : stored
    }

    static func estimate(for entry: String) async -> VellumFuelLedger? {
        let items = FuelParser.items(from: entry)
        guard !items.isEmpty else { return nil }
        var total = NutritionEstimate.zero
        var ledgerItems: [FuelLedgerItem] = []
        var matched = 0
        for item in items.prefix(6) {
            guard let match = await lookupPer100g(item.name) else { continue }
            let scaled = FuelParser.scale(per100g: match.estimate, item: item)
            total = total + scaled
            ledgerItems.append(FuelLedgerItem(
                name: item.name,
                quantity: item.quantity,
                grams: FuelParser.estimatedGrams(for: item),
                sourceDescription: match.food.description,
                sourceID: match.food.fdcId,
                estimate: scaled
            ))
            matched += 1
        }
        guard matched > 0, total.kilocalories > 0 else { return nil }
        let confidence: VellumLedgerConfidence
        if matched == items.count, items.count <= 3 {
            confidence = .high
        } else if matched >= max(1, items.count / 2) {
            confidence = .fair
        } else {
            confidence = .low
        }
        let assumptions = ledgerItems.prefix(3).map { item in
            let grams = Int(item.grams.rounded())
            return "\(item.name) ≈ \(grams)g via \(item.sourceDescription)"
        }
        return VellumFuelLedger(
            total: total,
            confidence: confidence,
            items: ledgerItems,
            assumptions: assumptions,
            patternClues: FuelPatternRecognizer.clues(entry: entry, total: total, parsedItems: items, matchedItems: matched)
        )
    }

    private static func lookupPer100g(_ food: String) async -> FoodDataCentralNutritionMatch? {
        var components = URLComponents(string: "https://api.nal.usda.gov/fdc/v1/foods/search")
        components?.queryItems = [
            URLQueryItem(name: "api_key", value: apiKey),
            URLQueryItem(name: "query", value: food),
            URLQueryItem(name: "dataType", value: "Foundation,SR Legacy,FNDDS"),
            URLQueryItem(name: "pageSize", value: "8")
        ]
        guard let url = components?.url else { return nil }
        var request = URLRequest(url: url)
        request.timeoutInterval = 8
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let parsed = try? JSONDecoder().decode(FoodDataCentralSearchResponse.self, from: data) else {
            return nil
        }
        return FoodDataCentralNutritionParser.bestMatch(in: parsed.foods, for: food)
    }
}

/// The Book's small shared motion vocabulary. Views choose the meaning of a
/// change rather than inventing another spring, and Reduced Motion gets a quiet
/// crossfade instead of a spatial imitation of the full choreography.
/// Distinct acts of paper workmanship, shared by the existing waiting cards
/// and publication desk. These are illustrations of work, never progress bars.
enum BookMakingMoment: String, CaseIterable {
    case bleed, braid, monthly, seasonal, annual, letter, vignette

    var duration: Double {
        switch self {
        case .bleed: 2.6
        case .braid: 2.8
        case .monthly: 3.2
        case .seasonal: 3.8
        case .annual: 4.4
        case .letter: 1.7
        case .vignette: 1.5
        }
    }

    var workingTitle: String {
        switch self {
        case .bleed: "Setting the Bleed"
        case .braid: "Braiding the day"
        case .monthly: "Gathering the month"
        case .seasonal: "Binding the season"
        case .annual: "Binding the year"
        case .letter: "Opening the letter"
        case .vignette: "The scene takes ink"
        }
    }

    static func writing(label: String) -> Self? {
        let label = label.lowercased()
        if label.contains("bleed") { return .bleed }
        if label.contains("braid") { return .braid }
        if label.contains("letter") { return .letter }
        if label.contains("story-page") || label.contains("book-jump") { return .vignette }
        return nil
    }
}

/// One display-driven clock. Once settled it owns no timer or repeating work.
/// Backgrounding and Reduce Motion settle the scene without replaying it.
struct BookMakingScene: View {
    let moment: BookMakingMoment
    var title: String? = nil
    var onPaper = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var seconds = 0.0
    @State private var began = false

    var body: some View {
        BookMakingDrawing(moment: moment, seconds: seconds, title: title, onPaper: onPaper)
            .aspectRatio(268.0 / 194.0, contentMode: .fit)
            .frame(maxWidth: 268)
            .accessibilityHidden(true)
            .allowsHitTesting(false)
            .task {
                guard !began else { return }
                began = true
                guard !reduceMotion, scenePhase == .active else { settle(); return }
                await Task.yield()
                guard !Task.isCancelled, !reduceMotion, scenePhase == .active else { settle(); return }
                withAnimation(.linear(duration: moment.duration)) { seconds = moment.duration }
            }
            .onChange(of: reduceMotion) { _, reduced in if reduced { settle() } }
            .onChange(of: scenePhase) { _, phase in if phase != .active { settle() } }
    }

    private func settle() {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) { seconds = moment.duration }
    }
}

private struct BookMakingDrawing: View, Animatable {
    let moment: BookMakingMoment
    var seconds: Double
    let title: String?
    let onPaper: Bool
    var animatableData: Double {
        get { seconds }
        set { seconds = newValue }
    }
    private var metal: Color { onPaper ? BookPalette.parchmentEdge : BookPalette.lampGold }
    private var ink: Color { BookPalette.ink }

    private func phase(_ a: Double, _ b: Double) -> Double {
        let t = min(1, max(0, (seconds - a) / (b - a)))
        return t * t * (3 - 2 * t)
    }

    var body: some View {
        Canvas { context, size in
            context.translateBy(x: size.width / 2, y: size.height / 2)
            let scale = min(size.width / 268, size.height / 194)
            context.scaleBy(x: scale, y: scale)
            switch moment {
            case .bleed: press(context)
            case .braid: weave(context)
            case .monthly, .seasonal, .annual: volume(context)
            case .letter: envelope(context)
            case .vignette: scene(context)
            }
        }
    }

    private func paper(_ context: GraphicsContext, width: Double, height: Double, shade: Double = 0) {
        let rect = CGRect(x: -width / 2, y: -height / 2, width: width, height: height)
        var c = context
        c.addFilter(.shadow(color: .black.opacity(0.18), radius: 2.5, x: 0, y: 3))
        let path = Path(roundedRect: rect, cornerRadius: 1.8)
        c.fill(path, with: .color(BookPalette.page))
        c.fill(path, with: .color(BookPalette.parchmentEdge.opacity(shade)))
        context.stroke(path, with: .color(BookPalette.parchmentEdge.opacity(0.7)), lineWidth: 0.7)
    }

    private func line(_ c: GraphicsContext, _ a: CGPoint, _ b: CGPoint, color: Color, width: Double = 1) {
        var path = Path(); path.move(to: a); path.addLine(to: b)
        c.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round))
    }

    private func press(_ context: GraphicsContext) {
        let land = phase(0, 0.65)
        var c = context
        c.translateBy(x: 0, y: (1 - land) * 14)
        c.rotate(by: .degrees((1 - land) * -5))
        c.opacity = land
        paper(c, width: 118, height: 146)
        let roller = phase(0.65, 2.15)
        let rollerY = -58 + roller * 112
        // The roller prints abstract type slugs; the reading copy owns headlines.
        for column in 0..<3 {
            for row in 0..<12 {
                let y = -27 + Double(row) * 6.7
                let x = -47 + Double(column) * 33
                let reveal = min(1, max(0, (rollerY - y + 3) / 6))
                let width = 19 + Double((row * 7 + column * 3) % 10)
                var slug = c
                slug.opacity *= reveal
                slug.fill(Path(CGRect(x: x, y: y, width: width, height: row == 0 ? 3 : 1.2)),
                          with: .color(ink.opacity(row == 0 ? 0.6 : 0.3)))
            }
        }
        var masthead = c
        masthead.opacity *= phase(0.75, 1.05)
        masthead.draw(Text("THE BLEED").font(.system(size: 12, weight: .black, design: .serif))
            .foregroundColor(ink), at: CGPoint(x: 0, y: -46))
        line(masthead, CGPoint(x: -47, y: -35), CGPoint(x: 47, y: -35), color: ink.opacity(0.7))
        var tool = c
        tool.opacity *= 1 - phase(2.12, 2.45)
        let barrel = CGRect(x: -72, y: rollerY - 6, width: 144, height: 12)
        tool.fill(Path(roundedRect: barrel, cornerRadius: 5), with: .linearGradient(
            Gradient(colors: [BookPalette.teal, ink, BookPalette.teal]),
            startPoint: CGPoint(x: 0, y: rollerY - 6), endPoint: CGPoint(x: 0, y: rollerY + 6)))
        line(tool, CGPoint(x: -79, y: rollerY), CGPoint(x: -72, y: rollerY), color: metal, width: 3)
        line(tool, CGPoint(x: 72, y: rollerY), CGPoint(x: 79, y: rollerY), color: metal, width: 3)
        // The newly printed corner lifts once, then lies down.
        let curl = sin(.pi * phase(2.1, 2.6)) * 11
        var corner = Path(); corner.move(to: CGPoint(x: 59, y: 73))
        corner.addLine(to: CGPoint(x: 59 - curl, y: 73))
        corner.addQuadCurve(to: CGPoint(x: 59, y: 73 - curl), control: CGPoint(x: 49, y: 63))
        c.stroke(corner, with: .color(BookPalette.parchmentEdge), lineWidth: 0.8)
    }

    private func weave(_ context: GraphicsContext) {
        let gather = phase(0, 0.75), flatten = phase(1.65, 2.8)
        var page = context; page.opacity = flatten
        paper(page, width: 104, height: 130)
        let colors = [BookPalette.teal, metal, BookPalette.violet]
        // Alternating occlusion at each crossing gives the strands real over/under.
        if flatten >= 0.995 {
            for strand in 0..<3 {
                line(context, CGPoint(x: -35, y: Double(strand - 1) * 13),
                     CGPoint(x: 35, y: Double(strand - 1) * 13), color: colors[strand], width: 1.4)
            }
        } else {
            for step in 0..<60 {
                let u = Double(step) / 59
                let next = min(1, u + 1.0 / 59)
                let visible = min(1, max(0, (phase(0.3, 2.0) - u) * 12))
                guard visible > 0 else { continue }
                let order = Int(u * 6) % 2 == 0 ? [0, 1, 2] : [2, 1, 0]
                for strand in order {
                    let offset = Double(strand) * .pi * 2 / 3
                    func point(_ t: Double) -> CGPoint {
                        let braidedX = sin(t * .pi * 6 + offset) * 22
                        let lineX = -35 + t * 70
                        return CGPoint(x: (1 - flatten) * braidedX + flatten * lineX,
                                       y: (-55 + t * 110) * (1 - flatten) + flatten * Double(strand - 1) * 13)
                    }
                    var thread = context
                    thread.opacity = visible * gather
                    line(thread, point(u), point(next), color: colors[strand], width: 2.2 - flatten * 0.8)
                }
            }
        }
        // A last loose filament tucks itself beneath the right edge.
        let tuck = phase(2.2, 2.8)
        var tail = Path(); tail.move(to: CGPoint(x: 35, y: 13))
        tail.addQuadCurve(to: CGPoint(x: 51 + 23 * (1 - tuck), y: 25 * (1 - tuck)),
                          control: CGPoint(x: 86 - tuck * 30, y: 44 * (1 - tuck)))
        var last = context; last.opacity = phase(1.8, 2.1) * (1 - tuck)
        last.stroke(tail, with: .color(metal), style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
    }

    private func volume(_ context: GraphicsContext) {
        let annual = moment == .annual, seasonal = moment == .seasonal
        let count = annual ? 12 : seasonal ? 3 : 8
        let gatherEnd = annual ? 2.7 : seasonal ? 2.3 : 1.95
        for i in 0..<count {
            let n = Double(i), center = n - Double(count - 1) / 2
            let gather = phase(0.12 + n * 0.035, gatherEnd + n * 0.025)
            var c = context; c.opacity = phase(n * 0.025, 0.5 + n * 0.025)
            let theta = n / Double(count) * .pi * 2
            let startX = annual ? cos(theta) * 54 : center * (seasonal ? 55 : 13)
            let startY = annual ? sin(theta) * 15 : (i % 2 == 0 ? -13.0 : 13.0)
            c.translateBy(x: startX * (1 - gather) + n * 0.65,
                          y: startY * (1 - gather) - n * 0.65)
            c.rotate(by: .degrees((annual ? center * 7 : center * 9) * (1 - gather)))
            paper(c, width: 88, height: 122, shade: seasonal ? n * 0.035 : 0)
            for row in 0..<7 {
                let y = -31 + Double(row) * 9
                let length = row == 6 ? 26.0 : 43 + Double((i * 7 + row * 3) % 14)
                line(c, CGPoint(x: -28, y: y), CGPoint(x: -28 + length, y: y),
                     color: ink.opacity(row == 0 ? 0.25 : 0.12), width: row == 0 ? 2 : 0.8)
            }
            if seasonal {
                // Each monthly gathering carries a small, distinct fore-edge tab.
                c.fill(Path(CGRect(x: 40, y: -42 + n * 23, width: 7, height: 15)),
                       with: .color([BookPalette.teal, metal, BookPalette.violet][i].opacity(0.7)))
            }
        }
        let wrap = phase(gatherEnd + 0.25, moment.duration - 0.35)
        var cover = context
        cover.translateBy(x: Double(count - 1) * 0.65, y: -Double(count - 1) * 0.65)
        let width = 94 * wrap
        let rect = CGRect(x: -47, y: -64, width: width, height: 128)
        let coverPath = Path(roundedRect: rect, cornerRadius: 2)
        cover.fill(coverPath, with: .color(
            annual ? BookPalette.nightPanel : seasonal ? BookPalette.teal : BookPalette.ink))
        // Cloth threads, bounded and drawn only during this finite ceremony.
        if annual, width > 0 {
            cover.fill(coverPath, with: .color(BookPalette.teal.opacity(0.22)))
            var cloth = cover; cloth.clip(to: coverPath)
            for row in 0..<30 {
                let y = -60 + Double(row) * 4
                line(cloth, CGPoint(x: -45, y: y), CGPoint(x: -47 + width, y: y),
                     color: metal.opacity(0.07), width: 0.5)
            }
            for column in 0..<22 {
                let x = -44 + Double(column) * 4
                line(cloth, CGPoint(x: x, y: -62), CGPoint(x: x, y: 62),
                     color: metal.opacity(0.035), width: 0.5)
            }
        }
        line(cover, CGPoint(x: -39, y: -55), CGPoint(x: -39, y: 55), color: metal.opacity(wrap * 0.5))
        var ornaments = cover
        ornaments.clip(to: coverPath)
        ornaments.opacity = phase(moment.duration - 0.65, moment.duration)
        if annual {
            ornaments.stroke(Path(CGRect(x: -33, y: -48, width: 70, height: 96)),
                              with: .color(metal.opacity(0.42)), lineWidth: 0.65)
        } else if seasonal {
            for i in 0..<3 {
                let x = Double(i - 1) * 9
                line(ornaments, CGPoint(x: x, y: -42), CGPoint(x: x, y: -28), color: metal.opacity(0.8))
                ornaments.fill(Path(ellipseIn: CGRect(x: x - 1.8, y: -45.6, width: 3.6, height: 3.6)),
                               with: .color(metal))
            }
        } else {
            ornaments.stroke(Path(ellipseIn: CGRect(x: -7, y: -43, width: 18, height: 18)),
                              with: .color(metal.opacity(0.8)), lineWidth: 0.7)
            line(ornaments, CGPoint(x: -15, y: 35), CGPoint(x: 19, y: 35), color: metal.opacity(0.5))
        }
        if let title, !title.isEmpty {
            var lettering = cover; lettering.opacity = phase(moment.duration - 0.8, moment.duration)
            let text = Text(title).font(.system(size: 10, weight: .semibold, design: .serif)).foregroundColor(BookPalette.lampGold)
            var resolved = lettering.resolve(text)
            resolved.shading = .color(BookPalette.lampGold)
            lettering.draw(resolved, in: CGRect(x: -30, y: -25, width: 65, height: 48))
        }
        let pull = phase(moment.duration - 0.8, moment.duration)
        var ribbon = Path(); ribbon.move(to: CGPoint(x: -43, y: 60))
        ribbon.addCurve(to: CGPoint(x: -77 + pull * 20, y: 56),
                        control1: CGPoint(x: -30 - pull * 30, y: 95 - pull * 25),
                        control2: CGPoint(x: -95 + pull * 24, y: 75 - pull * 10))
        var thread = context; thread.opacity = phase(gatherEnd - 0.2, gatherEnd + 0.3)
        thread.stroke(ribbon, with: .color(metal), style: StrokeStyle(lineWidth: seasonal ? 2 : 1.3, lineCap: .round))
        if annual {
            // A single foil impression, never a repeated shimmer.
            let stamp = phase(4.05, 4.18) * (1 - phase(4.26, 4.4))
            var die = cover; die.opacity = stamp
            die.stroke(Path(CGRect(x: -33, y: -32, width: 70, height: 56)),
                       with: .color(metal.opacity(0.8)), lineWidth: 2)
            var foil = cover; foil.clip(to: coverPath)
            foil.opacity = sin(.pi * phase(4.05, 4.4)) * 0.3
            let sweep = -65 + phase(4.05, 4.4) * 150
            line(foil, CGPoint(x: sweep, y: -64), CGPoint(x: sweep - 30, y: 64),
                 color: BookPalette.lampGold, width: 9)
        }
    }

    private func envelope(_ context: GraphicsContext) {
        let open = phase(0.25, 0.9), lift = phase(0.65, 1.7)
        var letter = context
        letter.translateBy(x: 0, y: 16 - lift * 40)
        paper(letter, width: 100, height: 80 + lift * 24)
        for i in 0..<6 {
            let y = -26 + Double(i) * 9
            line(letter, CGPoint(x: -32, y: y), CGPoint(x: i == 5 ? 4 : 32, y: y), color: ink.opacity(0.25))
        }
        var front = context; front.translateBy(x: 0, y: 31)
        paper(front, width: 136, height: 78)
        line(front, CGPoint(x: -66, y: -37), CGPoint(x: 0, y: 12), color: BookPalette.parchmentEdge.opacity(0.65))
        line(front, CGPoint(x: 66, y: -37), CGPoint(x: 0, y: 12), color: BookPalette.parchmentEdge.opacity(0.65))
        var flap = Path(); flap.move(to: CGPoint(x: -68, y: -8))
        flap.addLine(to: CGPoint(x: 68, y: -8))
        flap.addLine(to: CGPoint(x: 0, y: 35 - open * 100)); flap.closeSubpath()
        var lid = context; lid.opacity = 1 - phase(0.85, 1.2)
        lid.fill(flap, with: .color(BookPalette.page))
        lid.stroke(flap, with: .color(BookPalette.parchmentEdge.opacity(0.65)), lineWidth: 0.8)
        for half in 0..<2 {
            var seal = context; seal.opacity = 1 - phase(0.25, 0.65)
            seal.translateBy(x: Double(half * 2 - 1) * phase(0.1, 0.5) * 10, y: phase(0.1, 0.5) * 6)
            seal.clip(to: Path(CGRect(x: half == 0 ? -12 : 0, y: 14, width: 12, height: 23)))
            seal.fill(Path(ellipseIn: CGRect(x: -10, y: 15, width: 20, height: 20)), with: .color(BookPalette.teal))
        }
    }

    private func scene(_ context: GraphicsContext) {
        let reveal = phase(0.15, 1.3), settle = phase(0.8, 1.5)
        var c = context; c.opacity = phase(0, 0.35)
        c.rotate(by: .degrees((1 - settle) * -2))
        paper(c, width: 148, height: 112)
        var picture = c
        picture.clip(to: Path(CGRect(x: -63, y: -45, width: 126 * reveal, height: 90)))
        let field = CGRect(x: -63, y: -45, width: 126, height: 90)
        picture.fill(Path(field), with: .linearGradient(
            Gradient(colors: [BookPalette.teal.opacity(0.8), BookPalette.nightPanel]),
            startPoint: CGPoint(x: 0, y: -45), endPoint: CGPoint(x: 0, y: 45)))
        picture.fill(Path(ellipseIn: CGRect(x: 22, y: -31, width: 17, height: 17)), with: .color(BookPalette.lampGold))
        var hill = Path(); hill.move(to: CGPoint(x: -63, y: 45)); hill.addLine(to: CGPoint(x: -63, y: 16))
        hill.addCurve(to: CGPoint(x: 63, y: 5), control1: CGPoint(x: -10, y: -21), control2: CGPoint(x: 8, y: 50))
        hill.addLine(to: CGPoint(x: 63, y: 45)); hill.closeSubpath()
        picture.fill(hill, with: .color(BookPalette.teal))
        // The image is an ornamental stage, never a claim about story events.
        line(c, CGPoint(x: -63 + 126 * reveal, y: -45), CGPoint(x: -63 + 126 * reveal, y: 45),
             color: metal.opacity(1 - settle), width: 1.5)
    }
}

enum BookMotion {
    static func direct(_ reduceMotion: Bool) -> Animation? {
        reduceMotion ? .easeOut(duration: 0.12) : .spring(response: 0.26, dampingFraction: 0.78)
    }

    static func reveal(_ reduceMotion: Bool) -> Animation? {
        reduceMotion ? .easeOut(duration: 0.16) : .spring(response: 0.46, dampingFraction: 0.86)
    }

    static func result(_ reduceMotion: Bool) -> Animation? {
        reduceMotion ? .easeOut(duration: 0.18) : .spring(response: 0.52, dampingFraction: 0.84)
    }

    static func retreat(_ reduceMotion: Bool) -> Animation? {
        reduceMotion ? .easeOut(duration: 0.14) : .easeInOut(duration: 0.24)
    }

    static func pageTurn(_ reduceMotion: Bool) -> Animation? {
        reduceMotion ? .easeOut(duration: 0.16) : .easeInOut(duration: 0.48)
    }

    static func deal(delay: Double = 0, reduceMotion: Bool) -> Animation? {
        reduceMotion
            ? .easeOut(duration: 0.16)
            : .spring(response: 0.54, dampingFraction: 0.84).delay(delay)
    }

    static func riseTransition(reduceMotion: Bool) -> AnyTransition {
        reduceMotion
            ? .opacity
            : .opacity.combined(with: .move(edge: .bottom)).combined(with: .scale(scale: 0.985))
    }

    static func foldTransition(reduceMotion: Bool) -> AnyTransition {
        reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top))
    }
}

/// A generated answer should not pop into the layout like a refreshed label.
/// It settles as ink: a short lift, focus, and extinguishing gilt glow. This is
/// intentionally a one-shot arrival, not another perpetual ambient animation.
private struct BookResultArrivalModifier: ViewModifier {
    let reduceMotion: Bool
    var delay: Double

    @State private var didSettle = false

    func body(content: Content) -> some View {
        content
            .opacity(reduceMotion || didSettle ? 1 : 0)
            .offset(y: reduceMotion || didSettle ? 0 : 14)
            .scaleEffect(reduceMotion || didSettle ? 1 : 0.985, anchor: .top)
            .blur(radius: reduceMotion || didSettle ? 0 : 3)
            .shadow(
                color: BookPalette.lampGold.opacity(reduceMotion || didSettle ? 0 : 0.30),
                radius: reduceMotion || didSettle ? 0 : 18,
                y: 6
            )
            .onAppear {
                guard !didSettle else { return }
                if reduceMotion {
                    didSettle = true
                } else {
                    withAnimation(BookMotion.result(false)?.delay(delay)) {
                        didSettle = true
                    }
                }
            }
    }
}

/// A photograph is treated as an object placed on the page: it lands a little
/// askew, finds focus, and settles flat. The movement happens once on insertion;
/// photographs do not hover or breathe after the reader has chosen them.
private struct BookPhotographArrivalModifier: ViewModifier {
    let reduceMotion: Bool
    var delay: Double
    @State private var didLand = false

    func body(content: Content) -> some View {
        content
            .opacity(reduceMotion || didLand ? 1 : 0)
            .scaleEffect(reduceMotion || didLand ? 1 : 0.91)
            .rotationEffect(.degrees(reduceMotion || didLand ? 0 : -2.6))
            .offset(y: reduceMotion || didLand ? 0 : 18)
            .blur(radius: reduceMotion || didLand ? 0 : 2.2)
            .shadow(
                color: BookPalette.ink.opacity(reduceMotion || didLand ? 0.12 : 0.28),
                radius: reduceMotion || didLand ? 4 : 16,
                y: reduceMotion || didLand ? 2 : 10
            )
            .onAppear {
                guard !didLand else { return }
                if reduceMotion {
                    didLand = true
                } else {
                    withAnimation(BookMotion.deal(delay: delay, reduceMotion: false)) {
                        didLand = true
                    }
                }
            }
    }
}

extension View {
    /// Animate the existing ink field, keeping its layout, selection, and
    /// accessibility intact. Selection gates this in preloaded folio leaves.
    func bookPageArrival(moment: BookMakingMoment?, identity: String, active: Bool = true) -> some View {
        modifier(BookPageArrival(moment: moment, identity: identity, active: active))
    }

    func bookChoiceThread(selected: Bool, identity: String) -> some View {
        modifier(BookChoiceThread(selected: selected, identity: identity))
    }

    func bookResultArrival(reduceMotion: Bool, delay: Double = 0) -> some View {
        modifier(BookResultArrivalModifier(reduceMotion: reduceMotion, delay: delay))
    }

    func bookPhotographArrival(reduceMotion: Bool, delay: Double = 0) -> some View {
        modifier(BookPhotographArrivalModifier(reduceMotion: reduceMotion, delay: delay))
    }
}

private struct BookPageArrival: ViewModifier {
    let moment: BookMakingMoment?
    let identity: String
    let active: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var progress = 1.0
    @State private var playedIdentity: String?

    func body(content: Content) -> some View {
        let letter = moment == .letter
        content
            .opacity(0.65 + 0.35 * progress)
            .rotation3DEffect(.degrees(letter ? -14 * (1 - progress) : 0),
                              axis: (x: 1, y: 0, z: 0), anchor: .top, perspective: 0.25)
            .offset(y: (letter ? 8 : 4) * (1 - progress))
            .overlay(alignment: .topTrailing) {
                if moment != nil, progress < 1 {
                    BookOpeningCorner(progress: progress, isLetter: letter)
                        .frame(width: 86, height: 66)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .task(id: "\(moment?.rawValue ?? "none")|\(identity)|\(active)") {
                guard moment != nil, active, playedIdentity != identity else { return }
                playedIdentity = identity
                guard !reduceMotion, scenePhase == .active else { settle(); return }
                var transaction = Transaction(); transaction.disablesAnimations = true
                withTransaction(transaction) { progress = 0 }
                await Task.yield()
                guard !Task.isCancelled, !reduceMotion, scenePhase == .active else { settle(); return }
                withAnimation(.easeOut(duration: letter ? 1.1 : 0.8)) { progress = 1 }
            }
            .onChange(of: reduceMotion) { _, reduced in if reduced { settle() } }
            .onChange(of: moment) { _, kind in if kind == nil { settle() } }
            .onChange(of: active) { _, visible in if !visible { settle() } }
            .onChange(of: scenePhase) { _, phase in if phase != .active { settle() } }
    }

    private func settle() {
        var transaction = Transaction(); transaction.disablesAnimations = true
        withTransaction(transaction) { progress = 1 }
    }
}

private struct BookOpeningCorner: View, Animatable {
    var progress: Double
    let isLetter: Bool
    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        Canvas { context, size in
            let fade = max(0, 1 - progress * 1.7)
            if isLetter {
                let reach = (1 - progress) * min(size.width, size.height)
                var fold = Path(); fold.move(to: CGPoint(x: size.width - reach, y: 0))
                fold.addLine(to: CGPoint(x: size.width, y: reach))
                fold.addQuadCurve(to: CGPoint(x: size.width, y: 0),
                                  control: CGPoint(x: size.width - reach * 0.75, y: reach * 0.75))
                fold.closeSubpath()
                context.fill(fold, with: .color(BookPalette.page.opacity(fade)))
                context.stroke(fold, with: .color(BookPalette.parchmentEdge.opacity(fade * 0.6)), lineWidth: 0.7)
                for half in 0..<2 {
                    let x = size.width - 23 + Double(half * 2 - 1) * progress * 17
                    var seal = context; seal.opacity = fade
                    seal.clip(to: Path(CGRect(x: x + (half == 0 ? -8 : 0), y: 9, width: 8, height: 16)))
                    seal.fill(Path(ellipseIn: CGRect(x: x - 8, y: 9 + progress * 8, width: 16, height: 16)),
                              with: .color(BookPalette.teal))
                }
            } else {
                let x = size.width * progress
                var glint = Path(); glint.move(to: CGPoint(x: x, y: 0))
                glint.addQuadCurve(to: CGPoint(x: size.width, y: size.height * progress),
                                  control: CGPoint(x: x, y: size.height * 0.8))
                context.stroke(glint, with: .color(BookPalette.lampGold.opacity(fade)), lineWidth: 1)
            }
        }
    }
}

/// A quick stitch beneath the chosen action. It acknowledges selection only;
/// the authored result and existing mechanics still decide what happens next.
private struct BookChoiceThread: ViewModifier {
    let selected: Bool
    let identity: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var progress = 0.0

    func body(content: Content) -> some View {
        content.overlay(alignment: .bottom) {
            GeometryReader { proxy in
                Path { path in
                    path.move(to: CGPoint(x: 4, y: proxy.size.height - 2))
                    path.addCurve(to: CGPoint(x: proxy.size.width - 4, y: proxy.size.height - 2),
                                  control1: CGPoint(x: proxy.size.width * 0.35, y: proxy.size.height - 8),
                                  control2: CGPoint(x: proxy.size.width * 0.7, y: proxy.size.height + 3))
                }
                .trim(from: 0, to: selected ? progress : 0)
                .stroke(BookPalette.lampGold, style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .task(id: "\(identity)|\(selected)") {
            guard selected else { progress = 0; return }
            if reduceMotion { progress = 1; return }
            withAnimation(.easeOut(duration: 0.55)) { progress = 1 }
        }
        .onChange(of: reduceMotion) { _, reduced in
            if reduced {
                var transaction = Transaction(); transaction.disablesAnimations = true
                withTransaction(transaction) { progress = selected ? 1 : 0 }
            }
        }
    }
}

/// A tactile press style for the Book's hand-made tap targets: a gentle scale
/// and brightness dip while held, on a soft spring. The press response is direct
/// manipulation (not autonomous motion), so it intentionally stays active under
/// Reduce Motion. Purely visual: it does not fire haptics or sounds, so it is
/// safe to layer onto buttons that already play their own `BookFeedback` cue.
struct BookPressStyle: ButtonStyle {
    var scale: CGFloat = 0.96
    /// Frequent controls still deserve to feel physical, but should not spend
    /// the haptic budget on every touch-down (calendar cells, formatting tools,
    /// and similar quick choices). Consequential actions keep the default.
    var playsHaptic = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            // A press-down scale is direct manipulation, not autonomous motion,
            // so Apple's HIG keeps it even under Reduce Motion. We deliberately
            // do NOT gate this on reduceMotion so taps always feel alive.
            .scaleEffect(configuration.isPressed ? scale : 1, anchor: .center)
            .brightness(configuration.isPressed ? 0.05 : 0)
            .opacity(configuration.isPressed ? 0.92 : 1)
            .animation(.spring(response: 0.26, dampingFraction: 0.6), value: configuration.isPressed)
            .onChange(of: configuration.isPressed) { _, isPressed in
                if isPressed && playsHaptic { BookFeedback.pressTick() }
            }
    }
}

extension ButtonStyle where Self == BookPressStyle {
    /// Tactile press feedback matching the Book's parchment aesthetic.
    static func bookPress(scale: CGFloat = 0.96, playsHaptic: Bool = true) -> BookPressStyle {
        BookPressStyle(scale: scale, playsHaptic: playsHaptic)
    }
}

/// A pointer-only lift for large, crafted surfaces. It is deliberately opt-in:
/// small utility buttons already get enough feedback from `BookPressStyle`, and
/// the Book should never feel as if every piece of ink is clamoring for notice.
struct BookCardHoverModifier: ViewModifier {
    func body(content: Content) -> some View {
        content.hoverEffect(.lift)
    }
}

extension View {
    func bookCardHover() -> some View {
        modifier(BookCardHoverModifier())
    }
}
