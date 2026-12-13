import SwiftUI
import OSLog
import Darwin.Mach
#if canImport(AudioToolbox)
import AudioToolbox
#endif
#if canImport(UIKit)
import UIKit
#endif
#if os(iOS) && canImport(Contacts) && canImport(ContactsUI)
import Contacts
import ContactsUI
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

/// The Book's hidden systems may keep exact scores, costs, thresholds, and
/// clocks. Reader-facing views translate that state into felt condition and
/// consequence so the Book reads like one living character, not a dashboard.
///
/// Real-world facts (prices, dates, event times, weather, and health readings)
/// remain exact. These helpers are only for fictional simulation state.
enum BookMechanicPresentation {
    static func belief(_ value: Int) -> String {
        BeliefLexicon.label(for: max(0, min(100, value)))
    }

    static func quantity(_ value: Int, none: String, some: String, many: String) -> String {
        if value <= 0 { return none }
        if value <= 2 { return some }
        return many
    }

    static func progress(current: Int, total: Int) -> String {
        guard total > 0, current > 0 else { return "The first marks are waiting." }
        if current >= total { return "The binding is ready." }
        if current * 2 < total { return "The binding has begun to gather." }
        return "The binding is nearly holding together."
    }

    static func pressure(current: Int, limit: Int) -> String {
        guard current > 0 else { return "The page is holding steady." }
        if limit > 0, current >= limit { return "The story is coming apart at the edges." }
        if limit > 0, current * 2 >= limit { return "The edges are beginning to forget themselves." }
        return "A little static is worrying the margin."
    }

    static func faeStanding(warmth: Int, claim: Int) -> String {
        if claim >= 60 { return "The old law is watching this relationship closely." }
        if warmth >= 55 { return "The welcome here has grown unmistakably warm." }
        if warmth >= 20 { return "The welcome is warming, cautiously." }
        if claim > 0 { return "The ledger remembers unfinished old law." }
        return "Neither side has decided what to make of the other yet."
    }

    static func pactPresence(
        territory: PactTerritory,
        chapter: AcademyChapter?,
        tier: PactTier
    ) -> String {
        guard let chapter else { return "No Talisman has made this place its own." }
        switch tier {
        case .contesting:
            return "\(chapter.talismanName) has begun leaving small signs here."
        case .influenced:
            return "\(chapter.talismanName) is often found in these margins."
        case .controlled:
            return "\(chapter.talismanName) has become part of how this place speaks."
        case .dominated:
            return "\(chapter.talismanName) has made this place unmistakably its own."
        case .sovereign:
            return "\(chapter.talismanName) moves here with the confidence of an old resident."
        case .none:
            return "\(territory.name) is quiet."
        }
    }
}

struct LabStatusCard: View {
    let report: LocalModelReport
    let storeReport: BookStore.Report
    let databaseReport: BookDatabase.Report
    let lastBraidDuration: TimeInterval?

    private var durationText: String {
        guard let lastBraidDuration else {
            return "no dry ink yet"
        }
        return "\(Int(lastBraidDuration.rounded()))s to dry"
    }

    private var archiveText: String {
        "\(storeReport.dayCount)d / \(storeReport.pageCount)p kept"
    }

    private var shelfStatusText: String {
        let backupText = databaseReport.backupCount > 0 ? " · \(databaseReport.backupCount) backup\(databaseReport.backupCount == 1 ? "" : "s")" : ""
        return "the shelves are holding · v\(databaseReport.schemaVersion) · \(databaseReport.loadSource.rawValue)\(backupText)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Label(report.state == .ready ? "local brain awake" : "local brain dreaming", systemImage: report.state == .ready ? "checkmark.circle" : "hourglass")
                Spacer(minLength: 8)
                Label(durationText, systemImage: "timer")
            }

            HStack(spacing: 10) {
                Label(archiveText, systemImage: "archivebox")
                Spacer(minLength: 8)
                Label("today \(storeReport.todayPageCount)p", systemImage: "calendar")
            }

            if let lastError = databaseReport.lastError ?? storeReport.lastError {
                Text(lastError)
                    .lineLimit(2)
                    .foregroundStyle(.red.opacity(0.88))
            } else {
                Text(shelfStatusText)
                    .lineLimit(1)
                    .foregroundStyle(MaterialInk.text.opacity(0.62))
            }
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(MaterialInk.text.opacity(0.82))
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(.white.opacity(0.12), lineWidth: 1)
        }
    }
}


struct BodySourceCard: View {
    let bodySignal: BodySourceSignal?
    let message: String
    let isRequesting: Bool
    let hasRequested: Bool
    let isAvailable: Bool
    let onRequest: () -> Void

    private var title: String {
        bodySignal == nil ? "Body Doorway" : "Body Page awake"
    }

    private var statusText: String {
        if let bodySignal {
            return bodySignal.status.capitalized
        }
        if !isAvailable {
            return "no doorway"
        }
        if isRequesting {
            return "listening"
        }
        return hasRequested ? "tap to listen again" : "door unopened"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: bodySignal == nil ? "heart.text.square" : "checkmark.seal")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(BookPalette.teal)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(BookPalette.ink)
                    Text(statusText)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(BookPalette.ink.opacity(0.56))
                }

                Spacer()

                if isRequesting {
                    ProgressView()
                        .tint(BookPalette.teal)
                } else {
                    Button {
                        onRequest()
                    } label: {
                        Image(systemName: bodySignal == nil ? "heart.circle" : "arrow.clockwise.circle")
                            .font(.title3.weight(.semibold))
                    }
                    .buttonStyle(.bookPress())
                    .foregroundStyle(BookPalette.teal)
                    .disabled(!isAvailable)
                    .accessibilityLabel(bodySignal == nil ? "Open the body doorway" : "Listen again")
                }
            }

            if let bodySignal {
                Text(bodySignal.phrase)
                    .font(.system(.body, design: .serif))
                    .foregroundStyle(BookPalette.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Text(message)
                .font(.caption)
                .foregroundStyle(BookPalette.ink.opacity(0.62))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .parchmentSurface(accent: BookPalette.teal, isActive: bodySignal != nil)
    }
}

struct WeatherSourceCard: View {
    let weatherSignal: WeatherSourceSignal?
    let message: String
    let isRequesting: Bool
    let hasRequested: Bool
    let isAvailable: Bool
    let onRequest: () -> Void

    private var title: String {
        weatherSignal == nil ? "Weather Doorway" : "Weather Page awake"
    }

    private var statusText: String {
        if let weatherSignal {
            return weatherSignal.currentTemperature ?? "sky read"
        }
        if !isAvailable {
            return "no window"
        }
        if isRequesting {
            return "listening"
        }
        return hasRequested ? "tap to listen again" : "door unopened"
    }

    private var iconName: String {
        weatherSignal?.conditionSymbolName ?? "cloud.sun"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: iconName)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(BookPalette.gold)
                    .frame(width: 28)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(BookPalette.ink)
                    Text(statusText)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(BookPalette.ink.opacity(0.56))
                }

                Spacer()

                if isRequesting {
                    ProgressView()
                        .tint(BookPalette.teal)
                } else {
                    Button {
                        onRequest()
                    } label: {
                        Image(systemName: weatherSignal == nil ? "location.circle" : "arrow.clockwise.circle")
                            .font(.title3.weight(.semibold))
                    }
                    .buttonStyle(.bookPress())
                    .foregroundStyle(BookPalette.teal)
                    .disabled(!isAvailable)
                    .accessibilityLabel(weatherSignal == nil ? "Open the weather doorway" : "Listen to the sky again")
                }
            }

            if let weatherSignal {
                Text(weatherSignal.phrase)
                    .font(.system(.body, design: .serif))
                    .foregroundStyle(BookPalette.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Text(message)
                .font(.caption)
                .foregroundStyle(BookPalette.ink.opacity(0.62))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .parchmentSurface(accent: BookPalette.gold, isActive: weatherSignal != nil)
    }
}

struct AnchorSourceCard: View {
    let proximity: AnchorProximity?
    let message: String
    let isChecking: Bool
    let hasRequested: Bool
    let isAvailable: Bool
    let onRequest: () -> Void

    private var title: String {
        proximity == nil ? "Outer Stacks Doorway" : "Anchor awake"
    }

    private var statusText: String {
        if let proximity {
            return "\(Int(proximity.distanceMeters.rounded()))m · \(proximity.anchor.kind.title)"
        }
        if !isAvailable {
            return "no ley reading"
        }
        if isChecking {
            return "listening"
        }
        return hasRequested ? "tap to check again" : "door unopened"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "mappin.and.ellipse")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(BookPalette.teal)
                    .frame(width: 28)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(BookPalette.ink)
                    Text(statusText)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(BookPalette.ink.opacity(0.56))
                }

                Spacer()

                if isChecking {
                    ProgressView()
                        .tint(BookPalette.teal)
                } else {
                    Button {
                        onRequest()
                    } label: {
                        Image(systemName: proximity == nil ? "location.magnifyingglass" : "arrow.clockwise.circle")
                            .font(.title3.weight(.semibold))
                    }
                    .buttonStyle(.bookPress())
                    .foregroundStyle(BookPalette.teal)
                    .disabled(!isAvailable)
                    .accessibilityLabel(proximity == nil ? "Check nearby Anchors" : "Check nearby Anchors again")
                }
            }

            if let proximity {
                Text(proximity.anchor.name)
                    .font(.system(.body, design: .serif).weight(.semibold))
                    .foregroundStyle(BookPalette.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Text(message)
                .font(.caption)
                .foregroundStyle(BookPalette.ink.opacity(0.62))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .parchmentSurface(accent: BookPalette.teal, isActive: proximity != nil)
    }
}

struct StoryFieldStatusCard: View {
    let surface: SurfacePage?
    let events: [NarrativeEvent]
    let isPreparing: Bool

    private var metadata: [String: String] {
        surface?.payload.metadata ?? [:]
    }

    private var hasPreparedPage: Bool {
        metadata["storyScene"]?.nonEmpty != nil
    }

    private var title: String {
        hasPreparedPage ? "Vignette ready" : "Story Field"
    }

    private var statusText: String {
        if isPreparing {
            return "ink moving"
        }
        if hasPreparedPage {
            return "page waiting"
        }
        if surface != nil {
            return "packet chosen"
        }
        return "listening"
    }

    private var packetText: String {
        guard let packetID = metadata["packetID"]?.nonEmpty else {
            return "no packet chosen yet"
        }
        return "packet \(String(packetID.prefix(8)))"
    }

    private var bookGlowText: String {
        let glow = metadata["bookGlow"]?.nonEmpty ?? metadata["playerBelief"]?.nonEmpty
        return glow.map { "belief \($0)" } ?? "belief unread"
    }

    private var threads: [String] {
        metadataList("selectedThreads")
    }

    private var entities: [String] {
        metadataList("selectedEntities")
    }

    private var relationships: [String] {
        metadataList("selectedRelationships")
    }

    private var signals: [String] {
        metadataLines("realSignals")
    }

    private var pressures: [String] {
        metadataLines("relationshipPressures")
    }

    private var recentChoiceEvents: [NarrativeEvent] {
        Array(events
            .filter { $0.kind == .choiceSelected || $0.sourcePageType == .narrativeOS }
            .sorted { $0.createdAt > $1.createdAt }
            .prefix(3))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "point.3.connected.trianglepath.dotted")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(BookPalette.violet)
                    .frame(width: 28)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(BookPalette.ink)
                    Text(statusText)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(BookPalette.ink.opacity(0.56))
                }

                Spacer()

                if isPreparing {
                    ScribeInkMeter(accent: BookPalette.violet, reduceMotion: true)
                        .frame(width: 98)
                        .accessibilityLabel("The vignette is taking ink")
                } else {
                    Text(bookGlowText)
                        .font(.caption.monospacedDigit().weight(.bold))
                        .foregroundStyle(BookPalette.violet)
                }
            }

            Text(statusBody)
                .font(.system(.body, design: .serif))
                .foregroundStyle(BookPalette.ink)
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 8) {
                StoryFieldDebugLine(icon: "number", label: "packet", value: packetText)
                if let proseStatus = metadata["proseStatus"]?.nonEmpty {
                    StoryFieldDebugLine(icon: "pencil.and.scribble", label: "ink", value: proseStatus)
                }
                if !threads.isEmpty {
                    StoryFieldDebugLine(icon: "point.3.connected.trianglepath.dotted", label: "thread", value: threads.prefix(2).joined(separator: " / "))
                }
                if !entities.isEmpty {
                    StoryFieldDebugLine(icon: "person.text.rectangle", label: "entities", value: entities.prefix(3).joined(separator: ", "))
                }
                if !relationships.isEmpty {
                    StoryFieldDebugLine(icon: "arrow.triangle.branch", label: "ties", value: relationships.prefix(2).joined(separator: ", "))
                }
            }

            if !signals.isEmpty || !pressures.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(Array(signals.prefix(2).enumerated()), id: \.offset) { _, signal in
                        Text(signal)
                            .storyFieldSmallText()
                    }
                    ForEach(Array(pressures.prefix(1).enumerated()), id: \.offset) { _, pressure in
                        Text(pressure)
                            .storyFieldSmallText()
                    }
                }
            }

            if !recentChoiceEvents.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("recent turns")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(BookPalette.ink.opacity(0.54))
                    ForEach(recentChoiceEvents, id: \.id) { event in
                        Text(event.summary)
                            .storyFieldSmallText()
                    }
                }
            }
        }
        .padding(16)
        .parchmentSurface(accent: BookPalette.violet, isActive: surface != nil || isPreparing)
    }

    private var statusBody: String {
        if hasPreparedPage {
            return "The next vignette has enough weight to open."
        }
        if surface != nil {
            return "I've chosen what the next vignette will be about."
        }
        return "I haven't laid a vignette in the margin yet."
    }

    private func metadataList(_ key: String) -> [String] {
        metadata[key]?
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty } ?? []
    }

    private func metadataLines(_ key: String) -> [String] {
        metadata[key]?
            .split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty } ?? []
    }
}

private struct StoryFieldDebugLine: View {
    let icon: String
    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: icon)
                .font(.caption.weight(.semibold))
                .foregroundStyle(BookPalette.ink.opacity(0.5))
                .frame(width: 18)
            Text(label)
                .font(.caption.weight(.semibold))
                .foregroundStyle(BookPalette.ink.opacity(0.52))
                .frame(width: 54, alignment: .leading)
            Text(value)
                .font(.caption.weight(.semibold))
                .foregroundStyle(BookPalette.ink.opacity(0.72))
                .lineLimit(2)
        }
    }
}

struct StatusBanner: View {
    let message: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text(message)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(BookPalette.nightText.opacity(0.94))
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 8)

            if let actionTitle, let action {
                Button(actionTitle) {
                    action()
                }
                .font(.footnote.weight(.bold))
                .buttonStyle(.bookPress())
                .foregroundStyle(BookPalette.teal)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BookPalette.nightPanel.opacity(0.88), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(BookPalette.lampGold.opacity(0.26), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.28), radius: 10, x: 0, y: 6)
    }
}

/// A slip says what went wrong in the Book's own words. The system's error
/// text ("The operation couldn't be completed…") goes to the log, never onto
/// paper.
func slipLine(_ line: String, logging error: Error) -> String {
    appLog.error("\(line, privacy: .public) \(String(describing: error), privacy: .private)")
    return line
}

/// The material identity of one thing the Book has pushed out between its
/// leaves. The message remains the accessibility and lifecycle key; the rest
/// is provenance, never decoration inferred by parsing its prose.
struct BookStatusSlipPresentation: Equatable {
    enum Kind: String, Equatable {
        case mutter
        case receipt
        case business
        case argument
        case embarrassment
        case room
        case collateral
    }

    var message: String
    var kind: Kind
    var attribution: String? = nil
    var portraitAssetName: String? = nil
    var markAssetName: String? = nil

    var seed: Int { message.stableHash }

    var eyebrow: String {
        switch kind {
        case .mutter: return "UNDER MY BREATH"
        case .receipt: return "PRESSED INTO THE MARGIN"
        case .business:
            return attribution.map { "\($0.uppercased()) · FIELD NOTE" } ?? "ACADEMY FIELD NOTE"
        case .argument: return "THE ACADEMY DISAGREES"
        case .embarrassment: return "I SPOKE TOO SOON"
        case .room: return "A ROOM HAS AN OPINION"
        case .collateral: return "CAUGHT IN THE MARGINS"
        }
    }

    var systemImage: String {
        switch kind {
        case .mutter: return "text.book.closed"
        case .receipt: return "checkmark.seal"
        case .business: return "pencil.and.scribble"
        case .argument: return "quote.bubble"
        case .embarrassment: return "pencil.line"
        case .room: return "door.left.hand.open"
        case .collateral: return "arrow.triangle.branch"
        }
    }

    var paperTexture: String {
        switch kind {
        case .business, .collateral: return "PaperTextureArchiveFlecked"
        case .argument, .receipt: return "PaperTextureLaidCotton"
        case .embarrassment: return "PaperTextureRagHandmade"
        case .room: return "PaperTextureVellum"
        case .mutter: return "ParchmentFiber"
        }
    }

    var accent: Color {
        switch kind {
        case .business, .embarrassment: return BookPalette.rubricRed
        case .argument: return BookPalette.violet
        case .room, .receipt: return BookPalette.teal
        case .collateral: return BookPalette.gold
        case .mutter: return BookPalette.violet
        }
    }

    var paperColor: Color {
        switch kind {
        case .business, .collateral:
            return Color(red: 0.94, green: 0.88, blue: 0.73)
        case .argument:
            return Color(red: 0.93, green: 0.89, blue: 0.80)
        case .embarrassment:
            return Color(red: 0.90, green: 0.82, blue: 0.69)
        case .room:
            return Color(red: 0.90, green: 0.89, blue: 0.79)
        case .receipt:
            return Color(red: 0.93, green: 0.90, blue: 0.80)
        case .mutter:
            return BookPalette.page
        }
    }

    var rotation: Double {
        let step = Double(UInt(bitPattern: seed) % 9)
        return (step - 4) * 0.11
    }

    static func ordinary(message: String, hasAction: Bool) -> BookStatusSlipPresentation {
        BookStatusSlipPresentation(
            message: message,
            kind: hasAction ? .receipt : .mutter
        )
    }
}

/// A small piece of paper cut by a hand. All four edges wander because this is
/// loose matter, not a leaf still sewn to the spine.
private struct BookStatusScrapShape: Shape {
    var seed: Int
    var amplitude: CGFloat = 1.8

    func path(in rect: CGRect) -> Path {
        func jitter(_ salt: Int) -> CGFloat {
            let mixed = UInt(bitPattern: seed &* 2_654_435_761 &+ salt &* 40_503)
            return (CGFloat(mixed % 1_001) / 1_000 - 0.5) * 2 * amplitude
        }

        let steps = 15
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + amplitude, y: rect.minY + amplitude + jitter(0)))

        for step in 0...steps {
            let t = CGFloat(step) / CGFloat(steps)
            path.addLine(to: CGPoint(
                x: rect.minX + rect.width * t,
                y: rect.minY + amplitude + jitter(step)
            ))
        }
        for step in 0...steps {
            let t = CGFloat(step) / CGFloat(steps)
            path.addLine(to: CGPoint(
                x: rect.maxX - amplitude + jitter(step + 53),
                y: rect.minY + rect.height * t
            ))
        }
        for step in 0...steps {
            let t = CGFloat(step) / CGFloat(steps)
            path.addLine(to: CGPoint(
                x: rect.maxX - rect.width * t,
                y: rect.maxY - amplitude + jitter(step + 107)
            ))
        }
        for step in 0...steps {
            let t = CGFloat(step) / CGFloat(steps)
            path.addLine(to: CGPoint(
                x: rect.minX + amplitude + jitter(step + 163),
                y: rect.maxY - rect.height * t
            ))
        }
        path.closeSubpath()
        return path
    }
}

private struct BookStatusFoldCornerShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        path.closeSubpath()
        return path
    }
}

/// A transient Book update as loose matter rather than app chrome. Its paper
/// hugs the words; it never takes the height of the Book merely because the
/// overlay offered that much room.
struct BookStatusSlip: View {
    let presentation: BookStatusSlipPresentation
    var actionTitle: String?
    var action: (() -> Void)?
    var onDismiss: (() -> Void)?

    private var scrapShape: BookStatusScrapShape {
        BookStatusScrapShape(seed: presentation.seed)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                provenanceMark

                Text(presentation.eyebrow)
                    .font(.system(size: 9, weight: .black, design: .serif))
                    .tracking(1.15)
                    .foregroundStyle(presentation.accent.opacity(0.88))
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)

                Rectangle()
                    .fill(presentation.accent.opacity(0.30))
                    .frame(height: 0.7)

                if let onDismiss {
                    Button(action: onDismiss) {
                        ZStack(alignment: .topTrailing) {
                            BookStatusFoldCornerShape()
                                .fill(presentation.accent.opacity(0.16))
                            Image(systemName: "chevron.down")
                                .font(.system(size: 8, weight: .black))
                                .foregroundStyle(BookPalette.ink.opacity(0.50))
                                .padding(.top, 5)
                                .padding(.trailing, 5)
                        }
                        .frame(width: 28, height: 24)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Tuck this scrap away")
                }
            }

            Text(presentation.message)
                .font(.system(size: 14, weight: .semibold, design: .serif))
                .foregroundStyle(BookPalette.ink.opacity(0.90))
                .lineLimit(5)
                .minimumScaleFactor(0.88)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            if let actionTitle, let action {
                Button(action: action) {
                    HStack(spacing: 6) {
                        Text(actionTitle)
                        Image(systemName: "arrow.turn.up.left")
                            .font(.caption2.weight(.black))
                    }
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(presentation.accent)
                    .padding(.vertical, 3)
                    .overlay(alignment: .bottom) {
                        Rectangle()
                            .fill(presentation.accent.opacity(0.48))
                            .frame(height: 0.8)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, 12)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .background {
            ZStack {
                BookStatusScrapShape(seed: presentation.seed &+ 29, amplitude: 1.4)
                    .fill(BookPalette.paper.opacity(0.96))
                    .rotationEffect(.degrees(-0.75))
                    .offset(x: -3, y: 5)

                scrapShape
                    .fill(presentation.paperColor)

                scrapShape
                    .fill(ImagePaint(image: Image(presentation.paperTexture), scale: 0.34))
                    .opacity(0.15)
                    .blendMode(.multiply)

                VStack(spacing: 13) {
                    ForEach(0..<3, id: \.self) { _ in
                        Rectangle()
                            .fill(presentation.accent.opacity(0.07))
                            .frame(height: 0.6)
                    }
                }
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .padding(.bottom, 10)
                .mask(scrapShape)
            }
        }
        .overlay {
            scrapShape
                .stroke(BookPalette.parchmentEdge.opacity(0.28), lineWidth: 0.8)
        }
        .overlay(alignment: .bottomTrailing) {
            if let markAssetName = presentation.markAssetName {
                Image(markAssetName)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 31, height: 31)
                    .opacity(0.34)
                    .rotationEffect(.degrees(8))
                    .offset(x: 7, y: 7)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .rotationEffect(.degrees(presentation.rotation))
        .shadow(color: .black.opacity(0.30), radius: 7, x: 1, y: 5)
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private var provenanceMark: some View {
        if let portraitAssetName = presentation.portraitAssetName {
            Image(portraitAssetName)
                .resizable()
                .scaledToFill()
                .frame(width: 29, height: 29)
                .clipShape(Circle())
                .saturation(0.72)
                .overlay {
                    Circle()
                        .stroke(presentation.accent.opacity(0.58), lineWidth: 1)
                }
        } else {
            Image(systemName: presentation.systemImage)
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(presentation.accent.opacity(0.86))
                .frame(width: 25, height: 25)
                .overlay {
                    Circle()
                        .stroke(presentation.accent.opacity(0.24), lineWidth: 0.8)
                }
        }
    }
}

struct BeliefScoreBadge: View {
    let score: Int
    var isPaused = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isBreathing = false
    @State private var pop = false
    @State private var inkBurstTrigger = 0

    private var clampedScore: Int {
        min(100, max(0, score))
    }

    private var normalized: Double {
        Double(clampedScore) / 100
    }

    private var tierName: String {
        BeliefLexicon.label(for: clampedScore)
    }

    private var glowRadius: CGFloat {
        4 + normalized * 18
    }

    private var glowOpacity: Double {
        0.22 + normalized * 0.48
    }

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "sparkle")
                .font(.caption.weight(.bold))
                .symbolEffect(.pulse, options: .speed(0.55), value: isBreathing && !isPaused)

            Text(tierName)
                .font(.caption.weight(.black))
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .foregroundStyle(BookPalette.lampGold)
        .padding(.horizontal, 11)
        .padding(.vertical, 7)
        .frame(minWidth: 86, maxWidth: 132)
        .background(
            Capsule(style: .continuous)
                .fill(BookPalette.nightPanel.opacity(0.72))
        )
        .overlay {
            Capsule(style: .continuous)
                .stroke(BookPalette.lampGold.opacity(0.34 + normalized * 0.38), lineWidth: 1)
        }
        .shadow(
            color: BookPalette.lampGold.opacity(glowOpacity * (isBreathing ? 1.0 : 0.62)),
            radius: glowRadius * (isBreathing ? 1.08 : 0.78),
            x: 0,
            y: 0
        )
        .overlay {
            LivingInkBurst(
                trigger: inkBurstTrigger,
                text: tierName,
                mood: .belief,
                intensity: 0.42,
                isPaused: isPaused
            )
            .frame(width: 154, height: 78)
        }
        .scaleEffect(isBreathing && !reduceMotion && !isPaused ? 1.025 : 1.0)
        .animation(
            reduceMotion || isPaused ? nil : .easeInOut(duration: 2.4 - normalized * 0.7).repeatForever(autoreverses: true),
            value: isBreathing
        )
        .scaleEffect(pop && !reduceMotion && !isPaused ? 1.18 : 1.0)
        .onAppear {
            guard !reduceMotion && !isPaused else { return }
            isBreathing = true
        }
        .onChange(of: isPaused) { _, paused in
            if paused {
                isBreathing = false
                pop = false
            } else if !reduceMotion {
                isBreathing = true
            }
        }
        .onChange(of: score) { _, _ in
            BookFeedback.play(.sourceRefresh)
            if !isPaused {
                inkBurstTrigger += 1
            }
            guard !reduceMotion && !isPaused else { return }
            withAnimation(.spring(response: 0.26, dampingFraction: 0.45)) {
                pop = true
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.22) {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
                    pop = false
                }
            }
        }
        .accessibilityLabel("Your Belief is \(clampedScore)")
        .help("Your Belief is \(clampedScore)")
    }
}

struct GlowEntityMenuItem: Identifiable, Equatable {
    var id: String
    var name: String
    var kind: String
    var glow: Int
    var line: String

    var glowName: String {
        BeliefLexicon.label(for: glow)
    }
}

struct GlowPageMenuItem: Identifiable, Equatable {
    var id: String
    var type: BookPageType
    var sourceID: String
    var title: String
    var detail: String
    var symbolName: String
    var glow: Int
    var narrativeWeight: Int

    var glowName: String {
        BeliefLexicon.label(for: glow)
    }

    var curationWeight: Int {
        glow + narrativeWeight
    }
}

struct GlowBookSectionMenuItem: Identifiable, Equatable {
    var id: String
    var title: String
    var detail: String
}

struct GlowEnchantmentMenuItem: Identifiable, Equatable {
    var id: String
    var title: String
    var detail: String
}

struct GlowSpellMenuItem: Identifiable, Equatable {
    var id: String
    var title: String
    var detail: String
    /// Who kept this practice, shown under the row so a spell never looks like
    /// something the Book made up on the spot.
    var attribution: String
}

/// One book on the Bindery shelf, named the way a Reader thinks of it
/// ("October", not "Monthly Edition"). Tapping it reads it, binding it first
/// when it hasn't been bound yet.
struct GlowShelfBook: Identifiable, Equatable {
    var kind: PublicationEditionKind
    /// The finished period this row reads or binds. Nil while the first one
    /// is still being written; the row then says when it will be ready.
    var periodID: PublicationPeriodID?
    var title: String
    var detail: String
    var isBound: Bool
    /// Finished, and the Reader hasn't opened it yet.
    var isNew = false

    var id: String { kind.rawValue }
    var isReady: Bool { periodID != nil }

    var symbolName: String {
        switch kind {
        case .weekly: return "newspaper"
        case .monthly: return "book.pages"
        case .seasonal: return "leaf"
        case .annual: return "books.vertical"
        default: return "book"
        }
    }
}

enum GlowBeliefMode {
    case give
    case take
}

enum GlowMenuAction {
    case giveBelief(GlowEntityMenuItem)
    case takeBelief(GlowEntityMenuItem)
    case openCastMember(GlowEntityMenuItem)
    case givePageBelief(GlowPageMenuItem)
    case takePageBelief(GlowPageMenuItem)
    case spellCompass
    case openAlmanac
    case openEnchantment(GlowEnchantmentMenuItem)
    case openSpell(GlowSpellMenuItem)
    case openPage(BookPageType)
    case openFlyleaf
    case openStorySoFar
    case openPlayfulMission
    case openBookSection(String)
    case openPagewright
    case openBindery
    case openBleed
    case bindBleed
    case bindWeeklyIssue
    case rebindWeeklyIssue
    case bindMonthlyEdition
    case bindSeasonalEdition
    case bindAnnualEdition
    case exportPlainInk
    case exportSealedCopy
    case openSubscriptions
    case openPrintStudio
    case publishSeasonalVolume
    case readShelfBook(GlowShelfBook)
    case openBookShop
    case openPactMap
    case openPeopleOfTheBook
    case openNeighbours
}

private enum GlowMenuSection: String, CaseIterable, Identifiable {
    case bindery
    case pages
    case belief
    case magic
    case book

    var id: String { rawValue }

    var title: String {
        switch self {
        case .belief:
            return "The Cast"
        case .magic:
            return "Magic"
        case .pages:
            return "Pages"
        case .bindery:
            return "The Bindery"
        case .book:
            return "Book"
        }
    }

    var subtitle: String {
        switch self {
        case .belief:
            return "Visit the people currently alive in the margins."
        case .magic:
            return "Take a Compass Run, cast a Spell, enchant a photograph."
        case .pages:
            return "Find open threads and Pages tucked deeper in the binding."
        case .bindery:
            return "Today's paper, your week, your month, and your Book in print."
        case .book:
            return "Read the Wonder Compass source, or keep a copy of me."
        }
    }

    var symbolName: String {
        switch self {
        case .belief:
            return "sparkle.magnifyingglass"
        case .magic:
            return "wand.and.stars"
        case .pages:
            return "book.pages"
        case .bindery:
            return "books.vertical.fill"
        case .book:
            return "book.closed"
        }
    }

    var assetName: String {
        switch self {
        case .belief:
            return "MarginaliaLavender"
        case .magic:
            return "MarginaliaCompass"
        case .pages:
            return "MarginaliaScrap"
        case .bindery:
            return "MarginaliaSeal"
        case .book:
            return "MarginaliaStar"
        }
    }

    var rowOffset: CGFloat {
        switch self {
        case .bindery:
            return 164
        case .pages:
            return 242
        case .belief:
            return 320
        case .magic:
            return 470
        case .book:
            return 476
        }
    }

}

enum JournalSealChoice: String, Identifiable {
    case photo, text, audio, weather, anchor, gazetteer, atlas, labyrinthMap

    var id: String { rawValue }
    var title: String {
        switch self {
        case .photo: "Photo"
        case .text: "Text"
        case .audio: "Audio"
        case .weather: "Weather Page"
        case .anchor: "Nearby Anchor"
        case .gazetteer: "The Gazetteer"
        case .atlas: "The Atlas"
        case .labyrinthMap: "Map of the Labyrinth"
        }
    }
    var note: String {
        switch self {
        case .photo: "Something you saw."
        case .text: "Something you want to tell me."
        case .audio: "Something said aloud."
        case .weather: "What the sky is doing."
        case .anchor: "Let me remember this spot."
        case .gazetteer: "The places you have kept."
        case .atlas: "Follow the marks on the map."
        case .labyrinthMap: "The Academy, room by room."
        }
    }
}

/// The Book draws each finished card out of its leaves before seating it.
private enum BookCommandCardArrival {
    static var extraction: Animation { .easeOut(duration: 0.24) }
    static var settling: Animation { .spring(response: 0.48, dampingFraction: 0.88) }

    static func offset(
        stage: Int,
        sourceBookRect: CGRect,
        viewportWidth: CGFloat,
        panelWidth: CGFloat,
        panelTop: CGFloat,
        stackHeight: CGFloat
    ) -> CGSize {
        switch stage {
        case 0:
            let measured = sourceBookRect.width > 40 && sourceBookRect.height > 80
            return CGSize(
                width: measured ? sourceBookRect.midX - (viewportWidth - 14 - panelWidth / 2) : 34,
                height: measured ? sourceBookRect.midY - (panelTop + stackHeight / 2) : 32
            )
        case 1: return CGSize(width: 72, height: 10)
        default: return .zero
        }
    }
}

/// Glow's dark, gold-edged stock with its inset cotton leaf. Shadows belong
/// to the cut paper, so scrolling the words does not blur the whole menu again.
private struct BookCommandCardPaper: View {
    let seed: Int

    var body: some View {
        ZStack {
            DeckledPaperScrapShape(seed: seed, amplitude: 2.2)
                .fill(BookPalette.nightPanel)
                .shadow(color: .black.opacity(0.50), radius: 30, x: 0, y: 20)
            Color.clear
                .overlay { frame }
                .clipShape(DeckledPaperScrapShape(seed: seed, amplitude: 2.2))
                .drawingGroup()
        }
    }

    private var frame: some View {
        let outerCut = DeckledPaperScrapShape(seed: seed, amplitude: 2.2)
        let innerCut = DeckledPaperScrapShape(seed: seed &+ 919, amplitude: 1.65)

        return ZStack {
            outerCut.fill(BookPalette.nightPanel)
            BookCommandCardTexture(
                stock: .archiveFlecked,
                seed: seed,
                opacity: 0.15
            )
            .clipShape(outerCut)
            outerCut.stroke(BookPalette.lampGold.opacity(0.78), lineWidth: 1.4)

            ZStack {
                LinearGradient(
                    colors: [
                        BookPalette.paper,
                        BookPalette.page.opacity(0.99),
                        BookPalette.lampGold.opacity(0.12)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                BookCommandCardTexture(
                    stock: .laidCotton,
                    seed: seed &+ 919,
                    opacity: 0.25
                )
                innerCut.stroke(BookPalette.ink.opacity(0.16), lineWidth: 1)
            }
            .clipShape(innerCut)
            .padding(8)
        }
        .clipShape(outerCut)
    }
}

private struct BookCommandCardTexture: View {
    let stock: LeafPaperStock
    let seed: Int
    let opacity: Double

    var body: some View {
        func materialUnit(_ salt: Int) -> CGFloat {
            let mixed = seed &+ salt &* 5_003
            let raw = UInt(bitPattern: mixed.stableScramble) % 10_000
            return CGFloat(raw) / 9_999
        }

        // Texture fills the paper's measured bounds; its source image must
        // never enlarge a row's ZStack and cover the preceding choices.
        return GeometryReader { proxy in
            Image(stock.assetName)
                .resizable()
                .scaledToFill()
                .frame(width: proxy.size.width, height: proxy.size.height)
                .saturation(0)
                .contrast(1.06)
                .scaleEffect(1.05)
                .rotationEffect(.degrees(Double(materialUnit(11) - 0.5) * 1.2))
                .offset(
                    x: (materialUnit(13) - 0.5) * 10,
                    y: (materialUnit(17) - 0.5) * 10
                )
                .frame(width: proxy.size.width, height: proxy.size.height)
                .clipped()
        }
        .opacity(opacity)
        .blendMode(.multiply)
        .allowsHitTesting(false)
    }
}

private struct BookCommandCardCloseSeal: View {
    let label: String
    let onClose: () -> Void

    var body: some View {
        Button(action: onClose) {
            ZStack {
                Circle().fill(BookPalette.nightPanel)
                Circle().stroke(BookPalette.lampGold.opacity(0.72), lineWidth: 1.4)
                Image(systemName: "xmark")
                    .font(.headline.weight(.black))
                    .foregroundStyle(BookPalette.lampGold)
            }
            .frame(width: 54, height: 54)
            .shadow(color: .black.opacity(0.32), radius: 10, x: 0, y: 6)
        }
        .buttonStyle(.bookPress())
        .accessibilityLabel(label)
    }
}

private struct BookCommandCardRings: View {
    var body: some View {
        ZStack {
            ForEach(0..<4, id: \.self) { index in
                Circle()
                    .stroke(BookPalette.lampGold.opacity(0.08), lineWidth: 1)
                    .frame(width: CGFloat(360 + index * 160), height: CGFloat(360 + index * 160))
                    .offset(x: 150, y: -180)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
    }
}

/// Capture and Place are leaves of the Book now, not cards drawn out of it:
/// Place is the map pasted inside the front board, Capture the first of the
/// Notes at the back. Each keeps its own field drawings and destinations.
enum JournalSealLeafKind: Hashable {
    case capture, place

    var title: String { self == .capture ? "Capture" : "Place" }
    /// The running head, as the leaf is printed.
    var runningHead: String { self == .capture ? "NOTES" : "THE ENDPAPER MAP" }
    var aside: String {
        self == .capture ? "A little of the outside." : "Where your feet have been."
    }
    var choices: [JournalSealChoice] {
        self == .capture ? [.photo, .text, .audio] : [.weather, .anchor, .gazetteer, .atlas, .labyrinthMap]
    }
    var motif: JournalFieldDrawing.Motif { self == .capture ? .moth : .compass }
}

/// One destination on a Capture or Place leaf: a deckled scrap tipped onto
/// the paper, with its pen drawing in a little fibre window.
struct JournalSealChoiceRow: View {
    let choice: JournalSealChoice
    var isEnabled: Bool = true
    let action: () -> Void

    var body: some View {
        let rowSeed = "journal-option-\(choice.id)".stableHash
        let cut = DeckledPaperScrapShape(seed: rowSeed, amplitude: 1.45)
        let stock: LeafPaperStock = switch choice {
        case .photo, .gazetteer: .archiveFlecked
        case .text: .laidCotton
        case .audio, .anchor: .vellum
        case .weather, .labyrinthMap: .ragHandmade
        case .atlas: .rebelWeathered
        }

        return Button(action: action) {
            HStack(spacing: 10) {
                ZStack {
                    Image("ParchmentFiber")
                        .resizable()
                        .scaledToFill()
                        .opacity(0.42)
                    JournalFieldDrawing(motif: .choice(choice))
                        .padding(4)
                        .foregroundStyle(BookPalette.ink.opacity(0.78))
                }
                .frame(width: 44, height: 44)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay { RoundedRectangle(cornerRadius: 8).stroke(BookPalette.lampGold.opacity(0.40), lineWidth: 1) }
                .padding(1)
                .drawingGroup()
                .padding(-1)

                VStack(alignment: .leading, spacing: 4) {
                    Text(choice.title)
                        .font(.system(.headline, design: .serif).weight(.bold))
                    Text(choice.note)
                        .font(.system(.caption, design: .serif))
                        .foregroundStyle(BookPalette.ink.opacity(0.74))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 4)
                Image(systemName: "chevron.right")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(BookPalette.ink.opacity(0.38))
            }
            .foregroundStyle(BookPalette.ink)
            .padding(8)
            .frame(maxWidth: .infinity, minHeight: 62, alignment: .leading)
            .background {
                ZStack {
                    cut.fill(LinearGradient(
                        colors: [BookPalette.paper.opacity(0.92), BookPalette.page.opacity(0.86)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ))
                    BookCommandCardTexture(stock: stock, seed: rowSeed, opacity: 0.22)
                    cut.stroke(BookPalette.ink.opacity(0.10), lineWidth: 1)
                }
                .clipShape(cut)
                .drawingGroup()
            }
            .contentShape(cut)
        }
        .buttonStyle(.bookPress())
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.48)
        .accessibilityLabel(choice.title)
        .accessibilityHint(isEnabled ? choice.note : "The Weather Page is already opening, or the Book is busy with another working.")
    }
}

/// Small pen drawings rather than chrome icons: all share the same thin,
/// rounded ink stroke, with a little asymmetry in the feather and fern.
struct JournalFieldDrawing: View {
    enum Motif { case moth, compass, sprig, choice(JournalSealChoice) }
    let motif: Motif

    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 48, y: size.height / 48)
            var ink = Path()
            func line(_ points: [CGPoint]) {
                guard let first = points.first else { return }
                ink.move(to: first)
                for point in points.dropFirst() { ink.addLine(to: point) }
            }
            func segment(_ x: CGFloat, _ y: CGFloat, _ a: CGFloat, _ b: CGFloat) {
                line([CGPoint(x: x, y: y), CGPoint(x: a, y: b)])
            }
            switch motif {
            case .moth:
                ink.move(to: CGPoint(x: 24, y: 29))
                ink.addCurve(to: CGPoint(x: 8, y: 15), control1: CGPoint(x: 10, y: 34), control2: CGPoint(x: 2, y: 12))
                ink.addQuadCurve(to: CGPoint(x: 24, y: 23), control: CGPoint(x: 15, y: 13))
                ink.addQuadCurve(to: CGPoint(x: 40, y: 15), control: CGPoint(x: 34, y: 10))
                ink.addCurve(to: CGPoint(x: 24, y: 29), control1: CGPoint(x: 47, y: 31), control2: CGPoint(x: 31, y: 35))
                segment(24, 18, 24, 36)
                segment(24, 19, 20, 13)
                segment(24, 19, 28, 12)
                segment(13, 21, 20, 27)
                segment(35, 20, 28, 27)
            case .compass, .choice(.atlas):
                ink.addEllipse(in: CGRect(x: 9, y: 9, width: 30, height: 30))
                line([CGPoint(x: 24, y: 5), CGPoint(x: 29, y: 24), CGPoint(x: 24, y: 43), CGPoint(x: 19, y: 24), CGPoint(x: 24, y: 5)])
                segment(4, 24, 15, 24)
                segment(33, 24, 44, 24)
                segment(24, 12, 24, 35)
            case .sprig:
                ink.move(to: CGPoint(x: 5, y: 39))
                ink.addQuadCurve(to: CGPoint(x: 42, y: 10), control: CGPoint(x: 29, y: 35))
                for index in 0..<5 {
                    let x = CGFloat(12 + index * 6)
                    let y = CGFloat(35 - index * 5)
                    segment(x, y, x - 4, y - 10)
                    segment(x + 1, y - 1, x + 11, y + 1)
                }
            case .choice(.photo):
                line([CGPoint(x: 8, y: 10), CGPoint(x: 40, y: 12), CGPoint(x: 38, y: 37), CGPoint(x: 6, y: 35), CGPoint(x: 8, y: 10)])
                line([CGPoint(x: 11, y: 29), CGPoint(x: 20, y: 21), CGPoint(x: 27, y: 28), CGPoint(x: 32, y: 24), CGPoint(x: 35, y: 30)])
                ink.addEllipse(in: CGRect(x: 28, y: 16, width: 5, height: 5))
            case .choice(.text):
                ink.move(to: CGPoint(x: 12, y: 37))
                ink.addQuadCurve(to: CGPoint(x: 37, y: 7), control: CGPoint(x: 14, y: 8))
                ink.addQuadCurve(to: CGPoint(x: 12, y: 37), control: CGPoint(x: 38, y: 31))
                segment(8, 42, 32, 14)
                segment(19, 28, 28, 27)
                segment(24, 22, 33, 21)
                segment(7, 43, 28, 43)
            case .choice(.audio):
                ink.addRoundedRect(in: CGRect(x: 19, y: 7, width: 10, height: 23), cornerSize: CGSize(width: 5, height: 5))
                ink.move(to: CGPoint(x: 13, y: 22))
                ink.addCurve(to: CGPoint(x: 35, y: 22), control1: CGPoint(x: 13, y: 40), control2: CGPoint(x: 35, y: 40))
                segment(24, 35, 24, 42)
                segment(17, 42, 31, 42)
                segment(7, 18, 7, 26)
                segment(41, 16, 41, 28)
            case .choice(.weather):
                ink.move(to: CGPoint(x: 10, y: 29))
                ink.addCurve(to: CGPoint(x: 13, y: 18), control1: CGPoint(x: 0, y: 23), control2: CGPoint(x: 5, y: 15))
                ink.addCurve(to: CGPoint(x: 32, y: 18), control1: CGPoint(x: 16, y: 5), control2: CGPoint(x: 32, y: 7))
                ink.addCurve(to: CGPoint(x: 37, y: 30), control1: CGPoint(x: 47, y: 13), control2: CGPoint(x: 49, y: 30))
                segment(10, 30, 37, 30)
                segment(15, 35, 12, 41)
                segment(26, 35, 23, 41)
                segment(37, 35, 34, 41)
            case .choice(.anchor):
                ink.addEllipse(in: CGRect(x: 21, y: 6, width: 6, height: 6))
                segment(24, 12, 24, 40)
                segment(15, 20, 33, 20)
                ink.move(to: CGPoint(x: 8, y: 29))
                ink.addQuadCurve(to: CGPoint(x: 24, y: 40), control: CGPoint(x: 12, y: 40))
                ink.addQuadCurve(to: CGPoint(x: 40, y: 29), control: CGPoint(x: 38, y: 40))
                line([CGPoint(x: 8, y: 35), CGPoint(x: 8, y: 29), CGPoint(x: 14, y: 31)])
                line([CGPoint(x: 34, y: 31), CGPoint(x: 40, y: 29), CGPoint(x: 40, y: 35)])
            case .choice(.gazetteer):
                line([CGPoint(x: 6, y: 12), CGPoint(x: 23, y: 16), CGPoint(x: 41, y: 10), CGPoint(x: 41, y: 35), CGPoint(x: 24, y: 41), CGPoint(x: 6, y: 36), CGPoint(x: 6, y: 12)])
                segment(24, 17, 24, 40)
                segment(10, 20, 18, 22)
                segment(10, 27, 18, 29)
                segment(29, 22, 36, 19)
                segment(29, 29, 36, 26)
            case .choice(.labyrinthMap):
                // A little surveyed maze, distinct from the Atlas compass.
                line([CGPoint(x: 27, y: 7), CGPoint(x: 7, y: 7), CGPoint(x: 7, y: 41), CGPoint(x: 41, y: 41), CGPoint(x: 41, y: 7), CGPoint(x: 34, y: 7)])
                line([CGPoint(x: 15, y: 7), CGPoint(x: 15, y: 24), CGPoint(x: 25, y: 24)])
                line([CGPoint(x: 34, y: 7), CGPoint(x: 34, y: 33), CGPoint(x: 15, y: 33), CGPoint(x: 15, y: 41)])
                line([CGPoint(x: 23, y: 15), CGPoint(x: 27, y: 15), CGPoint(x: 27, y: 24)])
                segment(7, 24, 15, 24)
                segment(24, 33, 24, 41)
            }
            context.stroke(ink, with: .foreground, style: StrokeStyle(lineWidth: 1.05, lineCap: .round, lineJoin: .round))
        }
    }
}

/// A few burned letters shake free of the Belief card as it is drawn into
/// place, rise off its top and sides like sparks off a fire, and go dark.
/// Kin to the website's sheet embers (`LandingPage/book.css`,
/// `sheet-letter-burn`): same edges, same timings, same three-step burn.
///
/// One Canvas on one animation timeline. The burst's timeline pauses when the
/// last letter has burned out, so it costs nothing once it is over.
///
/// `.stream` is the contact form's ember drift (`contact-letter-rise`): a
/// slow, endless rise from behind the card's top edge for as long as the
/// card is open. It ticks at 30 fps, the ambient budget the desk lamp keeps.
private struct BeliefCardEmbers: View {
    enum Mode { case burst, stream }

    /// The letters that may escape, already uppercased A–Z.
    let alphabet: [Character]
    let count: Int
    var mode: Mode = .burst

    @State private var startDate = Date()
    @State private var seed = Int.random(in: 0..<10_000)
    @State private var isSpent = false

    private struct Ember {
        let glyph: String
        /// Unit position on the card the letter leaves from.
        let origin: CGPoint
        let size: CGFloat
        let drift: CGFloat
        let rise: CGFloat
        let turn: Double
        let delay: Double
        let duration: Double
    }

    private var embers: [Ember] {
        mode == .stream ? streamEmbers : burstEmbers
    }

    /// Already mid-flight when the card arrives (a negative delay, as on the
    /// website), so the stream never starts as a visible wave.
    private var streamEmbers: [Ember] {
        (0..<count).map { i in
            let s = seed
            let duration = Double(8 + (s + i * 3) % 7) + Double((s + i * 41) % 100) / 100
            return Ember(
                glyph: String(alphabet[(s + i * 5) % alphabet.count]),
                // Behind the paper, just below its top edge: each letter
                // surfaces over the cut and climbs into the dark.
                origin: CGPoint(x: CGFloat(6 + (s + i * 37) % 88) / 100, y: CGFloat((s + i * 13) % 4) / 100),
                size: CGFloat(15 + (s + i * 7) % 12),
                drift: CGFloat(-60 + (s + i * 17) % 120),
                rise: -CGFloat(170 + (s + i * 11) % 130),
                turn: Double(-45 + (s + i * 13) % 90),
                delay: -Double((s + i * 173) % 1400) / 100,
                duration: duration
            )
        }
    }

    private var burstEmbers: [Ember] {
        (0..<count).map { i in
            let edge = i % 3 // Top, left, right: the letters leave away from the rows.
            let s = seed
            // Each letter leaves from the card's dark border, not the cream
            // leaf, so its fire has darkness to show against as it rises.
            let x: CGFloat = edge == 0 ? CGFloat(10 + (s + i * 23) % 80) / 100 : (edge == 1 ? -0.015 : 1.015)
            let y: CGFloat = edge == 0 ? -0.01 : CGFloat(10 + (s + i * 19) % 70) / 100
            let sideDrift = CGFloat(22 + (s + i * 5) % 26)
            return Ember(
                glyph: String(alphabet[(s + i * 7) % alphabet.count]),
                origin: CGPoint(x: x, y: y),
                size: CGFloat(19 + (s + i * 3) % 10),
                drift: edge == 0 ? CGFloat(-22 + (s + i * 11) % 45) : (edge == 1 ? -sideDrift : sideDrift),
                rise: -CGFloat(95 + (s + i * 13) % 70),
                turn: Double(-55 + (s + i * 17) % 110),
                delay: Double(150 + (s + i * 37) % 330) / 1000,
                duration: Double(2000 + (s + i * 97) % 650) / 1000
            )
        }
    }

    /// Room beyond the card for the letters to fly into.
    private var flightRoom: CGFloat { mode == .stream ? 280 : 180 }

    private static let palette: [(at: Double, r: Double, g: Double, b: Double)] = [
        (0.00, 1.00, 0.94, 0.71), // #fff0b4, white-hot
        (0.18, 1.00, 0.80, 0.51), // #ffcc82
        (0.45, 1.00, 0.64, 0.32), // #ffa452
        (0.75, 0.65, 0.31, 0.20), // #a55032
        (1.00, 0.53, 0.21, 0.13)  // #873521
    ]
    private static let opacityStops: [(at: Double, value: Double)] = [
        (0.00, 0), (0.10, 1), (0.42, 0.9), (0.74, 0.4), (1.00, 0)
    ]
    private static let streamOpacityStops: [(at: Double, value: Double)] = [
        (0.00, 0), (0.18, 0.95), (0.45, 0.78), (0.75, 0.3), (1.00, 0)
    ]

    private static func interpolate(_ t: Double, _ stops: [(at: Double, value: Double)]) -> Double {
        guard let upper = stops.firstIndex(where: { $0.at >= t }), upper > 0 else { return stops.first?.value ?? 0 }
        let a = stops[upper - 1], b = stops[upper]
        let f = (t - a.at) / max(0.0001, b.at - a.at)
        return a.value + (b.value - a.value) * f
    }

    private static let redStops = palette.map { (at: $0.at, value: $0.r) }
    private static let greenStops = palette.map { (at: $0.at, value: $0.g) }
    private static let blueStops = palette.map { (at: $0.at, value: $0.b) }

    private static func color(_ t: Double) -> Color {
        Color(
            red: interpolate(t, redStops),
            green: interpolate(t, greenStops),
            blue: interpolate(t, blueStops)
        )
    }

    var body: some View {
        let embers = self.embers
        let lifetime = mode == .stream ? .infinity : (embers.map { $0.delay + $0.duration }.max() ?? 0)
        let room = flightRoom
        let isStream = mode == .stream
        TimelineView(.animation(minimumInterval: isStream ? 1.0 / 30 : nil, paused: isSpent)) { timeline in
            Canvas { context, size in
                let card = CGSize(width: size.width - room * 2, height: size.height - room * 2)
                let elapsed = timeline.date.timeIntervalSince(startDate)
                for ember in embers {
                    let t: Double
                    if isStream {
                        let phase = (elapsed - ember.delay).truncatingRemainder(dividingBy: ember.duration)
                        t = phase / ember.duration
                    } else {
                        t = (elapsed - ember.delay) / ember.duration
                    }
                    guard t > 0, t < 1 else { continue }
                    // The burst eases out like a spark thrown; the stream
                    // climbs at a steady, linear drift like the website's.
                    let eased = isStream ? t : 1 - pow(1 - t, 2.2)
                    let opacity = Self.interpolate(t, isStream ? Self.streamOpacityStops : Self.opacityStops)
                    let scale = isStream ? 0.65 + (0.45 - 0.65) * eased : 0.95 + (0.45 - 0.95) * eased
                    let rotation = -12 + (ember.turn + 12) * eased
                    let heat = max(0, 1 - t * (isStream ? 0.9 : 1.25))
                    let letter = Text(ember.glyph).font(.custom("Baskerville-Italic", size: ember.size))

                    var ink = context
                    ink.opacity = opacity
                    ink.translateBy(
                        x: room + ember.origin.x * card.width + ember.drift * eased,
                        y: room + ember.origin.y * card.height + (isStream ? 14 * (1 - eased) : 0) + ember.rise * eased
                    )
                    ink.rotate(by: .degrees(rotation))
                    ink.scaleBy(x: scale, y: scale)

                    // Fire adds light: the halo and glow brighten what is
                    // behind them instead of painting orange over it, and
                    // they cool to coal as the letter climbs.
                    var halo = ink
                    halo.blendMode = .plusLighter
                    halo.addFilter(.blur(radius: 11))
                    halo.draw(halo.resolve(letter.foregroundColor(Color(red: 0.87, green: 0.26, blue: 0.04).opacity(0.35 + 0.65 * heat))), at: .zero)
                    var glow = ink
                    glow.blendMode = .plusLighter
                    glow.addFilter(.blur(radius: 4))
                    glow.draw(glow.resolve(letter.foregroundColor(Color(red: 1.0, green: 0.64, blue: 0.17).opacity(heat))), at: .zero)
                    ink.draw(ink.resolve(letter.foregroundColor(Self.color(t))), at: .zero)
                }
            }
            .padding(-room)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task {
            guard lifetime.isFinite else { return }
            try? await Task.sleep(for: .seconds(lifetime + 0.1))
            isSpent = true
        }
    }
}

struct GlowCommandMenu: View {
    let score: Int
    let surfaceCount: Int
    let capturedPageCount: Int
    let entities: [GlowEntityMenuItem]
    let pageTypes: [GlowPageMenuItem]
    let bookSections: [GlowBookSectionMenuItem]
    let enchantments: [GlowEnchantmentMenuItem]
    let spells: [GlowSpellMenuItem]
    let bleedEditionLabel: String?
    let preparedBleedPDFURL: URL?
    let canBindWeeklyIssue: Bool
    let canBindMonthlyEdition: Bool
    let canBindSeasonalEdition: Bool
    let preparedPagewrightPDFURL: URL?
    let preparedWeeklyIssueCardURL: URL?
    let preparedWeeklyIssuePDFURL: URL?
    let preparedMonthlyEditionURL: URL?
    let preparedSeasonalEditionURL: URL?
    let preparedAnnualEditionURL: URL?
    let preparedPlainInkURL: URL?
    let preparedSaveFileURL: URL?
    let initialSectionID: String?
    /// The Book's live frame in this menu's coordinate space. The Glow card
    /// begins at its fore-edge instead of at the edge of the phone.
    let sourceBookRect: CGRect
    let onCreateCastMember: () -> Void
    let onClose: () -> Void
    let onSelectAction: (GlowMenuAction) -> Void
    /// What the Book named this reader. The Glow panel is the one surface the
    /// reader opens deliberately to ask "what am I to you", so the role lives
    /// here rather than in the toolbar, which has no room for it.
    var readerRole: ComposedRole?
    /// Set only while a story with a catch-up ladder is running.
    var storySoFarTitle: String? = nil
    /// The Bindery shelf, built by the caller from the publication catalogue.
    var shelf: [GlowShelfBook] = []
    /// A Bound Year member is shown their order, never asked to join.
    var holdsBoundYear = false
    /// Spend Some Belief's line: what to tap, then what the gift did.
    var lessonGuide: String? = nil
    /// The lesson's gift has been given; the Pixie sits on the line now.
    var lessonGuideFinished = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selectedSection: GlowMenuSection?
    /// Geometry opens first; the selected submenu's rows arrive a beat later.
    /// Building a long Pages/Bindery list inside the same transaction that
    /// grows the paper made the spring spend its first frames laying out rows.
    @State private var revealedSection: GlowMenuSection?
    @State private var submenuRevealTicket = 0
    @State private var isRoleSeatPresented = false
    @State private var isRoleDossierExpanded = false
    @State private var beliefMode: GlowBeliefMode = .give
    @State private var selectedEntity: GlowEntityMenuItem?
    @State private var selectedPage: GlowPageMenuItem?
    @State private var isLit = false
    /// The complete sheet travels as one object. It begins invisibly between
    /// the right-hand leaves, clears their fore-edge to the right, then a hand
    /// draws it left into its resting place. There is no folded or masked state:
    /// the border, close seal, and paper all keep their finished relationship.
    @State private var paperArrivalStage = 0
    /// Natural height of everything inside the panel's scroll view, measured
    /// while no section is open. The closed menu is sized from this so the
    /// five rows never sit under a scroll they did not need.
    @State private var closedContentHeight: CGFloat?

    /// Everything the panel spends above and below its scroll view: 13pt of
    /// top padding, the crest, one stack gap, 10pt of bottom padding.
    private var panelChrome: CGFloat { 58 }

    private struct GlowMenuContentHeightKey: PreferenceKey {
        static var defaultValue: CGFloat = 0

        static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
            value = max(value, nextValue())
        }
    }

    private var tierName: String {
        BeliefLexicon.label(for: score)
    }

    private var menuPaperSeed: Int { "glow-command-menu".stableHash }

    /// The letters that may burn free of the card: the menu's own words.
    private var emberAlphabet: [Character] {
        let letters = ("BELIEF " + tierName).uppercased().filter { $0.isASCII && $0.isLetter }
        return letters.isEmpty ? Array("BELIEF") : Array(letters)
    }

    var body: some View {
        #if DEBUG
        let _ = PerfProbeCounter.body("Glow")
        #endif
        GeometryReader { proxy in
            let panelWidth = min(430, max(294, proxy.size.width * 0.76))
            let panelTop = max(proxy.safeAreaInsets.top + 58, 82)
            // The crest and the role seat sit above the panel inside the same
            // stack, so the panel can only have what they leave behind. Budget
            // for them explicitly: an expanded dossier shrinks the panel, which
            // has its own scroll view, rather than shoving the whole stack off
            // the top of the screen.
            let headerChrome: CGFloat = 74
            // The four-pointed star rises 23pt above the panel while the Glow
            // pill and role seat are visually nudged downward. Give the star a
            // channel of its own so neither surface can cover its tap target.
            let starClearanceChrome: CGFloat = 40
            let roleChrome: CGFloat = readerRole == nil || !isRoleSeatPresented
                ? 0
                : (isRoleDossierExpanded ? 196 : 78)
            let availableHeight = proxy.size.height - panelTop - headerChrome - roleChrome - starClearanceChrome - 14
            // The closed menu is cut to its own rows rather than to a guessed
            // constant. A fixed frame has to be wrong in one direction or the
            // other: 555pt left a grey tail below the last row, 480pt hid part
            // of it behind a scroll, and Dynamic Type moved the right answer
            // every time. Measure the five rows and give them exactly that
            // much paper, up to whatever the screen can actually spare.
            // Expanded submenus still receive the larger, scrollable frame.
            let closedMenuHeight = closedContentHeight.map { $0 + panelChrome } ?? 480
            let panelHeight = max(260, min(availableHeight, selectedSection == nil ? closedMenuHeight : 720))
            let isCompact = proxy.size.width < 720
            let submenuWidth = isCompact ? panelWidth - 28 : min(280, max(232, panelWidth * 0.68))
            let submenuTop = panelTop + (selectedSection?.rowOffset ?? 0) + 44
            let submenuTrailing = isCompact ? 26 : panelWidth + 22
            let panelStackHeight = headerChrome + roleChrome + starClearanceChrome + panelHeight
            let paperOffset = BookCommandCardArrival.offset(
                stage: paperArrivalStage,
                sourceBookRect: sourceBookRect,
                viewportWidth: proxy.size.width,
                panelWidth: panelWidth,
                panelTop: panelTop,
                stackHeight: panelStackHeight
            )

            ZStack {
                Color.black.opacity(0.48)
                    .ignoresSafeArea()
                    .onTapGesture(perform: onClose)

                ambientRings
                    .allowsHitTesting(false)

            }
            // Give both presentation layers the GeometryReader's actual
            // viewport. The scrim can paint outside its layout bounds because
            // it ignores the safe area; using that painted area as the panel's
            // alignment reference can leave the dimmer visible while the menu
            // itself is laid out beyond the screen.
            .frame(width: proxy.size.width, height: proxy.size.height)
            .overlay(alignment: .topTrailing) {
                // Anchored by its top, not centred on the panel. A disclosure
                // grows downward, and the reader-role seat gets real vertical
                // room instead of moving the whole menu above the screen.
                VStack(spacing: 0) {
                    headerBadge
                        .frame(width: min(250, panelWidth * 0.72))
                        .offset(y: 12)
                        .zIndex(3)

                    if isRoleSeatPresented {
                        roleSeat
                            .frame(width: min(320, panelWidth * 0.86))
                            .offset(y: 14)
                            .transition(
                                reduceMotion
                                    ? .opacity
                                    : .move(edge: .top).combined(with: .opacity)
                            )
                            .zIndex(3)
                    }

                    Color.clear
                        .frame(height: starClearanceChrome)
                        .accessibilityHidden(true)

                    mainPanel(width: panelWidth, height: panelHeight)
                        .background {
                            // Letters keep drifting up from behind the card
                            // for as long as it is open.
                            if paperArrivalStage == 2, !reduceMotion {
                                BeliefCardEmbers(
                                    alphabet: emberAlphabet,
                                    count: isCompact ? 18 : 24,
                                    mode: .stream
                                )
                            }
                        }
                        .overlay {
                            // Shed once, as the card is drawn into its seat.
                            if paperArrivalStage == 2, !reduceMotion {
                                BeliefCardEmbers(
                                    alphabet: emberAlphabet,
                                    count: isCompact ? 10 : 12
                                )
                            }
                        }
                }
                .frame(width: panelWidth, height: panelStackHeight, alignment: .top)
                .padding(.top, panelTop)
                .padding(.trailing, 14)
                .offset(paperOffset)
                .opacity(paperArrivalStage == 0 ? 0 : 1)
            }
            .overlay {
                if let revealedSection,
                   revealedSection == selectedSection,
                   !isCompact,
                   paperArrivalStage == 2 {
                    submenu(width: submenuWidth, section: revealedSection)
                        .position(
                            x: proxy.size.width - (submenuWidth / 2) - submenuTrailing,
                            y: submenuTop + 58
                        )
                        .transition(.asymmetric(
                            insertion: .scale(scale: 0.86, anchor: .trailing)
                                .combined(with: .move(edge: .trailing))
                                .combined(with: .opacity),
                            removal: .opacity
                        ))
                }
            }
        }
        .onAppear {
            if let initialSectionID,
               let initialSection = GlowMenuSection(rawValue: initialSectionID) {
                selectedSection = initialSection
                scheduleSubmenuReveal(
                    initialSection,
                    after: reduceMotion ? 0 : 0.72
                )
            }
            BookFeedback.play(.sourceRefresh)
            guard !reduceMotion else {
                paperArrivalStage = 2
                return
            }
            // The sheet is already at full size. Its first visible frame is
            // just beyond the right fore-edge, as though it has cleared the
            // page stack; the second beat draws it left into its final seat.
            withAnimation(BookCommandCardArrival.extraction) {
                paperArrivalStage = 1
            }
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(0.24))
                guard !Task.isCancelled else { return }
                withAnimation(BookCommandCardArrival.settling) {
                    paperArrivalStage = 2
                }
            }
            withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) {
                isLit = true
            }
        }
        .onChange(of: initialSectionID) { _, sectionID in
            guard let sectionID,
                  let section = GlowMenuSection(rawValue: sectionID) else { return }
            selectSection(section)
        }
        .onDisappear {
            submenuRevealTicket &+= 1
        }
    }

    private func mainPanel(width: CGFloat, height: CGFloat) -> some View {
        VStack(spacing: 7) {
            crest

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 10) {
                    // The crest's badge already names the tier immediately
                    // above this, so printing it again here said the same
                    // three words twice, 60pt apart. The panel keeps the
                    // description and lets the badge do the naming.
                    Text(BeliefLexicon.state(for: score))
                        .font(.system(.callout, design: .serif).italic())
                        .foregroundStyle(BookPalette.ink.opacity(0.78))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 20)

                    VStack(spacing: 6) {
                        ForEach(GlowMenuSection.allCases) { section in
                            glowMenuRow(section)
                            if selectedSection == section,
                               revealedSection == section {
                                inlineSubmenu(section)
                            }
                        }
                    }
                    .padding(.horizontal, 10)
                }
                .padding(.top, 4)
                .background {
                    GeometryReader { contentProxy in
                        Color.clear.preference(
                            key: GlowMenuContentHeightKey.self,
                            // An open section reports nothing: the closed
                            // height is what sizes the closed menu, and it
                            // must survive a submenu being opened over it.
                            value: selectedSection == nil ? contentProxy.size.height : 0
                        )
                    }
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            .frame(maxHeight: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .onPreferenceChange(GlowMenuContentHeightKey.self) { height in
                guard height > 0 else { return }
                closedContentHeight = height
            }
        }
        .padding(.top, 13)
        .padding(.bottom, 10)
        .frame(width: width, height: height)
        .background {
            panelPaper
        }
        // The star and the close seal hang over the panel, and the panel's
        // shadow has always fallen from them onto whatever lies beneath.
        .overlay {
            sealShadows
        }
        .overlay(alignment: .bottomTrailing) {
            closeSeal
                .offset(x: -20, y: 18)
        }
        .overlay(alignment: .top) {
            topNotch
                .offset(y: -23)
        }
    }

    /// The panel's paper and the shadow the card throws.
    ///
    /// The shadow used to be taken from the live panel, scroll view and all, and
    /// the panel was masked to its cut on top of that, so every scrolled frame
    /// redid a 30pt blur and a mask over rows that had only moved. The card's
    /// outline is only ever the cut paper, so its shadow is taken from the cut,
    /// beneath the paper and apart from the rows. The rows need no mask: they
    /// sit well inside the cut, and the frame beneath them is already cut to it.
    private var panelPaper: some View {
        BookCommandCardPaper(seed: menuPaperSeed)
    }

    /// The shadow the star and the close seal throw, cast by silhouettes that
    /// sit just beneath them. They are a little smaller than the seals, so they
    /// never show, even while a seal is pressed in.
    private var sealShadows: some View {
        Color.clear
            .overlay(alignment: .top) {
                Circle()
                    .fill(BookPalette.nightPanel)
                    .frame(width: 70, height: 70)
                    .offset(y: -21)
            }
            .overlay(alignment: .bottomTrailing) {
                Circle()
                    .fill(BookPalette.nightPanel)
                    .frame(width: 51, height: 51)
                    .offset(x: -21.5, y: 16.5)
            }
            .shadow(color: .black.opacity(0.50), radius: 30, x: 0, y: 20)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private var headerBadge: some View {
        HStack(spacing: 10) {
            Image(systemName: "sparkle")
                .font(.headline.weight(.bold))
            Text(tierName)
                .font(.headline.weight(.black))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .foregroundStyle(BookPalette.lampGold)
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
        .background(BookPalette.nightPanel.opacity(0.96), in: Capsule(style: .continuous))
        .overlay {
            Capsule(style: .continuous)
                .stroke(BookPalette.lampGold.opacity(0.72), lineWidth: 1)
        }
        .overlay {
            Capsule(style: .continuous)
                .stroke(.white.opacity(0.08), lineWidth: 3)
                .padding(4)
        }
        .shadow(color: BookPalette.lampGold.opacity(isLit ? 0.62 : 0.26), radius: isLit ? 18 : 8)
    }

    /// The reader's name, where they can actually look it up. Tapping opens the
    /// dossier: a role you cannot re-read is a personality-quiz result you
    /// closed once, which is the failure this whole design exists to avoid.
    @ViewBuilder
    private var roleSeat: some View {
        if let readerRole {
            Button {
                BookFeedback.play(.select)
                withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                    isRoleDossierExpanded.toggle()
                }
            } label: {
                VStack(alignment: .leading, spacing: 7) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(readerRole.fullName)
                                .font(.system(.subheadline, design: .serif).weight(.bold))
                                .foregroundStyle(BookPalette.lampGold)
                                .lineLimit(2)
                                .minimumScaleFactor(0.78)
                            if let hands = readerRole.hands {
                                Text(hands.name)
                                    .font(.system(size: 10, weight: .black))
                                    .tracking(0.5)
                                    .foregroundStyle(BookPalette.teal)
                            }
                        }
                        Spacer(minLength: 0)
                        Image(systemName: isRoleDossierExpanded ? "chevron.up" : "chevron.down")
                            .font(.caption2.weight(.black))
                            .foregroundStyle(BookPalette.lampGold.opacity(0.6))
                    }

                    if isRoleDossierExpanded {
                        Text(readerRole.role.dossier)
                            .font(.system(.footnote, design: .serif))
                            .foregroundStyle(.white.opacity(0.82))
                            .lineSpacing(2)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Label(
                            "\(readerRole.role.patronName) keeps an eye on you",
                            systemImage: "person.crop.circle"
                        )
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(BookPalette.teal.opacity(0.9))
                    } else {
                        Text(readerRole.role.gloss)
                            .font(.system(.caption, design: .serif))
                            .foregroundStyle(.white.opacity(0.66))
                            .lineLimit(2)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(.horizontal, 15)
                .padding(.vertical, 11)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(BookPalette.nightPanel.opacity(0.94), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(BookPalette.lampGold.opacity(0.38), lineWidth: 1)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("You are \(readerRole.signature). \(readerRole.role.gloss)")
            .accessibilityHint(isRoleDossierExpanded ? "Collapse the dossier" : "Read the full dossier")
        }
    }

    private var crest: some View {
        // Clearance for the notch star, which hangs over the top edge and
        // reaches 14pt down into the paper. Anything beyond that was empty
        // paper charged against the rows.
        Color.clear
        .frame(height: 26)
        .padding(.top, 2)
        .accessibilityHidden(true)
    }

    private func glowMenuRow(_ section: GlowMenuSection) -> some View {
        let isSelected = section == selectedSection
        let paperStock = glowPaperStock(for: section)
        let paperSeed = "glow-main-option-\(section.id)".stableHash
        let paperCut = DeckledPaperScrapShape(seed: paperSeed, amplitude: 1.45)

        return Button {
            BookFeedback.play(.select)
            selectSection(section)
        } label: {
            // Every point spent on plate, gutter and chevron is a point the
            // subtitle cannot have, and a subtitle one word too wide costs a
            // whole 15pt line on all five rows at once. The row keeps its
            // marginalia plate; the text column gets the rest.
            HStack(spacing: 10) {
                ZStack {
                    Image("ParchmentFiber")
                        .resizable()
                        .scaledToFill()
                        .opacity(0.42)
                    Image(section.assetName)
                        .resizable()
                        .scaledToFit()
                        .padding(section == .book ? 6 : 5)
                        .opacity(isSelected ? 0.96 : 0.76)
                        .shadow(color: BookPalette.lampGold.opacity(0.22), radius: 7)
                }
                .frame(width: 44, height: 44)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(BookPalette.lampGold.opacity(isSelected ? 0.58 : 0.22), lineWidth: 1)
                }
                // A still picture that scrolls with its row. Drawn once, its
                // glow and its clip are not redone on every frame it moves.
                // The point of padding keeps the stroke's outer half in it.
                .padding(1)
                .drawingGroup()
                .padding(-1)

                VStack(alignment: .leading, spacing: 4) {
                    Text(section.title)
                        .font(.system(.headline, design: .serif, weight: .bold))
                        .foregroundStyle(BookPalette.ink)
                    Text(section.subtitle)
                        .font(.system(.caption, design: .serif))
                        .foregroundStyle(BookPalette.ink.opacity(0.74))
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 4)

                Image(systemName: "chevron.right")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(BookPalette.ink.opacity(0.38))
                    .rotationEffect(.degrees(isSelected ? 90 : 0))
            }
            .padding(6)
            .frame(maxWidth: .infinity, minHeight: 58, alignment: .leading)
            .background {
                // The slip of paper — tint, stock and edge — finished as one
                // picture for the same reason. It used to be cut to the slip by
                // a mask laid over the whole row, words and all. The same cut is
                // taken here from the slip's own frame (`Color.clear`), so the
                // stock's overhang and the inner half of the stroked edge come
                // out exactly as that mask left them, and the words need no mask.
                Color.clear
                    .overlay {
                        ZStack {
                            paperCut.fill(
                                LinearGradient(
                                    colors: [
                                        BookPalette.paper.opacity(isSelected ? 0.99 : 0.92),
                                        BookPalette.page.opacity(isSelected ? 0.96 : 0.86)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            glowPaperTexture(
                                stock: paperStock,
                                seed: paperSeed,
                                opacity: isSelected ? 0.27 : 0.22
                            )
                        }
                        .clipShape(paperCut)
                    }
                    .overlay {
                        paperCut
                            .stroke(BookPalette.ink.opacity(isSelected ? 0.20 : 0.10), lineWidth: 1)
                    }
                    .clipShape(paperCut)
                    .drawingGroup()
            }
            .contentShape(paperCut)
            .scaleEffect(isSelected && !reduceMotion ? 1.012 : 1)
        }
        .buttonStyle(.bookPress())
        .accessibilityLabel("\(section.title). \(section.subtitle)")
    }

    private func selectSection(_ section: GlowMenuSection) {
        submenuRevealTicket &+= 1
        if selectedSection == section {
            withAnimation(BookMotion.retreat(reduceMotion)) {
                revealedSection = nil
                selectedSection = nil
            }
            return
        }

        withAnimation(.spring(response: 0.36, dampingFraction: 0.82)) {
            revealedSection = nil
            selectedSection = section
        }
        scheduleSubmenuReveal(section, after: reduceMotion ? 0 : 0.14)
    }

    private func scheduleSubmenuReveal(
        _ section: GlowMenuSection,
        after delay: Double
    ) {
        submenuRevealTicket &+= 1
        let ticket = submenuRevealTicket
        guard delay > 0 else {
            revealedSection = section
            return
        }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled,
                  ticket == submenuRevealTicket,
                  selectedSection == section else { return }
            withAnimation(.easeOut(duration: 0.18)) {
                revealedSection = section
            }
        }
    }

    private func inlineSubmenu(_ section: GlowMenuSection) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(section.title, systemImage: section.symbolName)
                    .font(.caption2.weight(.black))
                    .foregroundStyle(BookPalette.ink.opacity(0.62))
                Spacer()
                Text("\(surfaceCount) rising · \(capturedPageCount) kept")
                    .font(.caption2.monospacedDigit().weight(.bold))
                    .foregroundStyle(BookPalette.teal)
            }

            submenuContent(section: section, compact: true)
        }
        .padding(10)
        .background {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(BookPalette.page.opacity(0.96))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(BookPalette.lampGold.opacity(0.34), lineWidth: 1)
        }
        .transition(.scale(scale: 0.96, anchor: .top).combined(with: .opacity))
    }

    private func submenu(width: CGFloat, section: GlowMenuSection) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(section.title, systemImage: section.symbolName)
                    .font(.caption.weight(.black))
                    .foregroundStyle(BookPalette.ink.opacity(0.64))
                Spacer()
                Text("\(surfaceCount) rising · \(capturedPageCount) kept")
                    .font(.caption2.monospacedDigit().weight(.bold))
                    .foregroundStyle(BookPalette.teal)
            }

            ScrollView(.vertical, showsIndicators: true) {
                submenuContent(section: section, compact: false)
            }
            .frame(maxHeight: 500)
        }
        .padding(12)
        .frame(width: width)
        .background {
            ZStack {
                Image("ParchmentFiber")
                    .resizable()
                    .scaledToFill()
                    .opacity(0.22)
                BookPalette.page.opacity(0.96)
            }
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(BookPalette.lampGold.opacity(0.36), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.28), radius: 18, x: 0, y: 10)
        .id(section.id)
    }

    @ViewBuilder
    private func submenuContent(section: GlowMenuSection, compact: Bool) -> some View {
        switch section {
        case .belief:
            beliefSubmenu(compact: compact)
        case .magic:
            // The Compass Run leads. It is the app's main go-and-do magic, and
            // the Spells sit under it as the smaller, stranger version of the
            // same instinct.
            menuButton(
                title: "Compass Run",
                detail: "Start a Compass Run Page.",
                systemImage: "safari",
                compact: compact
            ) {
                onSelectAction(.spellCompass)
            }
            if !spells.isEmpty {
                Text("Spells")
                    .font(.caption2.weight(.black))
                    .foregroundStyle(BookPalette.ink.opacity(0.58))
                    .padding(.top, 2)
                ForEach(spells) { spell in
                    menuButton(
                        title: spell.title,
                        detail: spell.detail,
                        systemImage: "sparkles",
                        compact: compact
                    ) {
                        onSelectAction(.openSpell(spell))
                    }
                }
            }
            menuButton(
                title: "The Living Almanac",
                detail: "See what temporary weather has got into me.",
                systemImage: "calendar.badge.clock",
                compact: compact
            ) {
                onSelectAction(.openAlmanac)
            }
            Text("Enchantment")
                .font(.caption2.weight(.black))
                .foregroundStyle(BookPalette.ink.opacity(0.58))
                .padding(.top, 2)
            ForEach(enchantments) { enchantment in
                menuButton(
                    title: enchantment.title,
                    detail: enchantment.detail,
                    systemImage: "wand.and.stars",
                    compact: compact
                ) {
                    onSelectAction(.openEnchantment(enchantment))
                }
            }
        case .pages:
            ForEach(GlowPagesMenuLayout.orderedSections, id: \.self) { item in
                switch item {
                case .flyleaf:
                    menuButton(
                        title: "The Flyleaf",
                        detail: "I tuck the things you've said yes to here until they're done.",
                        systemImage: "bookmark.fill",
                        compact: compact
                    ) {
                        onSelectAction(.openFlyleaf)
                    }
                case .playfulMission:
                    menuButton(
                        title: "Playful Mission",
                        detail: "Let one small piece of mischief loose in the ordinary world.",
                        systemImage: "figure.play",
                        compact: compact
                    ) {
                        onSelectAction(.openPlayfulMission)
                    }
                case .pageBelief:
                    pageBeliefSubmenu(compact: compact)
                case .pactMap:
                    menuButton(
                        title: "The Pact Map",
                        detail: "See where the Talismans have been leaving fingerprints on me.",
                        systemImage: "map",
                        compact: compact
                    ) {
                        onSelectAction(.openPactMap)
                    }
                }
            }
            if let storySoFarTitle {
                menuButton(
                    title: storySoFarTitle,
                    detail: "Where this month's story has got to, in a few lines. For when you missed some.",
                    systemImage: "text.book.closed",
                    compact: compact
                ) {
                    onSelectAction(.openStorySoFar)
                }
            }
        case .bindery:
            binderySubmenu(compact: compact)
        case .book:
            ForEach(bookSections) { section in
                menuButton(
                    title: section.title,
                    detail: section.detail,
                    systemImage: "text.book.closed",
                    compact: compact
                ) {
                    onSelectAction(.openBookSection(section.id))
                }
            }
            bookCopiesActions(compact: compact)
        }
    }

    /// The Bindery as a shelf, by when rather than by product: the Bound Year
    /// first (bj: nobody should miss it), the scrapbook, then today's paper, the week, the
    /// month, and a season or year once one has finished. Each book is one
    /// row and one tap: it opens, bound first if it needs to be. Sharing,
    /// re-binding and ordering in print live inside the open book.
    private func binderySubmenu(compact: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            // With the Standing Order retired, the Bound Year is the only order
            // (unless this reader still holds a Standing Order to manage).
            let onlyBoundYear = !DigitalStandingOrder.isOffered && !PackEntitlements.hasStandingOrder
            menuButton(
                title: onlyBoundYear ? "The Bound Year" : "Subscriptions",
                detail: !onlyBoundYear
                    ? "See what is standing, open either order, or stop one without hunting for the way out."
                    : holdsBoundYear
                        ? "Yours is standing. See your next book, change it, or stop it."
                        : "Your Book, printed and posted to you every season. The month you join is in the first one.",
                systemImage: "seal",
                compact: compact
            ) {
                onSelectAction(.openSubscriptions)
            }

            menuButton(
                title: "Scrapbook a Page",
                detail: "Choose kept pages and make a Scrap, Pocket, Issue, or Letter.",
                systemImage: "scissors",
                compact: compact
            ) {
                onSelectAction(.openPagewright)
            }

            menuButton(
                title: "Today's Bleed",
                detail: bleedEditionLabel.map { "Read the \($0) paper." }
                    ?? "Penny's daily paper, in morning and evening editions.",
                systemImage: "newspaper",
                compact: compact
            ) {
                onSelectAction(.openBleed)
            }

            ForEach(shelf) { book in
                menuButton(
                    title: book.title,
                    detail: book.detail,
                    systemImage: book.symbolName,
                    compact: compact,
                    isDisabled: !book.isReady,
                    badge: book.isNew ? "New" : nil
                ) {
                    onSelectAction(.readShelfBook(book))
                }
            }

            menuButton(
                title: "Older Books & PDFs",
                detail: "Every past paper, issue, month and season. Bind or share any of them.",
                systemImage: "books.vertical.fill",
                compact: compact
            ) {
                onSelectAction(.openBindery)
            }

            menuButton(
                title: "Order a Book in Print",
                detail: "Any week, month, season or year, printed and posted to you.",
                systemImage: "printer",
                compact: compact
            ) {
                onSelectAction(.openPrintStudio)
            }

        }
    }

    /// Copies of the whole Book, kept with the Book's own section rather than
    /// among the books it binds.
    @ViewBuilder
    private func bookCopiesActions(compact: Bool) -> some View {
        binderyExportButton(
            preparedURL: preparedSaveFileURL,
            shareTitle: "Share Sealed Copy",
            bindTitle: "Seal a Copy",
            detail: "A full backup of me: pages, photos, and continuity.",
            systemImage: "book.closed",
            compact: compact,
            canBind: true,
            bindAction: .exportSealedCopy
        )

        binderyExportButton(
            preparedURL: preparedPlainInkURL,
            shareTitle: "Share Plain Ink",
            bindTitle: "Copy Out Plain Ink",
            detail: "Every kept page as ordinary text.",
            systemImage: "doc.plaintext",
            compact: compact,
            canBind: true,
            bindAction: .exportPlainInk
        )
    }

    /// The Belief lesson's line, at the top of the lists Belief is given in.
    @ViewBuilder
    private func lessonGuideCard(compact: Bool) -> some View {
        if let lessonGuide {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "sparkles")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(BookPalette.lampGold)
                    .frame(width: 18)
                Text(lessonGuide)
                    .font((compact ? Font.caption : Font.subheadline).weight(.semibold))
                    .foregroundStyle(BookPalette.ink)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, compact ? 10 : 12)
            .padding(.vertical, compact ? 8 : 10)
            .background(BookPalette.lampGold.opacity(0.16), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(BookPalette.lampGold.opacity(0.55), lineWidth: 1)
            }
            .accessibilityElement(children: .combine)
            .transition(.opacity)
            // Once the gift is given, she sits on the line that says what it did.
            .background {
                PixieGuideProbe(isActive: lessonGuideFinished, priority: 3, activate: {})
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }

    private func pageBeliefSubmenu(compact: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            lessonGuideCard(compact: compact)
            Picker("Page belief action", selection: $beliefMode) {
                Text("Give Belief").tag(GlowBeliefMode.give)
                Text("Take Belief").tag(GlowBeliefMode.take)
            }
            .pickerStyle(.segmented)

            menuButton(
                title: "The BookShop",
                detail: "The Marginalia Goblins' living market, where the till has opinions and the shelves remember you.",
                systemImage: "books.vertical.fill",
                compact: compact
            ) {
                onSelectAction(.openBookShop)
            }

            ForEach(pageTypes) { page in
                Button {
                    BookFeedback.play(.select)
                    selectedPage = page
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: page.symbolName)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(BookPalette.lampGold)
                            .frame(width: 18)

                        VStack(alignment: .leading, spacing: 3) {
                            Text(page.title)
                                .font((compact ? Font.caption : Font.subheadline).weight(.bold))
                                .foregroundStyle(BookPalette.ink)
                            Text(page.detail)
                                .font(compact ? .caption2 : .caption)
                                .foregroundStyle(BookPalette.ink.opacity(0.82))
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        Spacer()

                        VStack(alignment: .trailing, spacing: 2) {
                            Text(page.glowName)
                                .font(.caption2.weight(.black))
                                .foregroundStyle(BookPalette.teal)
                                .multilineTextAlignment(.trailing)
                                .lineLimit(2)
                        }
                    }
                    .padding(.horizontal, compact ? 10 : 12)
                    .padding(.vertical, compact ? 8 : 10)
                    .background(.white.opacity(0.28), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.bookPress())
                .accessibilityLabel("\(page.title), \(page.glowName)")
                .accessibilityHint(page.detail)
            }
        }
        .confirmationDialog(
            selectedPage.map { confirmationTitle(for: $0) } ?? "Move Page Belief?",
            isPresented: Binding(
                get: { selectedPage != nil },
                set: { if !$0 { selectedPage = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let selectedPage {
                Button("Open \(selectedPage.title)") {
                    onSelectAction(.openPage(selectedPage.type))
                    self.selectedPage = nil
                }
                Button(confirmationButtonTitle(for: selectedPage), role: beliefMode == .take ? .destructive : nil) {
                    let action: GlowMenuAction = beliefMode == .give
                        ? .givePageBelief(selectedPage)
                        : .takePageBelief(selectedPage)
                    onSelectAction(action)
                    self.selectedPage = nil
                }
            }
            Button("Cancel", role: .cancel) {
                selectedPage = nil
            }
        }
    }

    private func beliefSubmenu(compact: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            lessonGuideCard(compact: compact)
            // Spend Some Belief: the names come straight under its line, so
            // the Pixie lands on one the reader can see. The rest of the
            // section comes back once the gift is given.
            if lessonGuide == nil || lessonGuideFinished {
                menuButton(
                    title: "The People of the Book",
                    detail: "Real people from your days: who they are, when they went quiet, and (if you choose) into the story.",
                    systemImage: "person.2.wave.2",
                    compact: compact
                ) {
                    onSelectAction(.openPeopleOfTheBook)
                }

                menuButton(
                    title: "The Neighbours",
                    detail: "The things and creatures and spots in your days that turned into somebody.",
                    systemImage: "house.and.flag",
                    compact: compact
                ) {
                    onSelectAction(.openNeighbours)
                }

                Picker("Belief action", selection: $beliefMode) {
                    Text("Give Belief").tag(GlowBeliefMode.give)
                    Text("Take Belief").tag(GlowBeliefMode.take)
                }
                .pickerStyle(.segmented)

                Button {
                    onCreateCastMember()
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "plus.circle.fill")
                            .font(.headline.weight(.bold))
                            .foregroundStyle(BookPalette.violet)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("Invite a new Cast Member")
                                .font((compact ? Font.caption : Font.subheadline).weight(.bold))
                                .foregroundStyle(BookPalette.ink)
                            Text("State what it is, or give me a photo.")
                                .font(compact ? .caption2 : .caption)
                                .foregroundStyle(BookPalette.ink.opacity(0.66))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(BookPalette.ink.opacity(0.38))
                    }
                    .padding(.horizontal, compact ? 10 : 12)
                    .padding(.vertical, compact ? 8 : 10)
                    .background(BookPalette.violet.opacity(0.12), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(BookPalette.violet.opacity(0.22), lineWidth: 1)
                    }
                }
                .buttonStyle(.bookPress())
                .accessibilityLabel("Invite a new Cast Member")
            }

            // Spend Some Belief: the Pixie lands on the first person on the
            // list. Never the Book itself: the lesson is about giving away.
            let lessonEntityID = (entities.first { $0.id != "the-book" && $0.kind == NarrativeEntityKind.character.rawValue }
                ?? entities.first { $0.id != "the-book" })?.id
            ForEach(entities) { entity in
                let isLessonStep = lessonGuide != nil && !lessonGuideFinished && entity.id == lessonEntityID
                Button {
                    BookFeedback.play(.select)
                    if isLessonStep { PixieGuidePerch.shared.pressed() }
                    selectedEntity = entity
                } label: {
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(entity.name)
                                .font((compact ? Font.caption : Font.subheadline).weight(.bold))
                                .foregroundStyle(BookPalette.ink)
                            Text(entity.line)
                                .font(compact ? .caption2 : .caption)
                                .foregroundStyle(BookPalette.ink.opacity(0.66))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        Spacer()
                        Text(entity.glowName)
                            .font(.caption2.weight(.black))
                            .foregroundStyle(BookPalette.teal)
                            .multilineTextAlignment(.trailing)
                            .lineLimit(2)
                    }
                    .padding(.horizontal, compact ? 10 : 12)
                    .padding(.vertical, compact ? 8 : 10)
                    .background(.white.opacity(0.28), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.bookPress())
                .pixieGuideTarget(isLessonStep, priority: 3, cornerRadius: 8) {
                    BookFeedback.play(.select)
                    selectedEntity = entity
                }
                .accessibilityLabel("\(entity.name), \(entity.glowName)")
            }
        }
        .confirmationDialog(
            selectedEntity.map { "What about \($0.name)?" } ?? "Cast Member",
            isPresented: Binding(
                get: { selectedEntity != nil },
                set: { if !$0 { selectedEntity = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let selectedEntity {
                Button("About") {
                    onSelectAction(.openCastMember(selectedEntity))
                    self.selectedEntity = nil
                }
                Button(confirmationButtonTitle(for: selectedEntity), role: beliefMode == .take ? .destructive : nil) {
                    let action: GlowMenuAction = beliefMode == .give
                        ? .giveBelief(selectedEntity)
                        : .takeBelief(selectedEntity)
                    onSelectAction(action)
                    self.selectedEntity = nil
                }
            }
            Button("Cancel", role: .cancel) {
                selectedEntity = nil
            }
        }
    }

    private func confirmationTitle(for page: GlowPageMenuItem) -> String {
        switch beliefMode {
        case .give:
            return "Give Belief to \(page.title)?"
        case .take:
            return "Take Belief from \(page.title)?"
        }
    }

    private func confirmationButtonTitle(for entity: GlowEntityMenuItem) -> String {
        switch beliefMode {
        case .give:
            return "Give Belief to \(entity.name)"
        case .take:
            return "Take Belief from \(entity.name)"
        }
    }

    private func confirmationButtonTitle(for page: GlowPageMenuItem) -> String {
        switch beliefMode {
        case .give:
            return "Give Belief to \(page.title)"
        case .take:
            return "Take Belief from \(page.title)"
        }
    }

    private func menuButton(
        title: String,
        detail: String,
        systemImage: String,
        compact: Bool,
        isDisabled: Bool = false,
        badge: String? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button {
            BookFeedback.play(.openPage)
            action()
        } label: {
            HStack(spacing: 10) {
                Image(systemName: systemImage)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(BookPalette.lampGold)
                    .frame(width: 18)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(title)
                            .font((compact ? Font.caption : Font.subheadline).weight(.bold))
                            .foregroundStyle(BookPalette.ink)
                        if let badge {
                            Text(badge.uppercased())
                                .font(.system(size: compact ? 8.5 : 9.5, weight: .heavy))
                                .tracking(0.8)
                                .foregroundStyle(BookPalette.ink)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(BookPalette.lampGold, in: Capsule())
                                .accessibilityLabel("new")
                        }
                    }
                    Text(detail)
                        .font(compact ? .caption2 : .caption)
                        .foregroundStyle(BookPalette.ink.opacity(0.66))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Image(systemName: "arrow.up.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(BookPalette.lampGold)
            }
            .padding(.horizontal, compact ? 10 : 12)
            .padding(.vertical, compact ? 8 : 10)
            .background(.white.opacity(0.30), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .opacity(isDisabled ? 0.48 : 1)
        }
        .buttonStyle(.bookPress())
        .disabled(isDisabled)
    }

    @ViewBuilder
    private func binderyExportButton(
        preparedURL: URL?,
        openTitle: String? = nil,
        shareTitle: String,
        bindTitle: String,
        detail: String,
        systemImage: String,
        compact: Bool,
        canBind: Bool,
        bindAction: GlowMenuAction
    ) -> some View {
        if let preparedURL {
            if let openTitle {
                menuButton(
                    title: openTitle,
                    detail: "Open the locked reading copy, or go to the Bindery to re-bind it.",
                    systemImage: systemImage,
                    compact: compact
                ) {
                    onSelectAction(bindAction)
                }
            }
            shareMenuButton(
                title: shareTitle,
                detail: detail,
                systemImage: "square.and.arrow.up",
                url: preparedURL,
                compact: compact
            )
        } else {
            menuButton(
                title: bindTitle,
                detail: canBind ? detail : "Not enough kept pages are ready for this binding yet.",
                systemImage: systemImage,
                compact: compact,
                isDisabled: !canBind
            ) {
                onSelectAction(bindAction)
            }
        }
    }

    private func shareMenuButton(
        title: String,
        detail: String,
        systemImage: String,
        url: URL,
        compact: Bool
    ) -> some View {
        ShareLink(item: url) {
            HStack(spacing: 10) {
                Image(systemName: systemImage)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(BookPalette.teal)
                    .frame(width: 18)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font((compact ? Font.caption : Font.subheadline).weight(.bold))
                        .foregroundStyle(BookPalette.ink)
                    Text(detail)
                        .font(compact ? .caption2 : .caption)
                        .foregroundStyle(BookPalette.ink.opacity(0.66))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Image(systemName: "square.and.arrow.up")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(BookPalette.teal)
            }
            .padding(.horizontal, compact ? 10 : 12)
            .padding(.vertical, compact ? 8 : 10)
            .background(BookPalette.teal.opacity(0.12), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(BookPalette.teal.opacity(0.22), lineWidth: 1)
            }
        }
        .buttonStyle(.bookPress())
    }

    private var closeSeal: some View {
        BookCommandCardCloseSeal(label: "Close Belief menu", onClose: onClose)
    }

    @ViewBuilder
    private var topNotch: some View {
        if readerRole != nil {
            Button(action: toggleRoleSeat) {
                topNotchArtwork
            }
            .buttonStyle(.bookPress())
            .accessibilityLabel(isRoleSeatPresented ? "Hide character sheet" : "Show character sheet")
            .accessibilityHint(
                isRoleSeatPresented
                    ? "Hides what the Book has named you."
                    : "Reveals what the Book has named you."
            )
        } else {
            topNotchArtwork
                .accessibilityHidden(true)
        }
    }

    private var topNotchArtwork: some View {
        ZStack {
            Circle()
                .fill(BookPalette.nightPanel)
                .frame(width: 74, height: 74)
            Circle()
                .stroke(BookPalette.lampGold.opacity(0.80), lineWidth: 1.5)
                .frame(width: 74, height: 74)
            Image(systemName: "sparkle")
                .font(.title.weight(.bold))
                .foregroundStyle(BookPalette.lampGold)
                .shadow(color: BookPalette.lampGold.opacity(isLit ? 0.78 : 0.32), radius: isLit ? 14 : 7)
        }
    }

    private func toggleRoleSeat() {
        guard readerRole != nil else { return }
        BookFeedback.play(.select)
        withAnimation(BookMotion.reveal(reduceMotion)) {
            if isRoleSeatPresented {
                isRoleSeatPresented = false
                isRoleDossierExpanded = false
            } else {
                isRoleSeatPresented = true
            }
        }
    }

    private func glowPaperStock(for section: GlowMenuSection) -> LeafPaperStock {
        switch section {
        case .bindery: return .archiveFlecked
        case .pages: return .laidCotton
        case .belief: return .vellum
        case .magic: return .ragHandmade
        case .book: return .rebelWeathered
        }
    }

    private func glowPaperTexture(
        stock: LeafPaperStock,
        seed: Int,
        opacity: Double
    ) -> some View {
        BookCommandCardTexture(stock: stock, seed: seed, opacity: opacity)
    }

    private var ambientRings: some View {
        BookCommandCardRings()
    }
}

struct BraidingStatusCard: View {
    let quip: String
    let startedAt: Date?

    var body: some View {
        LocalBrainWorkingStatusCard(
            label: "braid",
            quip: quip,
            startedAt: startedAt,
            presentation: .shelf
        )
    }
}

extension Color {
    /// "RRGGBB" → Color; the cast accent hexes live in Shared as plain strings
    /// because InsideCoverCore never imports SwiftUI.
    init(bookHex hex: String) {
        var value: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&value)
        self.init(
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255
        )
    }
}

/// The instant margin reply shown right after a page is kept: a cast member's
/// one-line note, echoing the keep before the surface retires.
struct KeepMarginNoteToast: View {
    let note: KeepMarginalia.Note
    var showsPressHint: Bool = false
    var announcementTitle: String? = nil
    /// Ordinary keeps get one vivid interruption: the cast member. Unlocks may
    /// still explain themselves here, while receipts settle into the faint
    /// trace after the interruption has gone.
    var showsAftermath: Bool = false

    private var voice: KeepMarginalia.Voice? { KeepMarginalia.voice(forSlug: note.castSlug) }
    private var accent: Color { voice.map { Color(bookHex: $0.accentHex) } ?? BookPalette.gold }
    private var speakerNameColor: Color { BookPalette.lampGold }
    private var rejoinderAccent: Color {
        note.rejoinderName
            .flatMap { name in KeepMarginalia.voices.first { $0.name == name } }
            .map { Color(bookHex: $0.accentHex) } ?? BookPalette.gold
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let announcementTitle {
                Label(announcementTitle, systemImage: "theatermasks.fill")
                    .font(.caption.weight(.black))
                    .tracking(0.8)
                    .foregroundStyle(BookPalette.violet)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let findingLine = note.findingLine {
                VStack(alignment: .leading, spacing: 4) {
                    Label("YOU FOUND IT", systemImage: "sparkles")
                        .font(.caption.weight(.black))
                        .foregroundStyle(BookPalette.lampGold)
                    Text(findingLine)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(BookPalette.nightText.opacity(0.84))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.bottom, 2)
            }
            HStack(alignment: .top, spacing: 10) {
                Image(note.assetName)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 36, height: 36)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(accent.opacity(voice == nil ? 0.35 : 0.6), lineWidth: 1))
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 4) {
                        Text(note.castName)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(speakerNameColor)
                        if let glyph = voice?.glyph {
                            Text(glyph)
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(accent.opacity(0.85))
                        }
                    }
                    Text(note.line)
                        .font(.system(.subheadline, design: .serif))
                        .italic()
                        .foregroundStyle(BookPalette.nightText)
                        .fixedSize(horizontal: false, vertical: true)
                    if showsAftermath {
                        if let ripple = note.rippleLine {
                            Text(ripple)
                                .font(.caption2)
                                .foregroundStyle(BookPalette.lampGold.opacity(0.92))
                        }
                        if let carryOutLine = note.carryOutLine {
                            Label(carryOutLine, systemImage: "sparkle.magnifyingglass")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(BookPalette.teal.opacity(0.92))
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.top, 2)
                        }
                        if let braidThreadLine = note.braidThreadLine {
                            Label(braidThreadLine, systemImage: "point.3.filled.connected.trianglepath.dotted")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(BookPalette.lampGold.opacity(0.9))
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.top, 2)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            if let rejoinderLine = note.rejoinderLine,
               let rejoinderName = note.rejoinderName,
               let rejoinderAsset = note.rejoinderAsset {
                HStack(alignment: .top, spacing: 10) {
                    Image(rejoinderAsset)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 28, height: 28)
                        .clipShape(Circle())
                        .overlay(Circle().stroke(rejoinderAccent.opacity(0.6), lineWidth: 1))
                    VStack(alignment: .leading, spacing: 3) {
                        Text(rejoinderName)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(speakerNameColor)
                        Text(rejoinderLine)
                            .font(.system(.subheadline, design: .serif))
                            .italic()
                            .foregroundStyle(BookPalette.nightText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.leading, 12)
            }
            if showsAftermath && !note.consequenceLines.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Label("THE PAGE TOOK HOLD", systemImage: "checkmark.seal.fill")
                        .font(.caption2.weight(.black))
                        .tracking(0.65)
                        .foregroundStyle(BookPalette.teal)

                    ForEach(Array(note.consequenceLines.enumerated()), id: \.offset) { _, line in
                        HStack(alignment: .firstTextBaseline, spacing: 7) {
                            Image(systemName: "sparkle")
                                .font(.system(size: 8, weight: .bold))
                                .foregroundStyle(BookPalette.lampGold.opacity(0.86))
                            Text(line)
                                .font(.caption)
                                .foregroundStyle(BookPalette.nightText.opacity(0.86))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(.top, 2)
                .accessibilityElement(children: .combine)
            }
            if showsPressHint {
                Text("Tap to press a souvenir card.")
                    .font(.caption2)
                    .foregroundStyle(BookPalette.nightText.opacity(0.62))
            }
        }
        .padding(12)
        // This note can land over anything from a quiet desk to a bright Page.
        // Keep its reading surface opaque so the underlying artwork never
        // changes the character's legibility.
        .background(BookPalette.nightPanel, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(BookPalette.gold.opacity(0.2), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.25), radius: 12, y: 4)
    }
}

/// From 8pm, the desk's evening resolution: a braid teaser on kept days, a
/// lamplight note on unwritten ones.
struct BraidEmberStatusCard: View {
    let ember: BraidEmber.Ember

    private var symbolName: String {
        ember.kind == .lamplight ? "lamp.table.fill" : "flame.fill"
    }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: symbolName)
                .font(.system(size: 16))
                .foregroundStyle(MaterialInk.gilt)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 4) {
                Text(ember.line)
                    .font(.system(.subheadline, design: .serif))
                    .italic()
                    .foregroundStyle(MaterialInk.text)
                    .fixedSize(horizontal: false, vertical: true)
                Text(ember.undertone)
                    .font(.caption2)
                    .foregroundStyle(MaterialInk.text.opacity(0.6))
            }
            Spacer(minLength: 0)
        }
        .modifier(BookNightCard(
            cornerRadius: 14,
            padding: 12,
            fillOpacity: 0.46,
            stroke: BookPalette.lampGold,
            strokeOpacity: 0.22,
            onPaper: .aside
        ))
    }
}

/// On weekends, reports which pages the Bindery has sewn into this month's
/// edition over the past week.
struct WeeklySignatureCard: View {
    let line: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "book.closed.fill")
                .font(.system(size: 16))
                .foregroundStyle(BookPalette.teal)
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 4) {
                Text(line)
                    .font(.system(.subheadline, design: .serif))
                    .italic()
                    .foregroundStyle(MaterialInk.text)
                    .fixedSize(horizontal: false, vertical: true)
                Text("The Monthly Binding gathers its signatures.")
                    .font(.caption2)
                    .foregroundStyle(MaterialInk.text.opacity(0.6))
            }
            Spacer(minLength: 0)
        }
        .modifier(BookNightCard(
            cornerRadius: 14,
            padding: 12,
            fillOpacity: 0.46,
            stroke: BookPalette.teal,
            strokeOpacity: 0.22,
            onPaper: .aside
        ))
    }
}

enum ScribeWorkPresentation {
    case shelf
    case page
    case compact
}

private struct ScribeWorkDescriptor {
    let title: String
    let scribe: String
    let assetName: String
    let status: String
    let quip: String
    let accent: Color

    init(label: String) {
        let normalized = label.lowercased()
        switch normalized {
        case let value where value.contains("fae-parley"):
            let identity: (name: String, asset: String) = {
                if value.contains("sentencesalamander") { return ("Sentence Salamander", "LabyrinthFaeSentenceSalamander") }
                if value.contains("punctuationpixie") { return ("Punctuation Pixie", "LabyrinthFaePunctuationPixie") }
                if value.contains("deeploredwarf") { return ("Deep Lore Dwarf", "LabyrinthFaeDeepLoreDwarf") }
                if value.contains("goblin") { return ("Marginalia Goblin", "LabyrinthFaeMarginaliaGoblin") }
                if value.contains("literaryelf") { return ("Literary Elf", "LabyrinthFaeBookSprite") }
                return ("Book Sprite", "LabyrinthFaeBookSprite")
            }()
            self.init(
                title: "\(identity.name) is answering the parley",
                scribe: identity.name,
                assetName: identity.asset,
                status: "Your chosen wording is changing courtesy, Claim, and the next line.",
                quip: "Old law is exact about verbs. The Fae is deciding which one you earned.",
                accent: BookPalette.lampGold
            )
        case let value where value.contains("photo-illumination"):
            self.init(
                title: "The photograph is developing",
                scribe: "Penny Blackletter",
                assetName: "LabyrinthCharacterPennyBlackletter",
                status: "Reading only what the photograph gives her.",
                quip: "Light, texture, and the honest edges of the frame are taking ink.",
                accent: BookPalette.teal
            )
        case let value where value.contains("enchantment") || value.contains("everything-speaks"):
            self.init(
                title: value.contains("everything-speaks") ? "The subject is finding its voice" : "The Enchantment is taking hold",
                scribe: "Sentence Salamander",
                assetName: "LabyrinthFaeSentenceSalamander",
                status: "The spell and the photograph are staying on this device.",
                quip: "A bright sentence is testing the shape of the real thing.",
                accent: BookPalette.lampGold
            )
        case let value where value.contains("story-page-result") || value.contains("story-choice"):
            self.init(
                title: "Your choice is changing the scene",
                scribe: "Punctuation Pixie",
                assetName: "LabyrinthFaePunctuationPixie",
                status: "The consequence is being written into the living page.",
                quip: "The fork has been chosen. The ink is discovering what it cost.",
                accent: BookPalette.violet
            )
        case let value where value.contains("story-page") || value.contains("academy-class") || value.contains("book-jump"):
            self.init(
                title: "The next scene is taking ink",
                scribe: "Book Sprite",
                assetName: "LabyrinthFaeBookSprite",
                status: "I'm carrying your last choice forward.",
                quip: "The old thread is being tied to the next true sentence.",
                accent: BookPalette.violet
            )
        case let value where value.contains("ask-the-book"):
            self.init(
                title: "I'm reading your question",
                scribe: "Deep Lore Dwarf",
                assetName: "LabyrinthFaeDeepLoreDwarf",
                status: "Recent pages and remembered threads are being consulted.",
                quip: "Something useful is being carried up from the lower shelves.",
                accent: BookPalette.teal
            )
        case let value where value.contains("inkrest"):
            self.init(
                title: "Dr. Inkrest is reading with you",
                scribe: "Dr. Selene Inkrest",
                assetName: "LabyrinthCharacterDrSeleneInkrest",
                status: "Your sitting remains private and on this device.",
                quip: "She's leaving enough quiet around the part that matters.",
                accent: BookPalette.teal
            )
        case let value where value.contains("fae-bargain"):
            self.init(
                title: "The Fae is considering the exchange",
                scribe: "Marginalia Goblin",
                assetName: "LabyrinthFaeMarginaliaGoblin",
                status: "The sensory report is being weighed against the old terms.",
                quip: "The ledger is open. The detail, not the category, will decide it.",
                accent: BookPalette.lampGold
            )
        case let value where value.contains("bookshop-clerk") || value.contains("goblin-clerk"):
            self.init(
                title: "The clerk is composing a private opinion",
                scribe: "Marginalia Goblin",
                assetName: "LabyrinthFaeMarginaliaGoblin",
                status: "The stall, your standing, and the current mood are being consulted.",
                quip: "The clerk has rejected two perfectly serviceable compliments as insufficiently mercantile.",
                accent: BookPalette.lampGold
            )
        case let value where value.contains("wonder-compass") || value.contains("compass") || value.contains("playful-mission"):
            self.init(
                title: "The Compass is choosing a passage",
                scribe: "Punctuation Pixie",
                assetName: "LabyrinthFaePunctuationPixie",
                status: "Your constraints are becoming one small, finishable path.",
                quip: "The needle is refusing every adventure too large for today.",
                accent: BookPalette.teal
            )
        case let value where value.contains("stacks-search"):
            self.init(
                title: "The index is reading your question",
                scribe: "Deep Lore Dwarf",
                assetName: "LabyrinthFaeDeepLoreDwarf",
                status: "The search stays inside your private archive.",
                quip: "Names, moods, objects, and old weather are being cross-referenced.",
                accent: BookPalette.teal
            )
        case let value where value.contains("letter"):
            self.init(
                title: "The letter is opening",
                scribe: "Book Sprite",
                assetName: "LabyrinthFaeBookSprite",
                status: "The sender is finding the words that belong on this page.",
                quip: "The seal is warm. The last line is still deciding how honest to be.",
                accent: BookPalette.teal
            )
        case let value where value.contains("monthly-closing") || value.contains("edition"):
            self.init(
                title: "The month is receiving its last page",
                scribe: "Book Sprite",
                assetName: "LabyrinthFaeBookSprite",
                status: "The closing is being written from the pages already kept.",
                quip: "The binding thread is waiting for one final honest paragraph.",
                accent: BookPalette.lampGold
            )
        case let value where value.contains("bleed"):
            self.init(
                title: "Penny is setting the paper",
                scribe: "Penny Blackletter",
                assetName: "LabyrinthCharacterPennyBlackletter",
                status: "The columns are finding their places.",
                quip: "Hold that corner. The type is trying to get out.",
                accent: BookPalette.lampGold
            )
        case let value where value.contains("gossip"):
            self.init(
                title: "The margins are comparing notes",
                scribe: "Marginalia Goblin",
                assetName: "LabyrinthFaeMarginaliaGoblin",
                status: "Clippings and remembered details are being set in order.",
                quip: "One source is being dramatic. The clerk has made a note of it.",
                accent: BookPalette.lampGold
            )
        case let value where value.contains("faculty") || value.contains("research") || value.contains("support-guild"):
            self.init(
                title: "The research desk is awake",
                scribe: "Deep Lore Dwarf",
                assetName: "LabyrinthFaeDeepLoreDwarf",
                status: "The faculty are reading the supplied evidence, not inventing a diagnosis.",
                quip: "Several careful notes are becoming one useful page.",
                accent: BookPalette.teal
            )
        case let value where value.contains("braid"):
            self.init(
                title: value.contains("rewrite") ? "The braid is being rewritten" : "The braid is taking ink",
                scribe: "Sentence Salamander",
                assetName: "LabyrinthFaeSentenceSalamander",
                status: "Today’s kept fragments are being braided on this device.",
                quip: "A ribbon is being tied around the ordinary without squeezing it flat.",
                accent: BookPalette.teal
            )
        // "I want to write, please?" is secret: one sealed card for the whole
        // session, whatever the job, and never the ink.
        case WritingSessionSecrecy.label:
            self.init(
                title: "I'm writing. You can't see it.",
                scribe: "Book Sprite",
                assetName: "LabyrinthFaeBookSprite",
                status: "It's mine until it's ready.",
                quip: "No peeking. I'll show you when it's done.",
                accent: BookPalette.violet
            )
        default:
            self.init(
                title: "The local scribe is writing",
                scribe: "Book Sprite",
                assetName: "LabyrinthFaeBookSprite",
                status: "One private page is taking ink at a time.",
                quip: "The shelves are staying quiet so the sentence can land.",
                accent: BookPalette.violet
            )
        }
    }

    private init(title: String, scribe: String, assetName: String, status: String, quip: String, accent: Color) {
        self.title = title
        self.scribe = scribe
        self.assetName = assetName
        self.status = status
        self.quip = quip
        self.accent = accent
    }
}

struct LocalBrainWorkingStatusCard: View {
    let label: String
    var quip: String? = nil
    var startedAt: Date? = nil
    var queuedCount = 0
    var liveText: String? = nil
    var progressLine: String? = nil
    var liveProgress: LocalBrainProgressViewState? = nil
    var presentation: ScribeWorkPresentation = .page

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var activity: WaitActivity?
    @State private var loosePageSalt = 0
    @State private var radioManager = BookRadioManager.shared
    @State private var paperIsInPlace = false
    @State private var inkIsVisible = false

    /// During a writing session every card is the sealed one, whatever the
    /// model is working on underneath.
    private var isSecret: Bool { WritingSessionSecrecy.isActive }
    private var descriptor: ScribeWorkDescriptor {
        ScribeWorkDescriptor(label: isSecret ? WritingSessionSecrecy.label : label)
    }
    private var isCompact: Bool { presentation == .compact }
    private var emergenceOffset: CGSize {
        switch presentation {
        case .shelf: return CGSize(width: 26, height: 124)
        case .page: return CGSize(width: 18, height: 62)
        case .compact: return CGSize(width: 14, height: 38)
        }
    }
    private var emergenceScale: CGFloat {
        switch presentation {
        case .shelf: return 0.70
        case .page: return 0.80
        case .compact: return 0.86
        }
    }

    private enum WaitActivity: String, CaseIterable {
        case loosePage
        case radio
        case reset

        var title: String {
            switch self {
            case .loosePage: return "Loose page"
            case .radio: return "Radio"
            case .reset: return "60-sec reset"
            }
        }

        var symbol: String {
            switch self {
            case .loosePage: return "book.pages"
            case .radio: return "radio"
            case .reset: return "circle.dotted"
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: isCompact ? 8 : 13) {
            HStack(alignment: .top, spacing: 12) {
                scribePortrait

                VStack(alignment: .leading, spacing: 5) {
                    Text(makingMoment == .bleed ? "AT THE PRESS" : "WRITING PRIVATELY ON THIS DEVICE")
                        .font(.caption2.weight(.black))
                        .tracking(0.7)
                        .foregroundStyle(descriptor.accent)

                    Text(descriptor.title)
                        .font(isCompact ? .subheadline.weight(.bold) : .headline)
                        .foregroundStyle(BookPalette.ink)
                        .fixedSize(horizontal: false, vertical: true)

                    ScribeInkMeter(accent: descriptor.accent, reduceMotion: reduceMotion)

                    if !isCompact {
                        Text(descriptor.status)
                            .font(.caption)
                            .foregroundStyle(BookPalette.ink.opacity(0.62))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                Spacer(minLength: 4)

                if queuedCount > 0 {
                    Text("\(queuedCount) waiting")
                        .font(.caption2.monospacedDigit().weight(.bold))
                        .foregroundStyle(descriptor.accent)
                }
            }

            if !isCompact {
                if let makingMoment {
                    BookMakingScene(moment: makingMoment, onPaper: true)
                        .frame(maxWidth: .infinity)
                        .id(makingMoment)
                }

                ScribeLiveInkPreview(
                    progress: isSecret ? nil : liveProgress,
                    text: isSecret ? nil : liveText,
                    caption: isSecret ? nil : progressLine,
                    accent: descriptor.accent
                )

                Text(isSecret ? descriptor.quip : (quip?.nonEmpty ?? descriptor.quip))
                    .font(.system(.body, design: .serif, weight: .semibold))
                    .lineSpacing(3)
                    .foregroundStyle(BookPalette.ink.opacity(0.82))
                    .id(quip)
                    .transition(.opacity)

                waitActivities

                Label(makingMoment == .bleed
                      ? "Your reading copy will open when the paper is set."
                      : "No cloud. This page and its private source material don't leave your device.",
                      systemImage: makingMoment == .bleed ? "newspaper" : "lock.shield")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(BookPalette.ink.opacity(0.56))
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("You can keep reading while the ink dries.")
                    .font(.caption2)
                    .foregroundStyle(BookPalette.ink.opacity(0.58))
            }
        }
        .opacity(inkIsVisible ? 1 : 0)
        .padding(isCompact ? 12 : 16)
        .deckledPaperScrapSurface(
            accent: descriptor.accent,
            paperStock: .ragHandmade,
            textureSeed: label.stableHash,
            isActive: true
        )
        .scaleEffect(paperIsInPlace ? 1 : emergenceScale, anchor: .bottomTrailing)
        .rotationEffect(.degrees(paperIsInPlace || reduceMotion ? 0 : 2.4), anchor: .bottomTrailing)
        .rotation3DEffect(
            .degrees(paperIsInPlace || reduceMotion ? 0 : -13),
            axis: (x: 0, y: 1, z: 0),
            anchor: .trailing,
            perspective: 0.45
        )
        .offset(paperIsInPlace || reduceMotion ? .zero : emergenceOffset)
        .opacity(paperIsInPlace ? 1 : (reduceMotion ? 0 : 0.88))
        .task {
            await performPaperArrival()
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(makingMoment == .bleed
                            ? "\(descriptor.scribe). \(descriptor.title). At the press."
                            : "\(descriptor.scribe). \(descriptor.title). Writing privately on this device.")
    }

    private var makingMoment: BookMakingMoment? { isSecret ? nil : BookMakingMoment.writing(label: label) }

    @MainActor
    private func performPaperArrival() async {
        if reduceMotion {
            withAnimation(.easeOut(duration: 0.16)) {
                paperIsInPlace = true
                inkIsVisible = true
            }
            return
        }

        await Task.yield()
        guard !Task.isCancelled else { return }
        withAnimation(.spring(response: 0.52, dampingFraction: 0.82)) {
            paperIsInPlace = true
        }
        try? await Task.sleep(for: .milliseconds(360))
        guard !Task.isCancelled else { return }
        withAnimation(.easeOut(duration: 0.20)) {
            inkIsVisible = true
        }
    }

    private var scribePortrait: some View {
        ZStack(alignment: .bottomTrailing) {
            Image(descriptor.assetName)
                .resizable()
                .scaledToFill()
                .frame(width: isCompact ? 46 : 58, height: isCompact ? 46 : 58)
                .clipShape(Circle())
                .overlay {
                    Circle().stroke(descriptor.accent.opacity(0.52), lineWidth: 1)
                }

            Image(systemName: "pencil.and.scribble")
                .font(.caption2.weight(.black))
                .foregroundStyle(BookPalette.paper)
                .padding(5)
                .background(descriptor.accent, in: Circle())
        }
        .accessibilityHidden(true)
    }

    private var waitActivities: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("WHILE THE INK DRIES")
                .font(.caption2.weight(.black))
                .tracking(0.6)
                .foregroundStyle(BookPalette.ink.opacity(0.48))

            HStack(spacing: 7) {
                ForEach(WaitActivity.allCases, id: \.rawValue) { option in
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            activity = activity == option ? nil : option
                        }
                    } label: {
                        Label(option.title, systemImage: option.symbol)
                            .font(.caption2.weight(.bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.72)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .tint(activity == option ? descriptor.accent : BookPalette.ink.opacity(0.62))
                }
            }

            if let activity {
                activityContent(activity)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    @ViewBuilder
    private func activityContent(_ activity: WaitActivity) -> some View {
        switch activity {
        case .loosePage:
            VStack(alignment: .leading, spacing: 8) {
                Text(loosePageText)
                    .font(.system(.caption, design: .serif).italic())
                    .foregroundStyle(BookPalette.ink.opacity(0.78))
                    .fixedSize(horizontal: false, vertical: true)
                Button("Turn the loose page") { loosePageSalt += 1 }
                    .font(.caption2.weight(.bold))
                    .buttonStyle(.bookPress())
                    .foregroundStyle(descriptor.accent)
            }
            .waitActivitySurface(accent: descriptor.accent)
        case .radio:
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    Image(systemName: radioManager.isPlaying ? "dot.radiowaves.left.and.right" : "radio")
                        .foregroundStyle(descriptor.accent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(radioManager.isPlaying ? (radioManager.activeStation?.title ?? "ReEnchanted Radio") : "Let the Radio keep the room")
                            .font(.caption.weight(.bold))
                        Text(radioManager.isPlaying ? radioManager.statusLine : "Pick a station while the page writes.")
                            .font(.caption2)
                            .foregroundStyle(BookPalette.ink.opacity(0.58))
                    }
                    Spacer()
                    if radioManager.isPlaying {
                        Button("Stop") { radioManager.stop() }
                            .font(.caption2.weight(.bold))
                            .buttonStyle(.bordered)
                            .tint(descriptor.accent)
                    }
                }

                let stations = RadioStationRegistry.stations(
                    unlockedPackIDs: Set(PlayerVault.shared.data.ownedPacks ?? [])
                )
                if !stations.isEmpty {
                    HStack(spacing: 7) {
                        ForEach(stations) { station in
                            let isActive = radioManager.isPlaying
                                && radioManager.activeStation?.id == station.id
                            Button {
                                tuneStation(station.id)
                            } label: {
                                Text(station.title)
                                    .font(.caption2.weight(.bold))
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.72)
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                            .tint(isActive ? descriptor.accent : BookPalette.ink.opacity(0.62))
                        }
                    }
                }
            }
            .waitActivitySurface(accent: descriptor.accent)
        case .reset:
            resetView
        }
    }

    private var resetView: some View {
        BreathingMinuteView(accent: descriptor.accent, reduceMotion: reduceMotion, startImmediately: true)
            .waitActivitySurface(accent: descriptor.accent)
    }

    private var loosePageText: String {
        guard !LoosePageReader.fragments.isEmpty else {
            return "A blank leaf has been left here for the sentence that's still arriving."
        }
        return LoosePageReader.fragments[abs("scribe-wait-\(label)-\(loosePageSalt)".stableHash) % LoosePageReader.fragments.count]
    }

    private func tuneStation(_ stationID: String) {
        let unlocked = Set(PlayerVault.shared.data.ownedPacks ?? [])
        // Tapping the station that's already on the air turns the radio off.
        if radioManager.isPlaying, radioManager.activeStation?.id == stationID {
            radioManager.stop()
            return
        }
        radioManager.tune(stationID: stationID, unlockedPackIDs: unlocked)
    }
}

/// Observe the changing preview at the smallest layout boundary. The portrait,
/// paper arrival and optional wait activities do not read progress snapshots.
private struct ScribeLiveInkPreview: View {
    let progress: LocalBrainProgressViewState?
    let text: String?
    let caption: String?
    let accent: Color

    private var progressCaption: String? {
        let value: String?
        if let progress { value = progress.progressLine }
        else { value = caption }
        return value?.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty
    }

    private var livePreview: String? {
        let value: String?
        if let progress { value = progress.preview }
        else { value = text }
        return value?.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty
    }

    var body: some View {
        if let text = livePreview {
            preview(text)
                .transition(.opacity.combined(with: .move(edge: .top)))
        }
    }

    private func preview(_ text: String) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 8) {
                Label("Wet ink", systemImage: "text.cursor")
                    .font(.caption2.weight(.black))
                    .textCase(.uppercase)
                    .foregroundStyle(accent)
                Spacer(minLength: 8)
                if let progressCaption {
                    Text(progressCaption)
                        .font(.caption2.monospacedDigit().weight(.bold))
                        .foregroundStyle(BookPalette.ink.opacity(0.46))
                        .lineLimit(1)
                }
            }

            GhostInkText(text: text)
                .font(.system(.callout, design: .serif))
                .lineSpacing(3)
                .foregroundStyle(BookPalette.ink.opacity(0.82))
                .lineLimit(nil)
                .fixedSize(horizontal: false, vertical: true)
                .layoutPriority(1)
                .contentTransition(.opacity)
        }
        .waitActivitySurface(accent: accent)
        .animation(.easeInOut(duration: 0.18), value: text.count)
    }
}

/// Pass the progress reference through without observing its text here. The
/// wet-ink child owns those invalidations and preserves every streamed update.
struct LiveLocalBrainWorkingStatusCard: View {
    let progress: LocalBrainProgressViewState
    let label: String
    var quip: String? = nil
    var startedAt: Date? = nil
    var queuedCount = 0
    var presentation: ScribeWorkPresentation = .page

    var body: some View {
        LocalBrainWorkingStatusCard(
            label: label,
            quip: quip,
            startedAt: startedAt,
            queuedCount: queuedCount,
            liveProgress: progress,
            presentation: presentation
        )
    }
}

/// Preserves the shelf's existing one-time scroll when the first live preview
/// arrives without making the entire home view observe every Gemma snapshot.
struct LocalBrainPreviewStartObserver: View {
    let progress: LocalBrainProgressViewState
    let isWorking: Bool
    let onPreviewStart: () -> Void

    var body: some View {
        Color.clear
            .frame(width: 0, height: 0)
            .onChange(of: progress.preview) { oldValue, newValue in
                guard isWorking,
                      oldValue?.nonEmpty == nil,
                      newValue?.nonEmpty != nil else { return }
                onPreviewStart()
            }
            .accessibilityHidden(true)
    }
}

private struct GhostInkText: View {
    let text: String

    var body: some View {
        // The model already streams. Re-typing the full accumulated preview at
        // 24 ms intervals multiplied each model update into dozens of text
        // layouts on MainActor, which was visible as sticky scrolling.
        Text(text)
    }
}

/// The 60-second "Do Nothing" minute from Wonder Compass Chapter 10: a single breathing
/// circle that counts one minute down while the chair holds your weight. Shared by the
/// scribe wait card and the Center Page. Optional, never a requirement.
struct BreathingMinuteView: View {
    var accent: Color
    var reduceMotion: Bool
    /// When true the minute begins the moment the view appears (used where opening this
    /// view is itself the "begin"). Otherwise a gentle start button shows first.
    var startImmediately: Bool = false
    /// An optional italic line revealed when the minute lands.
    var completionNote: String? = nil

    @State private var startedAt: Date?

    var body: some View {
        Group {
            if let startedAt {
                running(from: startedAt)
            } else {
                startButton
            }
        }
        .onAppear {
            if startImmediately, startedAt == nil {
                startedAt = Date()
            }
        }
    }

    private var startButton: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.25)) {
                startedAt = Date()
            }
        } label: {
            Label("Begin the minute", systemImage: "circle.dotted")
                .font(.subheadline.weight(.bold))
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .tint(accent)
    }

    private func running(from started: Date) -> some View {
        TimelineView(.periodic(from: started, by: 1)) { timeline in
            let elapsed = max(0, Int(timeline.date.timeIntervalSince(started)))
            let remaining = max(0, 60 - elapsed)
            let breathIn = (elapsed % 8) < 4
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 12) {
                    Circle()
                        .fill(accent.opacity(breathIn ? 0.28 : 0.13))
                        .overlay { Circle().stroke(accent.opacity(0.56), lineWidth: 1) }
                        .frame(
                            width: breathIn && !reduceMotion ? 48 : 36,
                            height: breathIn && !reduceMotion ? 48 : 36
                        )
                        .animation(.easeInOut(duration: 1), value: breathIn)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(leadLine(remaining: remaining, breathIn: breathIn))
                            .font(.callout.weight(.semibold))
                            .fixedSize(horizontal: false, vertical: true)
                        Text(remaining == 0 ? "Stay, read, or close the reset." : "\(remaining) seconds. Stay or bolt; the timer can't chase you.")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(BookPalette.ink.opacity(0.56))
                    }
                    Spacer(minLength: 0)
                }
                if remaining == 0, let completionNote {
                    Text(completionNote)
                        .font(.system(.caption, design: .serif).italic())
                        .foregroundStyle(BookPalette.ink.opacity(0.72))
                        .fixedSize(horizontal: false, vertical: true)
                        .transition(.opacity)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func leadLine(remaining: Int, breathIn: Bool) -> String {
        if remaining == 0 { return "The minute is yours." }
        return breathIn
            ? "Breathe in, without improving anything."
            : "Breathe out. Let the chair hold your weight."
    }
}

private struct ScribeInkMeter: View {
    let accent: Color
    let reduceMotion: Bool

    var body: some View {
        if reduceMotion {
            bars(tick: 0, isActive: false)
        } else {
            TimelineView(.periodic(from: .now, by: 0.8)) { timeline in
                let tick = Int(timeline.date.timeIntervalSinceReferenceDate / 0.8)
                bars(tick: tick, isActive: true)
                    .animation(.easeInOut(duration: 0.35), value: tick)
            }
        }
    }

    private func bars(tick: Int, isActive: Bool) -> some View {
        HStack(spacing: 4) {
            ForEach(0..<4, id: \.self) { index in
                Capsule(style: .continuous)
                    .fill(accent.opacity(index == tick % 4 && isActive ? 0.78 : 0.24))
                    .frame(width: CGFloat(18 + ((index * 11 + tick * 7) % 24)), height: 3)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityHidden(true)
    }
}

private extension View {
    func waitActivitySurface(accent: Color) -> some View {
        padding(10)
            .background(BookPalette.page.opacity(0.72), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .stroke(accent.opacity(0.18), lineWidth: 1)
            }
    }
}

struct ModelStatusCard: View {
    let report: LocalModelReport
    let isInstalling: Bool
    let installMessage: String
    let installProgress: Double?
    let onRefresh: () -> Void
    let onInstall: () -> Void

    private var statusColor: Color {
        switch report.state {
        case .missing:
            return BookPalette.gold
        case .ready:
            return BookPalette.teal
        case .unavailable:
            return .red.opacity(0.78)
        }
    }

    private var iconName: String {
        switch report.state {
        case .missing:
            return "brain.head.profile"
        case .ready:
            return "checkmark.seal"
        case .unavailable:
            return "exclamationmark.triangle"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: iconName)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(statusColor)
                    .frame(width: 34, height: 34)
                    .background(statusColor.opacity(0.14), in: Circle())

                VStack(alignment: .leading, spacing: 5) {
                    Text("Book Brain")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(BookPalette.ink.opacity(0.52))
                    Text(report.title)
                        .font(.headline)
                        .foregroundStyle(BookPalette.ink)
                }

                Spacer(minLength: 12)

                Button {
                    onRefresh()
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.body.weight(.bold))
                        .frame(width: 34, height: 34)
                }
                .buttonStyle(.bookPress())
                .foregroundStyle(BookPalette.teal)
                .accessibilityLabel("Ask whether the local brain is awake")
            }

            Text(report.detail)
                .font(.callout)
                .foregroundStyle(BookPalette.ink.opacity(0.70))
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: 4) {
                Label(mlxRuntimeLinked ? "the model shelf is reachable" : "the model shelf is missing", systemImage: "cpu")
                Label("this device: \(report.deviceSummary)", systemImage: "lock.shield")
                Label("the Book chose: \(report.preferredModelID)", systemImage: "sparkles")
                Label("small fallback: \(report.fallbackModelID)", systemImage: "arrow.triangle.2.circlepath")
                Link(destination: URL(string: report.preferredModelSource) ?? URL(string: "https://huggingface.co/mlx-community")!) {
                    Label("model source", systemImage: "link")
                }
            }
            .font(.caption)
            .foregroundStyle(BookPalette.ink.opacity(0.58))
            .lineLimit(2)
            .minimumScaleFactor(0.82)

            if report.state == .missing {
                Button {
                    onInstall()
                } label: {
                    Label(isInstalling ? "I'm fetching my brain..." : "Fetch the local brain", systemImage: "arrow.down.circle")
                        .font(.subheadline.weight(.bold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                // Teal, the card's own progress colour, rather than system blue.
                .tint(BookPalette.teal)
                .disabled(isInstalling || !mlxRuntimeLinked)
            }

            if isInstalling {
                VStack(alignment: .leading, spacing: 6) {
                    if let installProgress {
                        ProgressView(value: installProgress)
                            .tint(BookPalette.teal)
                        Text("\(Int(installProgress * 100))%")
                            .font(.caption.monospacedDigit().weight(.semibold))
                            .foregroundStyle(BookPalette.teal)
                    } else {
                        ProgressView()
                            .tint(BookPalette.teal)
                        Text("Opening the model shelf")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(BookPalette.teal)
                    }
                }
            }

            if !installMessage.isEmpty {
                Text(installMessage)
                    .font(.caption)
                    .foregroundStyle(BookPalette.ink.opacity(0.64))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .parchmentSurface(accent: statusColor, isActive: report.state == .ready)
    }
}

struct FaeGiftCard: View {
    let gift: FaeGift
    let now: Date
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isReadingLoosePage = false
    @State private var loosePageSalt = 0
    @State private var arrived = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label(gift.name, systemImage: "gift")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(BookPalette.lampGold)
                Spacer()
                Text(gift.isActive ? gift.effect.title : "Resting")
                    .font(.caption2.weight(.bold))
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background((gift.isActive ? BookPalette.teal : BookPalette.ink).opacity(0.14), in: Capsule())
                    .foregroundStyle(gift.isActive ? BookPalette.teal : BookPalette.ink.opacity(0.5))
            }
            Text(gift.effect.effectLine)
                .font(.caption)
                .foregroundStyle(BookPalette.ink.opacity(0.65))
                .fixedSize(horizontal: false, vertical: true)

            if gift.effect == .loosePage, gift.isActive {
                Button {
                    loosePageSalt += 1
                    isReadingLoosePage.toggle()
                } label: {
                    Label(isReadingLoosePage ? "Turn the page" : "Read the loose page", systemImage: "book.pages")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.bookPress())
                .foregroundStyle(BookPalette.teal)
                if isReadingLoosePage {
                    Text(loosePageText)
                        .font(.system(.callout, design: .serif))
                        .foregroundStyle(BookPalette.ink.opacity(0.85))
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(10)
                        .background(BookPalette.page.opacity(0.7), in: RoundedRectangle(cornerRadius: 6))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(BookPalette.page.opacity(0.6), in: RoundedRectangle(cornerRadius: 8))
        .overlay { RoundedRectangle(cornerRadius: 8).stroke(BookPalette.ink.opacity(0.12), lineWidth: 1) }
        .scaleEffect(arrived || reduceMotion ? 1 : 0.86)
        .opacity(arrived || reduceMotion ? 1 : 0)
        .onAppear {
            guard !arrived else { return }
            if gift.isActive { BookFeedback.faeArrival(kind: gift.name) }
            withAnimation(reduceMotion ? .linear(duration: 0.01) : .spring(response: 0.45, dampingFraction: 0.58)) {
                arrived = true
            }
        }
    }

    private var loosePageText: String {
        // Local salt lets "turn the page" reveal a different fragment immediately.
        LoosePageReader.fragments.isEmpty
            ? ""
            : LoosePageReader.fragments[abs("\(gift.id)-\(loosePageSalt)".stableHash) % LoosePageReader.fragments.count]
    }
}

// MARK: - The Pact Map (the Talismans' territory war)

struct PactMapSheet: View {
    let pactWar: PactWarState
    let boundTalismanID: String?
    var onPressClaim: (String) -> Void = { _ in }   // territoryID
    var pendingVerdict: SurfacePage? = nil
    var onRuleVerdict: (_ winnerTalismanID: String, _ loserTalismanID: String) -> Void = { _, _ in }
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pressedTerritoryID: String?

    private var boundChapterName: String? {
        boundTalismanID.flatMap { AcademyChapterRegistry.chapter(forTalismanID: $0)?.name }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if let boundChapterName {
                        Text("You are Bound to \(boundChapterName). Its Talisman recognizes your seal when you leave it in a place.")
                            .font(.footnote)
                            .foregroundStyle(BookPalette.ink.opacity(0.6))
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        Text("You aren't yet Bound to a Chapter. The Talismans fight over your margins regardless.")
                            .font(.footnote.italic())
                            .foregroundStyle(BookPalette.ink.opacity(0.6))
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if let pendingVerdict {
                        sectionTitle("Awaiting Your Ruling")
                        Text("Two Talismans read one of your real days differently. I wasn't there. You were.")
                            .font(.footnote)
                            .foregroundStyle(BookPalette.ink.opacity(0.6))
                            .fixedSize(horizontal: false, vertical: true)
                        PactVerdictOptions(surface: pendingVerdict, onRule: onRuleVerdict)
                    }

                    frontSection("My Shelves", territories: PactTerritoryRegistry.shelves)
                    frontSection("The Real-World Doors", territories: PactTerritoryRegistry.integrations)

                    if !pactWar.log.isEmpty {
                        sectionTitle("Recent News")
                        ForEach(pactWar.log.prefix(3)) { record in
                            Text("• \(record.line)")
                                .font(.caption)
                                .foregroundStyle(BookPalette.ink.opacity(0.6))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
                .padding(20)
            }
            .background(BookPalette.page.ignoresSafeArea())
            .navigationTitle("The Pact Map")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }

    private func frontSection(_ title: String, territories: [PactTerritory]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle(title)
            ForEach(territories) { territory in
                territoryCard(territory)
            }
        }
    }

    private func territoryCard(_ territory: PactTerritory) -> some View {
        let controller = pactWar.controller(of: territory.id)
        let controllerChapter = controller.flatMap { AcademyChapterRegistry.chapter(forTalismanID: $0) }
        let tier = pactWar.tier(of: territory.id)
        let isPressing = pressedTerritoryID == territory.id
        return VStack(alignment: .leading, spacing: 8) {
            Text(territory.name)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(BookPalette.ink)
            Text(territory.blurb)
                .font(.caption)
                .foregroundStyle(BookPalette.ink.opacity(0.6))
                .fixedSize(horizontal: false, vertical: true)
            if let controllerChapter {
                HStack(spacing: 8) {
                    CharacterPortraitView(name: controllerChapter.talismanName, size: 30)
                    Text("Held by \(controllerChapter.talismanName)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(BookPalette.teal)
                }
                Text(BookMechanicPresentation.pactPresence(
                    territory: territory,
                    chapter: controllerChapter,
                    tier: tier
                ))
                    .font(.caption)
                    .foregroundStyle(BookPalette.ink.opacity(0.62))
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text(BookMechanicPresentation.pactPresence(
                    territory: territory,
                    chapter: nil,
                    tier: tier
                ))
                    .font(.caption.italic())
                    .foregroundStyle(BookPalette.ink.opacity(0.56))
            }
            if boundTalismanID != nil {
                Button {
                    pressClaim(territory.id)
                } label: {
                    Label(isPressing ? "The seal is taking…" : "Leave your seal here", systemImage: isPressing ? "seal.fill" : "hand.point.up.left")
                        .font(.caption.weight(.bold))
                }
                .buttonStyle(.bookPress())
                .foregroundStyle(BookPalette.teal)
                .padding(.top, 2)
                .disabled(isPressing)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(BookPalette.page.opacity(0.6), in: RoundedRectangle(cornerRadius: 8))
        .overlay { RoundedRectangle(cornerRadius: 8).stroke(isPressing ? BookPalette.lampGold.opacity(0.7) : BookPalette.ink.opacity(0.12), lineWidth: isPressing ? 1.6 : 1) }
        .overlay(alignment: .topTrailing) {
            if isPressing {
                Image(systemName: "sparkles")
                    .foregroundStyle(BookPalette.lampGold)
                    .padding(10)
                    .transition(.scale.combined(with: .opacity))
                    .accessibilityHidden(true)
            }
        }
        .scaleEffect(isPressing && !reduceMotion ? 1.012 : 1)
        .animation(reduceMotion ? nil : .spring(response: 0.34, dampingFraction: 0.72), value: isPressing)
    }

    private func pressClaim(_ territoryID: String) {
        guard pressedTerritoryID == nil else { return }
        withAnimation(reduceMotion ? .easeOut(duration: 0.12) : .spring(response: 0.28, dampingFraction: 0.68)) {
            pressedTerritoryID = territoryID
        }
        let finish = {
            onPressClaim(territoryID)
            withAnimation(.easeOut(duration: 0.18)) {
                pressedTerritoryID = nil
            }
        }
        if reduceMotion {
            finish()
        } else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.24, execute: finish)
        }
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.caption.weight(.bold))
            .foregroundStyle(BookPalette.ink.opacity(0.5))
    }

}

// MARK: - The People of the Book (the flyleaf)

/// The reader's register of real people. The Book witnesses by default; from
/// here the reader can add who someone is, wake or rest a thread, introduce
/// someone the Book has not suggested, or write a person into the story
/// (which mints a linked Cast member). The crossing is always the reader's.
struct PeopleOfTheBookSheet: View {
    let ledger: PeopleLedger
    let castMemberIDs: Set<String>
    var days: [BookDay] = []
    var now: Date = Date()
    var onWriteIntoStory: (String) -> Void = { _ in }        // slug
    var onUpdateWords: (String, String) -> Void = { _, _ in } // slug, words
    var onUpdateRelationship: (String, PersonRelationshipProfile) -> Void = { _, _ in }
    var onRest: (String) -> Void = { _ in }                   // slug
    var onWake: (String) -> Void = { _ in }                   // slug
    var onIntroduce: (String, String, String?, ReaderBirthday?) -> Void = { _, _, _, _ in } // name, words, contact id, birthday
    var onWakeDeclinedName: (String) -> Void = { _ in }       // slug

    @Environment(\.dismiss) private var dismiss
    @State private var introduceName = ""
    @State private var introduceWords = ""
    @State private var introduceContactIdentifier: String?
    @State private var introduceBirthday: ReaderBirthday?
    @State private var isContactPickerPresented = false
    @State private var editingSlug: String?
    @State private var editingWords = ""
    @State private var editingRoles = ""
    @State private var editingSettings = Set<PersonRelationshipSetting>()
    @State private var editingChannels = Set<PersonContactChannel>()
    @State private var editingInterests = ""
    @State private var editingRituals = ""
    @State private var editingBoundaries = ""
    @State private var editingSeason = ""
    @State private var editingInvitationPermission: PersonInvitationPermission = .playful
    @State private var isCompanyVolumePresented = false

    private var activeThreads: [PersonThread] {
        ledger.threads.filter { !$0.resting }.sorted { $0.name < $1.name }
    }
    private var restingThreads: [PersonThread] {
        ledger.threads.filter { $0.resting }.sorted { $0.name < $1.name }
    }
    private func isInStory(_ thread: PersonThread) -> Bool {
        if let id = thread.castMemberID { return castMemberIDs.contains(id) }
        return false
    }

    private var companyVolume: CompanyYouKeptVolume {
        PeopleOfTheBook.companyYouKept(ledger: ledger, days: days, now: now)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("These are the real people who keep arriving in your pages. By default I only witness them: I keep what you wrote, and never put words in their mouths. Where the real ends and the story begins is yours to draw.")
                        .font(.system(.callout, design: .serif))
                        .foregroundStyle(BookPalette.ink.opacity(0.72))
                        .fixedSize(horizontal: false, vertical: true)

                    introduceCard

                    if !companyVolume.chapters.isEmpty {
                        companyVolumeCard
                    }

                    if !activeThreads.isEmpty {
                        sectionTitle("In Your Book")
                        ForEach(activeThreads) { threadCard($0) }
                    }

                    if !restingThreads.isEmpty {
                        sectionTitle("Resting")
                        ForEach(restingThreads) { restingCard($0) }
                    }

                    if !ledger.restingNames.isEmpty {
                        sectionTitle("Names You Set Aside")
                        Text("Names I once asked about and you let rest. I won't suggest them again unless you wake them.")
                            .font(.caption)
                            .foregroundStyle(BookPalette.ink.opacity(0.6))
                            .fixedSize(horizontal: false, vertical: true)
                        ForEach(ledger.restingNames.sorted(), id: \.self) { slug in
                            declinedRow(slug)
                        }
                    }

                    if ledger.threads.isEmpty && ledger.restingNames.isEmpty {
                        Text("No one yet. As a name recurs in your own pages, I'll ask about it here, or you can introduce someone above.")
                            .font(.footnote.italic())
                            .foregroundStyle(BookPalette.ink.opacity(0.55))
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 4)
                    }
                }
                .padding(20)
            }
            .background(BookPalette.page.ignoresSafeArea())
            .navigationTitle("The People of the Book")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .sheet(isPresented: $isCompanyVolumePresented) {
                CompanyYouKeptSheet(ledger: ledger, days: days, now: now)
            }
            #if os(iOS) && canImport(Contacts) && canImport(ContactsUI)
            .sheet(isPresented: $isContactPickerPresented) {
                PeopleContactPicker { name, identifier, birthday in
                    introduceName = name
                    introduceContactIdentifier = identifier
                    introduceBirthday = birthday
                    isContactPickerPresented = false
                } onCancel: {
                    isContactPickerPresented = false
                }
            }
            #endif
        }
    }

    private var companyVolumeCard: some View {
        Button {
            BookFeedback.play(.select)
            isCompanyVolumePresented = true
        } label: {
            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    Label("The Company You Kept", systemImage: "books.vertical.fill")
                        .font(.headline)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                }
                Text("A living volume of \(companyVolume.chapters.count) people and \(companyVolume.entryCount) attributed crossings, never a ranking, never a guessed intimacy.")
                    .font(.system(.caption, design: .serif))
                    .fixedSize(horizontal: false, vertical: true)
                if companyVolume.readerWrittenCount > 0 {
                    Text("\(companyVolume.readerWrittenCount) are in your own hand.")
                        .font(.caption2.weight(.bold))
                        .opacity(0.7)
                }
            }
            .foregroundStyle(BookPalette.nightText)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(15)
            .background(BookPalette.nightPanel, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(BookPalette.lampGold.opacity(0.35), lineWidth: 1)
            }
        }
        .buttonStyle(.bookPress())
    }

    private var introduceCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionTitle("Introduce Someone")
            TextField("Their name", text: $introduceName)
                .textFieldStyle(.roundedBorder)
            #if os(iOS) && canImport(Contacts) && canImport(ContactsUI)
            Button {
                isContactPickerPresented = true
            } label: {
                Label(
                    introduceContactIdentifier == nil ? "Choose one person from Contacts" : "Chosen from Contacts",
                    systemImage: introduceContactIdentifier == nil ? "person.crop.circle.badge.plus" : "checkmark.circle.fill"
                )
                .font(.caption.weight(.semibold))
                .foregroundStyle(BookPalette.teal)
            }
            .buttonStyle(.bookPress())
            #endif
            TextField("Who are they, to you? (optional)", text: $introduceWords, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(1...3)
            Button {
                let name = introduceName.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !name.isEmpty else { return }
                BookFeedback.play(.select)
                onIntroduce(name, introduceWords, introduceContactIdentifier, introduceBirthday)
                introduceName = ""
                introduceWords = ""
                introduceContactIdentifier = nil
                introduceBirthday = nil
            } label: {
                Text("Add to the Book")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(introduceName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? BookPalette.ink.opacity(0.35) : BookPalette.teal)
            }
            .buttonStyle(.bookPress())
            .disabled(introduceName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding(14)
        .background(BookPalette.paper.opacity(0.5), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(BookPalette.parchmentEdge.opacity(0.2), lineWidth: 1)
        }
    }

    private func threadCard(_ thread: PersonThread) -> some View {
        let inStory = isInStory(thread)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: inStory ? "theatermasks.fill" : "person.fill")
                    .font(.subheadline)
                    .foregroundStyle(inStory ? BookPalette.violet : BookPalette.teal)
                Text(thread.name)
                    .font(.headline)
                    .foregroundStyle(BookPalette.ink)
                Spacer()
                statusPill(inStory ? "In the story" : "Kept", tint: inStory ? BookPalette.violet : BookPalette.teal)
            }

            if !thread.readerWords.isEmpty {
                Text(thread.readerWords)
                    .font(.system(.subheadline, design: .serif))
                    .foregroundStyle(BookPalette.ink.opacity(0.78))
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let profile = thread.relationship, !profile.isEmpty {
                Label(relationshipSummary(profile), systemImage: "point.3.connected.trianglepath.dotted")
                    .font(.caption)
                    .foregroundStyle(BookPalette.teal.opacity(0.82))
                    .fixedSize(horizontal: false, vertical: true)
            }

            Text(historyLine(thread))
                .font(.caption)
                .foregroundStyle(BookPalette.ink.opacity(0.55))
                .fixedSize(horizontal: false, vertical: true)

            if editingSlug == slug(thread) {
                relationshipEditor(thread)
            } else {
                HStack(spacing: 14) {
                    if !inStory {
                        cardAction("Write into the story", "theatermasks") {
                            onWriteIntoStory(slug(thread))
                        }
                    }
                    cardAction(thread.relationship == nil ? "Teach me" : "Edit relationship", "point.3.connected.trianglepath.dotted") {
                        beginEditing(thread)
                    }
                    cardAction("Let rest", "moon.zzz") {
                        onRest(slug(thread))
                    }
                }
                .padding(.top, 2)
            }
        }
        .padding(14)
        .background(BookPalette.paper.opacity(0.4), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke((inStory ? BookPalette.violet : BookPalette.parchmentEdge).opacity(0.2), lineWidth: 1)
        }
    }

    private func relationshipEditor(_ thread: PersonThread) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("WHO ARE THEY, TO YOU?")
                .font(.caption2.weight(.bold))
                .foregroundStyle(BookPalette.ink.opacity(0.52))
            TextField("Your own line about them", text: $editingWords, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(1...4)

            TextField("Roles: partner, sister, friend, coworker…", text: $editingRoles, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(1...2)

            relationshipChoiceTitle("Where this relationship lives")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 108), spacing: 7)], alignment: .leading, spacing: 7) {
                ForEach(PersonRelationshipSetting.allCases, id: \.rawValue) { setting in
                    relationshipChip(setting.label, selected: editingSettings.contains(setting)) {
                        toggle(setting, in: &editingSettings)
                    }
                }
            }

            relationshipChoiceTitle("How you usually meet")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 108), spacing: 7)], alignment: .leading, spacing: 7) {
                ForEach(PersonContactChannel.allCases, id: \.rawValue) { channel in
                    relationshipChip(channel.label, selected: editingChannels.contains(channel)) {
                        toggle(channel, in: &editingChannels)
                    }
                }
            }

            TextField("Things you share. AI, old movies, gardening…", text: $editingInterests, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(1...3)
            TextField("Ordinary rituals: morning coffee, Tuesday texts…", text: $editingRituals, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(1...3)
            TextField("Boundaries I must respect", text: $editingBoundaries, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(1...3)
            TextField("What season is this relationship in?", text: $editingSeason, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(1...2)

            Picker("Favors from the Book", selection: $editingInvitationPermission) {
                ForEach(PersonInvitationPermission.allCases, id: \.rawValue) { permission in
                    Text(permission.label).tag(permission)
                }
            }
            .pickerStyle(.segmented)

            if thread.relationship?.contactIdentifier != nil {
                Label("Linked to a contact you chose", systemImage: "person.crop.circle.badge.checkmark")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(BookPalette.ink.opacity(0.52))
            }

            HStack(spacing: 14) {
                Button("Save what is true") {
                    onUpdateWords(slug(thread), editingWords)
                    onUpdateRelationship(slug(thread), editedProfile(for: thread))
                    editingSlug = nil
                }
                .font(.caption.weight(.bold))
                .foregroundStyle(BookPalette.teal)
                Button("Cancel") { editingSlug = nil }
                    .font(.caption)
                    .foregroundStyle(BookPalette.ink.opacity(0.5))
            }
        }
        .padding(.top, 4)
    }

    private func relationshipChoiceTitle(_ title: String) -> some View {
        Text(title.uppercased())
            .font(.caption2.weight(.bold))
            .foregroundStyle(BookPalette.ink.opacity(0.52))
    }

    private func relationshipChip(_ label: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(selected ? BookPalette.page : BookPalette.ink.opacity(0.72))
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 7)
                .padding(.vertical, 6)
                .background(selected ? BookPalette.teal : BookPalette.paper.opacity(0.7), in: Capsule())
                .overlay { Capsule().stroke(BookPalette.teal.opacity(selected ? 0 : 0.24), lineWidth: 1) }
        }
        .buttonStyle(.plain)
    }

    private func beginEditing(_ thread: PersonThread) {
        let profile = thread.relationship ?? PersonRelationshipProfile()
        editingWords = thread.readerWords
        editingRoles = profile.roles.joined(separator: ", ")
        editingSettings = Set(profile.settings)
        editingChannels = Set(profile.channels)
        editingInterests = profile.sharedInterests.joined(separator: ", ")
        editingRituals = profile.ordinaryRituals.joined(separator: ", ")
        editingBoundaries = profile.boundaries.joined(separator: ", ")
        editingSeason = profile.season
        editingInvitationPermission = profile.invitationPermission
        editingSlug = slug(thread)
    }

    private func editedProfile(for thread: PersonThread) -> PersonRelationshipProfile {
        PersonRelationshipProfile(
            roles: splitList(editingRoles),
            settings: PersonRelationshipSetting.allCases.filter(editingSettings.contains),
            channels: PersonContactChannel.allCases.filter(editingChannels.contains),
            sharedInterests: splitList(editingInterests),
            ordinaryRituals: splitList(editingRituals),
            boundaries: splitList(editingBoundaries),
            season: editingSeason,
            invitationPermission: editingInvitationPermission,
            contactIdentifier: thread.relationship?.contactIdentifier,
            birthday: thread.relationship?.birthday,
            evidence: thread.relationship?.evidence ?? []
        )
    }

    private func relationshipSummary(_ profile: PersonRelationshipProfile) -> String {
        var pieces = profile.roles
        pieces.append(contentsOf: profile.settings.map(\.label))
        pieces.append(contentsOf: profile.channels.map(\.label))
        if !profile.sharedInterests.isEmpty {
            pieces.append("Shares \(profile.sharedInterests.joined(separator: ", "))")
        }
        if !profile.ordinaryRituals.isEmpty {
            pieces.append("Returns through \(profile.ordinaryRituals.joined(separator: ", "))")
        }
        if !profile.season.isEmpty { pieces.append(profile.season) }
        return pieces.joined(separator: " · ")
    }

    private func splitList(_ text: String) -> [String] {
        text.components(separatedBy: CharacterSet(charactersIn: ",;\n"))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    private func toggle<T: Hashable>(_ value: T, in set: inout Set<T>) {
        if set.contains(value) { set.remove(value) } else { set.insert(value) }
    }

    private func restingCard(_ thread: PersonThread) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "moon.zzz.fill")
                .font(.subheadline)
                .foregroundStyle(BookPalette.ink.opacity(0.4))
            VStack(alignment: .leading, spacing: 2) {
                Text(thread.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(BookPalette.ink.opacity(0.7))
                if !thread.readerWords.isEmpty {
                    Text(thread.readerWords)
                        .font(.caption)
                        .foregroundStyle(BookPalette.ink.opacity(0.5))
                        .lineLimit(1)
                }
            }
            Spacer()
            cardAction("Wake", "sun.max") { onWake(slug(thread)) }
        }
        .padding(12)
        .background(BookPalette.paper.opacity(0.25), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
    }

    private func declinedRow(_ slug: String) -> some View {
        HStack {
            Text(slug.replacingOccurrences(of: "-", with: " ").capitalized)
                .font(.subheadline)
                .foregroundStyle(BookPalette.ink.opacity(0.6))
            Spacer()
            cardAction("Let it back", "arrow.uturn.backward") { onWakeDeclinedName(slug) }
        }
        .padding(.vertical, 4)
    }

    private func statusPill(_ text: String, tint: Color) -> some View {
        Text(text)
            .font(.caption2.weight(.bold))
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(tint.opacity(0.14), in: Capsule())
            .foregroundStyle(tint)
    }

    private func cardAction(_ title: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button {
            BookFeedback.play(.select)
            action()
        } label: {
            HStack(spacing: 4) {
                Image(systemName: symbol).font(.caption2.weight(.bold))
                Text(title).font(.caption.weight(.semibold))
            }
            .foregroundStyle(BookPalette.teal)
        }
        .buttonStyle(.bookPress())
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.caption.weight(.bold))
            .foregroundStyle(BookPalette.ink.opacity(0.5))
            .padding(.top, 4)
    }

    private func slug(_ thread: PersonThread) -> String {
        String(thread.id.dropFirst("person:".count))
    }

    private func historyLine(_ thread: PersonThread) -> String {
        let month = monthName(fromDayID: thread.firstMentionDay)
        let count = thread.mentionPageCount
        if count <= 0 {
            return "You introduced them yourself."
        }
        let pages = count == 1 ? "1 page" : "\(count) pages"
        return "\(pages) in your own hand, since \(month)."
    }

    private func monthName(fromDayID dayID: String) -> String {
        let parser = DateFormatter()
        parser.calendar = Calendar.current
        parser.dateFormat = "yyyy-MM-dd"
        guard let date = parser.date(from: dayID) else { return "earlier" }
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM"
        return formatter.string(from: date)
    }
}

/// The long-horizon relational binding. It deliberately reads like a book,
/// not a contact dashboard: chapters are people, entries are attributed
/// crossings, and public finds retain their source door.
private struct CompanyYouKeptSheet: View {
    let ledger: PeopleLedger
    let days: [BookDay]
    var now: Date = Date()

    @Environment(\.dismiss) private var dismiss
    @State private var selectedYear: Int?

    private var availableYears: [Int] {
        Array(Set(days.flatMap(\.pages).map { Calendar.current.component(.year, from: $0.createdAt) })).sorted(by: >)
    }

    private var volume: CompanyYouKeptVolume {
        let scope = selectedYear.map(CompanyYouKeptVolume.Scope.year) ?? .lifetime
        return PeopleOfTheBook.companyYouKept(ledger: ledger, days: days, scope: scope, now: now)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(volume.title)
                            .font(.system(.largeTitle, design: .serif, weight: .bold))
                            .foregroundStyle(BookPalette.nightText)
                        Text(volume.subtitle)
                            .font(.system(.headline, design: .serif).italic())
                            .foregroundStyle(BookPalette.lampGold)
                        Text(volume.foreword)
                            .font(.system(.body, design: .serif))
                            .foregroundStyle(BookPalette.nightText.opacity(0.86))
                            .lineSpacing(4)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    if !availableYears.isEmpty {
                        Picker("Binding", selection: $selectedYear) {
                            Text("All years").tag(Int?.none)
                            ForEach(availableYears, id: \.self) { year in
                                Text(String(year)).tag(Optional(year))
                            }
                        }
                        .pickerStyle(.segmented)
                    }

                    if volume.chapters.isEmpty {
                        Text("This year's signatures are still blank. I won't pad them with guesses.")
                            .font(.system(.callout, design: .serif).italic())
                            .foregroundStyle(BookPalette.nightText.opacity(0.7))
                    } else {
                        ForEach(volume.chapters) { chapter in
                            companyChapter(chapter)
                        }
                    }

                    Text(volume.closing)
                        .font(.system(.title3, design: .serif, weight: .semibold))
                        .foregroundStyle(BookPalette.nightText)
                        .lineSpacing(4)
                        .padding(.vertical, 8)

                    ShareLink(item: volume.shareText) {
                        Label("Carry out a copy", systemImage: "square.and.arrow.up")
                            .font(.subheadline.weight(.bold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .foregroundStyle(BookPalette.ink)
                            .background(BookPalette.lampGold, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                    }
                }
                .padding(20)
            }
            .background(BookPalette.nightPanel.ignoresSafeArea())
            .navigationTitle("Relational Volume")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(BookPalette.lampGold)
                }
            }
        }
    }

    private func companyChapter(_ chapter: CompanyYouKeptVolume.Chapter) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(chapter.name)
                .font(.system(.title, design: .serif, weight: .bold))
                .foregroundStyle(BookPalette.lampGold)
            if !chapter.readerWords.isEmpty {
                Text(chapter.readerWords)
                    .font(.system(.body, design: .serif).italic())
                    .foregroundStyle(BookPalette.nightText.opacity(0.9))
            }
            let context = chapter.roles + chapter.sharedInterests.map { "shared: \($0)" } + chapter.ordinaryRituals
            if !context.isEmpty {
                Text(context.joined(separator: " · "))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(BookPalette.teal)
            }
            if chapter.entries.isEmpty {
                Text("Their thread exists. This binding is waiting for lived pages.")
                    .font(.caption.italic())
                    .foregroundStyle(BookPalette.nightText.opacity(0.62))
            } else {
                ForEach(chapter.entries.suffix(10)) { entry in
                    companyEntry(entry)
                }
            }
        }
        .padding(15)
        .background(BookPalette.ink.opacity(0.24), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(BookPalette.lampGold.opacity(0.2), lineWidth: 1)
        }
    }

    private func companyEntry(_ entry: CompanyYouKeptVolume.Entry) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .firstTextBaseline) {
                Text(entry.authority.label.uppercased())
                    .font(.caption2.weight(.black))
                    .tracking(0.6)
                    .foregroundStyle(entry.authority == .bookOffer ? BookPalette.violet : BookPalette.teal)
                Spacer()
                Text(entry.date.formatted(date: .abbreviated, time: .omitted))
                    .font(.caption2)
                    .foregroundStyle(BookPalette.nightText.opacity(0.5))
            }
            Text(entry.title)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(BookPalette.nightText)
            Text(entry.text)
                .font(.system(.callout, design: .serif))
                .foregroundStyle(BookPalette.nightText.opacity(0.82))
                .fixedSize(horizontal: false, vertical: true)
            if let reference = entry.externalReference,
               let url = URL(string: reference.url) {
                Link(destination: url) {
                    Label("\(reference.sourceName): open source", systemImage: "arrow.up.right.square")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(BookPalette.lampGold)
                }
            }
        }
        .padding(.vertical, 5)
    }
}

#if os(iOS) && canImport(Contacts) && canImport(ContactsUI)
/// A deliberately narrow Contacts door. `CNContactPickerViewController` gives
/// the app only the person's final selection and does not require broad address
/// book permission; the Book stores the chosen local identifier as a bridge.
private struct PeopleContactPicker: UIViewControllerRepresentable {
    var onSelect: (String, String, ReaderBirthday?) -> Void
    var onCancel: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeUIViewController(context: Context) -> CNContactPickerViewController {
        let picker = CNContactPickerViewController()
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: CNContactPickerViewController, context: Context) {}

    final class Coordinator: NSObject, CNContactPickerDelegate {
        let parent: PeopleContactPicker
        init(parent: PeopleContactPicker) { self.parent = parent }

        func contactPicker(_ picker: CNContactPickerViewController, didSelect contact: CNContact) {
            let formatted = CNContactFormatter.string(from: contact, style: .fullName)?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let fallback = [contact.givenName, contact.familyName]
                .filter { !$0.isEmpty }
                .joined(separator: " ")
            let name = formatted?.nonEmpty ?? fallback
            guard !name.isEmpty else { parent.onCancel(); return }
            // The picker hands over the one contact the reader chose, so the
            // birthday comes with it. Month and day only; the year is dropped.
            var birthday: ReaderBirthday?
            if let parts = contact.birthday, let month = parts.month, let day = parts.day {
                let candidate = ReaderBirthday(month: month, day: day)
                birthday = candidate.isRealDate() ? candidate : nil
            }
            parent.onSelect(name, contact.identifier, birthday)
        }

        func contactPickerDidCancel(_ picker: CNContactPickerViewController) {
            parent.onCancel()
        }
    }
}
#endif

/// The reader rules a contested reading: two Talismans read one real kept page
/// through opposite philosophies, and the reader decides which is true. Presented
/// from the daily feed; the winner gains the territory that governs the page.
struct PactVerdictSheet: View {
    let surface: SurfacePage
    var onRule: (_ winnerTalismanID: String, _ loserTalismanID: String) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("Two Talismans stopped on the same page of your life and can't agree on what it was. I won't settle it. You were there: rule for the reading that's true.")
                        .font(.system(.callout, design: .serif))
                        .foregroundStyle(BookPalette.ink.opacity(0.72))
                        .fixedSize(horizontal: false, vertical: true)

                    PactVerdictOptions(surface: surface) { winner, loser in
                        onRule(winner, loser)
                        dismiss()
                    }
                }
                .padding(20)
            }
            .background(BookPalette.page.ignoresSafeArea())
            .navigationTitle("The Pact War Report")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Not now") { dismiss() } }
            }
        }
    }
}

/// The two ruling rows, shared by the verdict sheet and the Pact Map's pending
/// section. Reads the talismans, readings, and territory from the surface payload.
struct PactVerdictOptions: View {
    let surface: SurfacePage
    var onRule: (_ winnerTalismanID: String, _ loserTalismanID: String) -> Void

    var body: some View {
        let meta = surface.payload.metadata
        let talismanA = meta["talismanA"] ?? ""
        let talismanB = meta["talismanB"] ?? ""
        let territoryName = meta["territoryName"] ?? "this shelf"
        VStack(spacing: 12) {
            option(name: meta["talismanAName"] ?? "A Talisman",
                   reading: meta["readingA"] ?? "",
                   territoryName: territoryName) { onRule(talismanA, talismanB) }
            option(name: meta["talismanBName"] ?? "A Talisman",
                   reading: meta["readingB"] ?? "",
                   territoryName: territoryName) { onRule(talismanB, talismanA) }
        }
    }

    @ViewBuilder
    private func option(name: String, reading: String, territoryName: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                Text(name)
                    .font(.headline)
                    .foregroundStyle(BookPalette.ink)
                Text(reading)
                    .font(.system(.body, design: .serif))
                    .foregroundStyle(BookPalette.ink.opacity(0.86))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Rule for this reading: \(territoryName) shifts toward it")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(BookPalette.teal)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(BookPalette.page.opacity(0.6), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(BookPalette.ink.opacity(0.16), lineWidth: 1)
            }
        }
        .buttonStyle(.bookPress(playsHaptic: false))
        .bookCardHover()
    }
}

/// A Talisman has sent the reader into the real day; the reader pays the errand
/// with a genuine field report. The talisman gains Control Belief on its territory.
struct PactErrandSheet: View {
    let surface: SurfacePage
    var onDeliver: (_ report: String) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let meta = surface.payload.metadata
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(meta["openingLine"] ?? "A Talisman sets a task.")
                        .font(.system(.callout, design: .serif))
                        .foregroundStyle(BookPalette.ink.opacity(0.72))
                        .fixedSize(horizontal: false, vertical: true)

                    Text("THE ERRAND")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(BookPalette.ink.opacity(0.5))
                    Text(meta["terms"] ?? "")
                        .font(.system(.body, design: .serif))
                        .foregroundStyle(BookPalette.ink)
                        .fixedSize(horizontal: false, vertical: true)

                    PactErrandReportForm(surface: surface) { report in
                        onDeliver(report)
                        dismiss()
                    }
                }
                .padding(20)
            }
            .background(BookPalette.page.ignoresSafeArea())
            .navigationTitle("A Talisman's Errand")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Not now") { dismiss() } }
            }
        }
    }
}


/// The report field, validation and delivery action belong to both surfaces.
struct PactErrandReportForm: View {
    let surface: SurfacePage
    var onDeliver: (String) -> Void
    @FolioPageState("pactErrandReport") private var report = ""

    private var trimmed: String { report.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        let meta = surface.payload.metadata
        FolioControlStack(alignment: .leading, spacing: 16) {
            Text("YOUR FIELD REPORT")
                .font(.caption.weight(.bold))
                .foregroundStyle(BookPalette.ink.opacity(0.5))
            TextField("What you actually did, saw, or heard…", text: $report, axis: .vertical)
                .lineLimit(3...8)
                .font(.system(.body, design: .serif))
                .padding(12)
                .background(BookPalette.page.opacity(0.6), in: RoundedRectangle(cornerRadius: 10))
                .overlay {
                    RoundedRectangle(cornerRadius: 10).stroke(BookPalette.ink.opacity(0.16), lineWidth: 1)
                }

            Button {
                onDeliver(trimmed)
            } label: {
                Text("Deliver: \(meta["talismanName"] ?? "the Talisman") gains \(meta["territoryName"] ?? "ground")")
                    .font(.subheadline.weight(.bold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            }
            .buttonStyle(.borderedProminent)
            .folioControlUnbroken()
            .tint(BookPalette.teal)
            .disabled(trimmed.count < 3)
        }
    }
}

// MARK: - Shelf download

/// A small paper card that drops in at the top of the Book while a month's
/// pages download, and says in the Book's voice what it's fetching. It never
/// takes touches, and it appears only for downloads that really happen.
struct ShelfFetchOverlay: View {
    /// True while onboarding is on screen: the fetch carries on unseen.
    var isSuppressed = false
    @ObservedObject private var model = MonthlyShelfFetchModel.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack {
            if !isSuppressed, model.phase != .idle, let progress = model.progress {
                ShelfFetchCard(phase: model.phase, progress: progress, line: model.line)
                    .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: model.phase)
        .allowsHitTesting(false)
    }
}

private struct ShelfFetchCard: View {
    let phase: MonthlyShelfFetchModel.Phase
    let progress: MonthlyIssueInstallProgress
    let line: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var symbol: String {
        switch phase {
        case .done: return "checkmark.circle.fill"
        case .failed: return "exclamationmark.circle"
        default: return "arrow.down.circle"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: symbol)
                    .font(.headline)
                    .foregroundStyle(BookPalette.teal)
                    .symbolEffect(.pulse, options: .speed(0.6), isActive: phase == .fetching && !reduceMotion)
                Text(ShelfFetchNarration.headline)
                    .font(.system(.subheadline, design: .serif).weight(.bold))
                    .foregroundStyle(BookPalette.ink)
            }
            Text(line)
                .font(.system(.footnote, design: .serif))
                .foregroundStyle(BookPalette.ink.opacity(0.8))
                .fixedSize(horizontal: false, vertical: true)
            if phase == .fetching || phase == .sealing {
                ProgressView(value: ShelfFetchNarration.fraction(for: progress))
                    .tint(BookPalette.teal)
                Text(ShelfFetchNarration.counter(for: progress))
                    .font(.caption2.monospacedDigit().weight(.semibold))
                    .foregroundStyle(BookPalette.ink.opacity(0.6))
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BookPalette.page.opacity(0.96), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(BookPalette.teal.opacity(0.35), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.18), radius: 8, y: 3)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(ShelfFetchNarration.headline). \(line)")
    }
}


// MARK: - Book Today: the doorstep and the keepsake

/// The paper on the mat and the day's one claim. Newsprint on the Book's own leaf, so it reads
/// as an object that arrived; each row is a door.
struct BookTodayDoorstepCard: View {
    let edition: BookTodayEdition
    var tilted = true
    var onOpenPaper: () -> Void = {}
    var onOpenAssignment: (BookTodayEdition.Assignment) -> Void = { _ in }

    private let newsprint = Color(red: 0.957, green: 0.937, blue: 0.890)
    private let newsInk = Color(red: 0.12, green: 0.11, blue: 0.10)
    private var accent: Color {
        edition.doorstep?.kind == .evening
            ? Color(red: 0.45, green: 0.13, blue: 0.18) : Color(red: 0.12, green: 0.32, blue: 0.35)
    }

    var body: some View {
        if edition.doorstep != nil || edition.assignment != nil {
            VStack(alignment: .leading, spacing: 0) {
                if let paper = edition.doorstep { paperRow(paper) }
                if let assignment = edition.assignment {
                    if edition.doorstep != nil { cutLine }
                    assignmentRow(assignment)
                }
            }
            // The paper casts the shadow; the type stays crisp on it.
            .background {
                Rectangle().fill(newsprint).shadow(color: .black.opacity(0.22), radius: 8, y: 5)
            }
            .overlay { Rectangle().stroke(newsInk.opacity(0.25), lineWidth: 0.6) }
            .rotationEffect(.degrees(tilted ? -0.6 : 0))
        }
    }

    private func paperRow(_ paper: BookTodayEdition.Doorstep) -> some View {
        Button(action: onOpenPaper) {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(paper.kind == .morning ? "THE BLEED \u{00B7} MORNING EDITION" : "THE BLEED \u{00B7} EVENING EDITION")
                        .font(.system(size: 9, weight: .black, design: .serif))
                        .tracking(1.2)
                        .foregroundStyle(accent)
                    Spacer()
                    Image(systemName: "newspaper")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(accent)
                }
                Rectangle().fill(newsInk).frame(height: 1.4)
                if !paper.kicker.isEmpty {
                    Text(paper.kicker.uppercased())
                        .font(.system(size: 8.5, weight: .bold, design: .serif))
                        .tracking(0.9)
                        .foregroundStyle(accent)
                }
                Text(paper.headline)
                    .font(.system(.title3, design: .serif, weight: .bold))
                    .foregroundStyle(newsInk)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Text(paper.line)
                    .font(.system(.footnote, design: .serif).italic())
                    .foregroundStyle(newsInk.opacity(0.7))
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(paper.line) Headline: \(paper.headline)")
        .accessibilityHint("Opens the paper.")
    }

    private var cutLine: some View {
        Rectangle()
            .fill(newsInk.opacity(0.5))
            .frame(height: 0.8)
            .padding(.horizontal, 14)
            .overlay(alignment: .trailing) {
                Image(systemName: "scissors")
                    .font(.system(size: 10))
                    .foregroundStyle(accent)
                    .padding(.horizontal, 3)
                    .background(newsprint)
                    .padding(.trailing, 18)
            }
            .accessibilityHidden(true)
    }

    private func assignmentRow(_ assignment: BookTodayEdition.Assignment) -> some View {
        Button {
            if !assignment.filed { onOpenAssignment(assignment) }
        } label: {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: assignment.filed ? "checkmark.seal.fill" : "figure.walk.departure")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(accent)
                    .frame(width: 20)
                VStack(alignment: .leading, spacing: 3) {
                    Text(assignment.filed ? "ASSIGNMENT FILED" : "YOUR ASSIGNMENT")
                        .font(.system(size: 9, weight: .black, design: .serif))
                        .tracking(1.1)
                        .foregroundStyle(accent)
                    Text(assignment.title)
                        .font(.system(.callout, design: .serif, weight: .bold))
                        .foregroundStyle(newsInk)
                    Text(assignment.filed ? "You brought it back. Tonight's paper has it." : assignment.challenge)
                        .font(.system(.footnote, design: .serif))
                        .foregroundStyle(newsInk.opacity(0.78))
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                if !assignment.filed {
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(newsInk.opacity(0.4))
                        .padding(.top, 2)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(assignment.filed)
        .accessibilityHint(assignment.filed ? "" : "Opens this assignment.")
    }
}

/// A line or photograph of the Reader's own, quoted back in their hand.
struct BookTodayKeepsakeView: View {
    let keepsake: BookTodayEdition.Keepsake
    var onOpen: () -> Void = {}

    var body: some View {
        Button(action: onOpen) {
            VStack(alignment: .leading, spacing: 8) {
                Text(keepsake.label.uppercased())
                    .font(.system(size: 9, weight: .black, design: .serif))
                    .tracking(1)
                    .foregroundStyle(MaterialInk.gilt.opacity(0.85))
                if let photo = keepsake.photo {
                    BookOfYouMediaThumbnail(asset: photo, width: 260, height: 170)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                if let text = keepsake.text {
                    Text("\u{201C}\(text)\u{201D}")
                        .font(BookHand.reader.font(19))
                        .foregroundStyle(BookHand.readerInkColor)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(keepsake.aside)
                    .font(.system(.caption, design: .serif).italic())
                    .foregroundStyle(MaterialInk.text.opacity(0.7))
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .leading) {
                Rectangle().fill(BookPalette.lampGold.opacity(0.5)).frame(width: 2)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Opens that Page.")
    }
}

/// A Where-Were-You Knock answered in the app (docs/the-knock-plan.md): the
/// same three answers as the lock screen, and one sentence for anyone who
/// wants to say where. Somewhere good counts for the reader; only Grey goes
/// to the Curse.
/// One line of "how this works" for the first few times a reader meets one of
/// the game's pieces (a Knock, the ribbon, a Grey Page), then it steps aside.
/// The rules shouldn't need to be known in advance, and they shouldn't nag
/// once they are. Counted in standard defaults, per piece.
struct FirstContactHowTo: View {
    let text: String
    let tint: Color
    private let defaultsKey: String
    @State private var isShown: Bool

    init(_ key: String, text: String, tint: Color = BookPalette.teal, showings: Int = 3) {
        self.text = text
        self.tint = tint
        self.defaultsKey = "firstContactHowTo.\(key)"
        _isShown = State(initialValue: UserDefaults.standard.integer(forKey: "firstContactHowTo.\(key)") < showings)
    }

    var body: some View {
        if isShown {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "questionmark.circle")
                    .font(.caption.weight(.bold))
                    .padding(.top, 1)
                    .accessibilityHidden(true)
                Text(text)
                    .font(.system(.footnote, design: .serif))
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(tint)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("How this works: \(text)")
            .onAppear {
                let defaults = UserDefaults.standard
                defaults.set(defaults.integer(forKey: defaultsKey) + 1, forKey: defaultsKey)
            }
        }
    }
}

struct KnockAnswerSheet: View {
    let knock: KnockOpenRequest
    let onAnswer: (AttentionProbeAnswer, String?) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var choice: AttentionProbeAnswer?
    @State private var sentence = ""
    @FocusState private var sentenceFocused: Bool

    private static let choices: [(answer: AttentionProbeAnswer, title: String, line: String, symbol: String)] = [
        (.here, "Here", "In the room, all of me.", "eye"),
        (.somewhereGood, "Somewhere good", "A daydream, a plan, a memory I picked.", "sparkles"),
        (.elsewhere, "Grey", "Autopilot. The scroll. The fog.", "cloud.fog")
    ]

    private var trimmedSentence: String? {
        sentence.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(knock.title)
                        .font(.caption.weight(.black))
                        .tracking(1.2)
                        .foregroundStyle(BookPalette.gold)
                    Text(knock.body)
                        .font(.system(.title3, design: .serif).weight(.semibold))
                        .foregroundStyle(BookPalette.ink)
                        .fixedSize(horizontal: false, vertical: true)

                    FirstContactHowTo(
                        "knock",
                        text: "Say where your mind was when I knocked. Here or somewhere good is a point to you, grey is a point to the Curse, and a sentence about it always counts for you."
                    )

                    VStack(spacing: 8) {
                        ForEach(Self.choices, id: \.title) { option in
                            Button {
                                BookFeedback.play(.select)
                                choice = option.answer
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: option.symbol)
                                        .frame(width: 22)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(option.title)
                                            .font(.system(.body, design: .serif).weight(.bold))
                                        Text(option.line)
                                            .font(.caption)
                                            .opacity(0.72)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                    Spacer(minLength: 0)
                                    Image(systemName: choice == option.answer ? "checkmark.circle.fill" : "circle")
                                }
                                .padding(12)
                                .foregroundStyle(choice == option.answer ? BookPalette.page : BookPalette.ink)
                                .background(
                                    choice == option.answer ? BookPalette.teal : BookPalette.page.opacity(0.7),
                                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    TextField("One sentence: where were you?", text: $sentence, axis: .vertical)
                        .font(.system(.body, design: .serif))
                        .lineLimit(1...3)
                        .focused($sentenceFocused)
                        .padding(12)
                        .background(BookPalette.page.opacity(0.7), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                    Button {
                        guard let answer = choice ?? (trimmedSentence == nil ? nil : .noted) else { return }
                        onAnswer(answer, trimmedSentence)
                        dismiss()
                    } label: {
                        Text("Keep it")
                            .font(.system(.headline, design: .serif))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(BookPalette.teal)
                    .disabled(choice == nil && trimmedSentence == nil)
                }
                .padding(20)
            }
            .background(BookPalette.paper.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Not now") { dismiss() }
                }
            }
        }
    }
}

/// The Neighbours: every thing, creature and spot in the reader's life that
/// has become somebody. Read from the archive's records, so every action here
/// writes one more record and the list is rebuilt from it.
struct NeighboursSheet: View {
    var neighbours: [Neighbour] = []
    var days: [BookDay] = []
    var now: Date = Date()
    var onRename: (String, String) -> Void = { _, _ in }   // slug, new name
    var onRest: (String) -> Void = { _ in }                // slug
    var onWake: (String) -> Void = { _ in }                // slug
    var onGone: (String) -> Void = { _ in }                // slug
    /// What the Book wants to ask about. The desk shows a proposal only when
    /// it wins a seat, so the register always shows the ones still waiting.
    var proposals: [NeighbourProposal] = []
    var onAccept: (String, String?) -> Void = { _, _ in }  // proposal key, corrected name
    var onDecline: (String) -> Void = { _ in }             // proposal key

    @Environment(\.dismiss) private var dismiss
    @State private var proposalNames: [String: String] = [:]
    @State private var openSlug: String?
    @State private var renamingSlug: String?
    @State private var newName = ""
    @State private var confirmingGone: Neighbour?

    private var living: [Neighbour] { neighbours.filter { $0.status == .living } }
    private var resting: [Neighbour] { neighbours.filter { $0.status == .resting } }
    private var gone: [Neighbour] { neighbours.filter { $0.status == .gone } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    Text("These are the things and creatures and spots in your days that turned into somebody. I keep every Page each one turns up on.")
                        .font(.system(.callout, design: .serif))
                        .foregroundStyle(BookPalette.ink.opacity(0.72))
                        .fixedSize(horizontal: false, vertical: true)

                    if !proposals.isEmpty {
                        sectionTitle("Waiting to Be Asked")
                        ForEach(proposals, id: \.key) { proposalCard($0) }
                    }
                    if !living.isEmpty {
                        sectionTitle("Living Here")
                        ForEach(living) { row($0) }
                    }
                    if !resting.isEmpty {
                        sectionTitle("Resting")
                        ForEach(resting) { row($0) }
                    }
                    if !gone.isEmpty {
                        sectionTitle("Gone")
                        ForEach(gone) { row($0) }
                    }
                    if neighbours.isEmpty && proposals.isEmpty {
                        Text("Nobody yet. Tell a tree its name, or keep writing about the same kettle, and I'll ask.")
                            .font(.footnote.italic())
                            .foregroundStyle(BookPalette.ink.opacity(0.55))
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, 4)
                    }
                }
                .padding(20)
            }
            .background(BookPalette.page.ignoresSafeArea())
            .navigationTitle("The Neighbours")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
            .confirmationDialog(
                confirmingGone.map { "Is \($0.isEpithet ? Neighbours.capitalized($0.name) : $0.name) gone?" } ?? "",
                isPresented: Binding(get: { confirmingGone != nil }, set: { if !$0 { confirmingGone = nil } }),
                titleVisibility: .visible
            ) {
                Button("It's gone", role: .destructive) {
                    if let neighbour = confirmingGone { onGone(neighbour.slug) }
                    confirmingGone = nil
                }
                Button("Cancel", role: .cancel) { confirmingGone = nil }
            } message: {
                Text("I'll write down that it's gone, and when. It stays in here with its dates.")
            }
        }
    }

    private func spoken(_ neighbour: Neighbour) -> String {
        neighbour.isEpithet ? Neighbours.capitalized(neighbour.name) : neighbour.name
    }

    /// One proposal: the Book's guess at a name, which the reader can correct
    /// before saying yes. An epithet ("the tree") starts the box empty.
    private func proposalCard(_ proposal: NeighbourProposal) -> some View {
        let name = Binding(
            get: { proposalNames[proposal.key] ?? (proposal.isEpithet ? "" : proposal.name) },
            set: { proposalNames[proposal.key] = $0 }
        )
        return VStack(alignment: .leading, spacing: 10) {
            Text("Shall I give \(proposal.name) a page?")
                .font(.headline)
                .foregroundStyle(BookPalette.ink)
            if let quote = proposal.quote {
                Text("\u{201C}\(quote)\u{201D}")
                    .font(.system(.subheadline, design: .serif))
                    .foregroundStyle(BookPalette.ink.opacity(0.78))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text(proposal.deed)
                .font(.caption)
                .foregroundStyle(BookPalette.ink.opacity(0.6))
            TextField(proposal.isEpithet ? "Its name, if it has one" : "Its name", text: name)
                .font(.system(.body, design: .serif))
                .foregroundStyle(BookPalette.ink)
                .tint(BookPalette.teal)
                .textInputAutocapitalization(.words)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(BookPalette.page.opacity(0.85), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            HStack(spacing: 10) {
                Button {
                    BookFeedback.play(.select)
                    let typed = name.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines)
                    onAccept(proposal.key, typed.isEmpty || typed == proposal.name ? nil : typed)
                } label: {
                    Label("Give it a page", systemImage: "house.and.flag")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(BookPalette.teal)
                Button {
                    BookFeedback.play(.select)
                    onDecline(proposal.key)
                } label: {
                    Text("It's nobody").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(BookPalette.ink.opacity(0.6))
            }
        }
        .padding(14)
        .background(BookPalette.paper.opacity(0.4), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private func symbol(_ neighbour: Neighbour) -> String {
        switch neighbour.status {
        case .gone: return "leaf"
        case .resting: return "moon.zzz.fill"
        case .living:
            switch neighbour.kind {
            case .thing: return "cup.and.saucer.fill"
            case .creature: return "hare.fill"
            case .place: return "tree.fill"
            }
        }
    }

    /// The reader's own short sentences from the Pages it's on, newest first.
    private func sentences(_ neighbour: Neighbour) -> [String] {
        let byID = Dictionary(days.flatMap(\.pages).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return neighbour.pageIDs.reversed().compactMap { id in
            byID[id].flatMap { Neighbours.quotable(Neighbours.readerText($0)) }
        }
        .prefix(3)
        .map { $0 }
    }

    private func row(_ neighbour: Neighbour) -> some View {
        let isOpen = openSlug == neighbour.slug
        return VStack(alignment: .leading, spacing: 8) {
            Button {
                BookFeedback.play(.select)
                openSlug = isOpen ? nil : neighbour.slug
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: symbol(neighbour))
                        .font(.subheadline)
                        .foregroundStyle(neighbour.status == .living ? BookPalette.teal : BookPalette.ink.opacity(0.4))
                    Text(spoken(neighbour))
                        .font(.headline)
                        .foregroundStyle(BookPalette.ink.opacity(neighbour.status == .living ? 1 : 0.7))
                    Spacer()
                    Image(systemName: isOpen ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(BookPalette.ink.opacity(0.4))
                }
            }
            .buttonStyle(.bookPress())

            Text(Neighbours.line(for: neighbour, days: days, now: now))
                .font(.caption)
                .foregroundStyle(BookPalette.ink.opacity(0.6))
                .fixedSize(horizontal: false, vertical: true)

            if isOpen {
                file(neighbour)
            }
        }
        .padding(14)
        .background(BookPalette.paper.opacity(neighbour.status == .living ? 0.4 : 0.25),
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    @ViewBuilder
    private func file(_ neighbour: Neighbour) -> some View {
        if let sentence = neighbour.foundingSentence {
            VStack(alignment: .leading, spacing: 3) {
                Text("WHERE IT STARTED")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(BookPalette.ink.opacity(0.45))
                Text("\u{201C}\(sentence)\u{201D}")
                    .font(.system(.subheadline, design: .serif))
                    .foregroundStyle(BookPalette.ink.opacity(0.82))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        let later = sentences(neighbour).filter { $0 != neighbour.foundingSentence }
        if !later.isEmpty {
            VStack(alignment: .leading, spacing: 3) {
                Text("IN YOUR PAGES SINCE")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(BookPalette.ink.opacity(0.45))
                ForEach(later, id: \.self) { line in
                    Text("\u{201C}\(line)\u{201D}")
                        .font(.system(.footnote, design: .serif))
                        .foregroundStyle(BookPalette.ink.opacity(0.75))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        if !neighbour.formerNames.isEmpty {
            Text("Called \(neighbour.formerNames.map { Neighbours.capitalized($0) }.joined(separator: ", then ")) before.")
                .font(.caption)
                .foregroundStyle(BookPalette.ink.opacity(0.55))
        }

        if renamingSlug == neighbour.slug {
            HStack(spacing: 8) {
                TextField("Its name", text: $newName)
                    .font(.system(.body, design: .serif))
                    .foregroundStyle(BookPalette.ink)
                    .tint(BookPalette.teal)
                    .textInputAutocapitalization(.words)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(BookPalette.page.opacity(0.85), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .submitLabel(.done)
                    .onSubmit { commitRename(neighbour) }
                Button("Keep") { commitRename(neighbour) }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(BookPalette.teal)
                    .disabled(newName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        } else if neighbour.status != .gone {
            HStack(spacing: 14) {
                action("Rename", "pencil") {
                    newName = neighbour.isEpithet ? "" : neighbour.name
                    renamingSlug = neighbour.slug
                }
                if neighbour.status == .living {
                    action("Let it rest", "moon.zzz") { onRest(neighbour.slug) }
                } else {
                    action("Wake it", "sun.max") { onWake(neighbour.slug) }
                }
                action("It's gone", "leaf") { confirmingGone = neighbour }
            }
            .padding(.top, 2)
        }
    }

    private func commitRename(_ neighbour: Neighbour) {
        let name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        onRename(neighbour.slug, name)
        renamingSlug = nil
        newName = ""
    }

    private func action(_ title: String, _ symbol: String, perform: @escaping () -> Void) -> some View {
        Button {
            BookFeedback.play(.select)
            perform()
        } label: {
            HStack(spacing: 4) {
                Image(systemName: symbol).font(.caption2.weight(.bold))
                Text(title).font(.caption.weight(.semibold))
            }
            .foregroundStyle(BookPalette.teal)
        }
        .buttonStyle(.bookPress())
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.caption.weight(.bold))
            .foregroundStyle(BookPalette.ink.opacity(0.5))
            .padding(.top, 4)
    }
}
