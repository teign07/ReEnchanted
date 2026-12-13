import SwiftUI
import UIKit
import CoreMotion
import Photos
import PhotosUI
import PencilKit

/// The light cover matter Pages Rising needs. A completed monthly binding can
/// supply its real title and commissioned plate; a month still in progress
/// wears the same cover language without pretending it has already been bound.
struct PagesRisingMonthlyCover: Equatable {
    var imprint: String
    var readerName: String
    var monthLine: String
    var title: String
    var subtitle: String
    var dateLine: String
    var footerLine: String
    var artworkAssetName: String?
    var artworkIncludesCoverMatter = false
    var isBound: Bool
}

/// The desk's old wax shortcuts, recut as fore-edge bookmarks. The action is
/// still owned by `ContentView`; the folio only gives it a physical home.
/// Something a Page can do, printed on the leaf instead of hidden in a sheet.
///
/// The leaf could set prose and take a written answer; everything else a Page
/// offered lived behind "Open the page". That is a door *out* of the Book at the
/// exact moment the reader wants to act inside it. A Page hands its controls up
/// as values now, and the leaf prints them like anything else on the page.
///
/// Deliberately a small vocabulary. Every kind added here has to be drawable as
/// printed matter and has to earn the leaf's room; the opened Page stays the
/// honest fallback for controls genuinely too big to print.
struct FolioLeafAction: Identifiable, Equatable {
    enum Kind: String, Equatable {
        /// Wake the private local mind. The welcome Page promises this control
        /// by name — "I put the waking button inside" — and until now there was
        /// no inside to put it in.
        case wakeTheBrain
        /// The reader would rather the Book stopped asking for its brain.
        case stopAskingForBrain
        case startCompassRun
        case storySliceOfLife
        case storyProgressArc
        case storySurprise

        var storyChoiceID: String? {
            switch self {
            case .storySliceOfLife: return "sliceoflife"
            case .storyProgressArc: return "progressarc"
            case .storySurprise: return "surprise"
            case .wakeTheBrain, .stopAskingForBrain, .startCompassRun: return nil
            }
        }

        var isStoryChoice: Bool { storyChoiceID != nil }
    }

    var kind: Kind
    var title: String
    var systemImage: String
    /// A quiet line under the control: progress, or what it is doing.
    var detail: String?
    var isBusy: Bool = false
    var progress: Double?

    var id: String { kind.rawValue }
}

/// The end leaf uses the same Page view and callbacks as the opened modal.
/// Only navigation belongs to the folio: a Compass step can replace the
/// controls in place, and a finished Keep hands off to the next document.
struct FolioPageControlActions {
    var parent: SurfacePage
    var isVisible: Bool
    var navigate: (SurfacePage) -> Void
    var resolve: () -> Void
    var unfold: (SurfacePage) -> Void
}

/// The loose menu leaves borrow the actual bookmark's position, including
/// when the Book grows into a spread. This is geometry, not another route.
struct FolioSealTabAnchorKey: PreferenceKey {
    static var defaultValue: [String: Anchor<CGRect>] = [:]

    static func reduce(value: inout [String: Anchor<CGRect>], nextValue: () -> [String: Anchor<CGRect>]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}

struct PagesRisingSealTab: Identifiable {
    var id: String
    var title: String
    var shortTitle: String
    var wax: Color
    var seed: Int
    var isBusy: Bool
    /// The Book is handing this tab to the reader for the first time. Onboarding
    /// used to stage that moment on the Glow pill in the navigation bar; the bar
    /// is gone, so the bookmark has to carry the reveal itself.
    var isRevealing: Bool = false
    /// How much light is behind this bookmark, 0...1. Only Glow uses it: the
    /// bookmark is the handle of the Book's own light, so it should be lit by
    /// the amount of light there actually is.
    var glowLevel: Double = 0
    /// The lamp holds its breath while something covers the Book. The light
    /// stays; only the swell stops, which is the part that costs a fresh blur
    /// on every frame.
    var isLampBreathPaused: Bool = false
    var action: () -> Void
}

/// A small tool that hangs from the Book rather than from the app chrome.
/// Only journeys used from anywhere earn a permanent tail here; everything
/// else belongs in the printed contents or a particular leaf.
struct PagesRisingBookCharm: Identifiable {
    var id: String
    var title: String
    var metal: Color
    var seed: Int
    var action: () -> Void
}

/// How worn one gathering is, resolved before the leaf is set.
///
/// The contents leaf is the only place in the Book where every division is
/// visible at once, which makes it the only place the reader can see the shape
/// of their own reading. It is given finished facts rather than the ledger:
/// a leaf reports what the paper looks like, and never interprets a model.
struct FolioRowWear: Equatable {
    /// Still folded along the head. Nobody has ever been in there.
    var isUncut = false
    /// Fore-edge soiling, from clean to thoroughly handled.
    var soiling: Double = 0
    /// The spine has taken this gathering's shape.
    var fallsOpen = false

    static let unmarked = FolioRowWear()
}

/// One stable destination printed into the Book's own contents leaf. The
/// action remains owned by `ContentView`, so this page never invents a second
/// archive, router, or settings system.
struct PagesRisingContentsEntry: Identifiable {
    var id: String
    /// What the reader's own hands have done to this part of the Book. Second
    /// in the list so a row states its condition beside its name, the way the
    /// leaf itself does.
    var wear: FolioRowWear = .unmarked
    var title: String
    var detail: String
    var systemImage: String
    var action: () -> Void
    var section: String = "The Book"
    var isEnabled: Bool = true
    var shareURL: URL? = nil
    var choices: [PagesRisingContentsChoice] = []
}

struct PagesRisingContentsChoice: Identifiable {
    var id: String
    var title: String
    var role: ButtonRole? = nil
    var action: () -> Void
}

/// Presentation follows the existing Keep route. Opening specialized controls
/// must not strand a disappeared draft when the Reader returns to the folio.
enum FolioLeafKeepDisposition: Equatable {
    case saving
    case openedPage
    case unchanged
}

private struct FolioResponseDraft: Equatable {
    var text = ""
    var selectedOption: String?
    var photograph: BookPageMediaAsset?
    var voiceNote: BookPageMediaAsset?
    /// A drawing made in the margin — a finger on a phone, the Pencil on an
    /// iPad. Kept as an image with the Page, never counted as a photograph.
    var sketch: BookPageMediaAsset?
    /// Pencil ink written straight onto the Page's leaves, by leaf. Held as
    /// PencilKit data so it survives a turn, and only becomes an image if the
    /// Page is kept.
    var leafInk: [Int: Data] = [:]
    var isRecordingVoice = false
    /// Presentation only. The original words/media remain in this draft while
    /// their visible ink sinks; Keep receives a snapshot, never an empty string.
    var inkAbsorptionStartedAt: Date?
    var isAbsorbingInk: Bool { inkAbsorptionStartedAt != nil }

    var extraMedia: [BookPageMediaAsset] {
        [photograph, voiceNote, sketch].compactMap { $0 }
    }
}

/// Draft contributions belong to the logical Page, not to a particular hosting
/// controller. UIPageViewController may discard and recreate a leaf during a
/// curl; keeping them here means the sentence, photograph, and voice survive
/// the turn together.
private final class FolioInteractionStore: ObservableObject {
    @Published private var drafts: [String: FolioResponseDraft] = [:]
    @Published private var inkArrivals: [String: Date] = [:]
    private var pendingInkKeeps: Set<String> = []
    @Published private(set) var controlPageCounts: [String: Int] = [:]
    private var controlSessions: [String: FolioControlSession] = [:]
    @Published private var openedInterleafScraps = Set(UserDefaults.standard.stringArray(forKey: "openedInterleafScraps.v1") ?? [])
    var onVisibleInterleafMarginalia: ([String]) -> Void = { _ in }

    private func scrapKey(_ leafID: String) -> String { String(leafID.stableHash) }
    func scrapIsOpen(_ leafID: String) -> Bool { openedInterleafScraps.contains(scrapKey(leafID)) }
    func openScrap(_ leafID: String) {
        let key = scrapKey(leafID)
        guard openedInterleafScraps.insert(key).inserted else { return }
        // The ledger contains only hashed boundary identities, not reader ink.
        if openedInterleafScraps.count > 512,
           let evictionCandidate = openedInterleafScraps.sorted().first(where: { $0 != key }) {
            openedInterleafScraps.remove(evictionCandidate)
        }
        UserDefaults.standard.set(Array(openedInterleafScraps), forKey: "openedInterleafScraps.v1")
    }

    func controlSession(for documentID: String) -> FolioControlSession {
        if let session = controlSessions[documentID] { return session }
        let session = FolioControlSession()
        controlSessions[documentID] = session
        return session
    }

    func updateControlPages(_ starts: [CGFloat], for documentID: String, visiblePage: Int) {
        let count = max(1, max(starts.count, visiblePage + 1))
        guard controlPageCounts[documentID] != count else { return }
        controlPageCounts[documentID] = count
    }

    func restartControls(for documentID: String) {
        if controlPageCounts[documentID] != 1 { controlPageCounts[documentID] = 1 }
    }

    func inkArrival(for leaf: FolioLeaf) -> Date? {
        guard let key = leaf.inkEmergenceID else { return nil }
        return inkArrivals[key]
    }

    func revealInk(on leaf: FolioLeaf) {
        guard let key = leaf.inkEmergenceID, inkArrivals[key] == nil else { return }
        let arrival = Date()
        inkArrivals[key] = arrival
        BookLeafInkClock.inked(at: arrival)
    }

    func settleInk(on leaf: FolioLeaf) {
        guard let key = leaf.inkEmergenceID,
              let arrival = inkArrivals[key],
              Date().timeIntervalSince(arrival) < BookInkTiming.arrivalDuration else { return }
        // Returning to a leaf finds dried ink, even after a quick turn away.
        inkArrivals[key] = .distantPast
    }

    func beginAbsorption(for documentID: String) -> Bool {
        var draft = draft(for: documentID)
        guard !draft.isAbsorbingInk, !pendingInkKeeps.contains(documentID) else { return false }
        pendingInkKeeps.insert(documentID)
        draft.inkAbsorptionStartedAt = Date()
        drafts[documentID] = draft
        return true
    }

    func restoreInk(for documentID: String) {
        guard !pendingInkKeeps.contains(documentID),
              var draft = drafts[documentID], draft.isAbsorbingInk else { return }
        draft.inkAbsorptionStartedAt = nil
        drafts[documentID] = draft
    }

    func finishInkKeep(for documentID: String) {
        pendingInkKeeps.remove(documentID)
    }

    func binding(for documentID: String) -> Binding<FolioResponseDraft> {
        Binding(
            get: { [weak self] in self?.drafts[documentID] ?? FolioResponseDraft() },
            set: { [weak self] draft in
                // Shared ink feedback observes actual editing, including sheets.
                // Restoring a saved draft must not impersonate a new shout.
                self?.drafts[documentID] = draft
            }
        )
    }

    func draft(for documentID: String) -> FolioResponseDraft {
        drafts[documentID] ?? FolioResponseDraft()
    }
}

private enum FolioInteractionLeafKind: Equatable {
    case response
    case pageControls
    case generationRequest
    case storyChoices
    /// Let's Chat. The leaf is an invitation, not a field: the conversation
    /// happens on the opened Page, and a box here that looked like the chat's
    /// composer sent readers to type into the wrong place.
    case conversation
}

/// The compact desk's living book. A `SurfacePage` remains the unit the
/// Curator publishes and the reader can open, keep, or pass; leaves are only a
/// transient reading layout. Turning one therefore never mutates the desk.
private struct BookReadingWindowKey: EnvironmentKey {
    static let defaultValue: CGSize? = nil
}

/// Where the open Book lies, in the order a real one is bound: the map pasted
/// inside the front board, the Contents, the reading leaves, and the Notes at
/// the back. Turning toward an earlier place riffles backward, left to right;
/// toward a later one, forward, right to left.
enum FolioOpening: Int, Comparable {
    case endpaperMap, contents, reading, notes

    static func < (lhs: FolioOpening, rhs: FolioOpening) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

/// A Page kept from its unfolded sheet. The leaf beneath never pressed Keep,
/// so it has no handoff of its own; this tells the folio which document just
/// left, and the Book turns past it while the sheet is still coming down.
struct FolioDeparture: Equatable {
    let documentID: String
    private let id = UUID()

    init(documentID: String) {
        self.documentID = documentID
    }
}

/// What the open Book does from a keyboard or the iPad menu bar: turn, and
/// open or close its contents. Published by the folio while it is on screen.
struct FolioLeafCommands {
    let turn: (Int) -> Void
    let toggleContents: () -> Void
    let isContentsOpen: Bool
    /// False on the endpaper map, the Contents and the Notes: arrow keys turn
    /// reading leaves only.
    let isOnReadingLeaves: Bool
}

private struct FolioLeafCommandsKey: FocusedValueKey {
    typealias Value = FolioLeafCommands
}

extension FocusedValues {
    var folioLeafCommands: FolioLeafCommands? {
        get { self[FolioLeafCommandsKey.self] }
        set { self[FolioLeafCommandsKey.self] = newValue }
    }
}

private struct FolioLeafIsVersoKey: EnvironmentKey {
    static let defaultValue = false
}

private struct FolioPhotoIsVisibleKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    fileprivate var folioPhotoIsVisible: Bool {
        get { self[FolioPhotoIsVisibleKey.self] }
        set { self[FolioPhotoIsVisibleKey.self] = newValue }
    }
    /// This leaf is the left-hand page of an open spread, so its spine is on
    /// its right. Single-leaf Books never set it.
    var folioLeafIsVerso: Bool {
        get { self[FolioLeafIsVersoKey.self] }
        set { self[FolioLeafIsVersoKey.self] = newValue }
    }

    /// The window the Book is being read in, as the desk measured it. The
    /// iPad sizes the Book from this rather than from the screen: under Split
    /// View and Stage Manager the window is not the screen.
    var bookReadingWindow: CGSize? {
        get { self[BookReadingWindowKey.self] }
        set { self[BookReadingWindowKey.self] = newValue }
    }
}

struct PagesRisingFolio: View {
    let surfaces: [SurfacePage]
    /// Reader-authored excerpts and evidence-backed noticings share the
    /// existing interleaf rhythm, with distinct attribution and repeat history.
    let interleafTexts: [InterleafCuration.Text]
    /// A receipt of the Book's actual work, offered alongside the other ink.
    /// It no longer takes the first boundary ahead of the rotation.
    var grimoireResidue: String? = nil
    var onGrimoireResidueSeen: (String) -> Void = { _ in }
    var onOpenInterleafSource: (String) -> Void = { _ in }
    /// The Pages on the leaf (or spread) the reader has open, each time it
    /// changes. A lesson is had when it's been on an open leaf.
    var onLeavesSighted: ([SurfacePage]) -> Void = { _ in }
    /// A place worth putting on the paper between two Pages, if there is one.
    var placeLeaves: [GazetteerLeaf] = []
    let cover: PagesRisingMonthlyCover
    let officialCoverChoices: [PublicationOfficialMonthlyCover]
    let selectedOfficialCoverID: String?
    let sealTabs: [PagesRisingSealTab]
    let charms: [PagesRisingBookCharm]
    let contentsEntries: () -> [PagesRisingContentsEntry]
    @Binding var opening: FolioOpening
    /// A turn asked for from outside the folio (a seal tab, a contents line).
    /// The folio travels there, or back to the leaf if already there.
    @Binding var travelRequest: FolioOpening?
    /// A Page kept outside the leaf (its unfolded sheet). The folio turns to
    /// the next Page, as a Keep pressed on the leaf already does.
    @Binding var departureRequest: FolioDeparture?
    var canRequestWeather: Bool = true
    var onSealChoice: (JournalSealChoice) -> Void = { _ in }
    let savedRibbons: [SavedPageRibbon]
    let showsGlow: Bool
    /// Back on the folio because the bookmark burns it. It left when the printed
    /// illumination was removed and nothing was reading it any more.
    let glowScore: Int
    var isGlowRevealing: Bool = false
    /// Something the reader opened is covering the Book. The folio's own
    /// ambience holds still underneath it.
    var isAmbientMotionPaused: Bool = false
    let isBusy: (SurfacePage) -> Bool
    let isRetiring: (SurfacePage) -> Bool
    let animatesArrival: (SurfacePage) -> Bool
    let selectedSurfaceID: String?
    let onOpen: (SurfacePage) -> Void
    /// What this Page can do on its own leaf. Empty for most Pages, which is the
    /// point: a Page earns a printed control by being worth one.
    /// How full the moon is tonight, 0...1.
    var moonlight: Double = 0
    var leafActions: (SurfacePage) -> [FolioLeafAction] = { _ in [] }
    var onLeafAction: (SurfacePage, FolioLeafAction.Kind) -> Void = { _, _ in }
    var endLeafControls: (SurfacePage, FolioPageControlActions) -> AnyView = { _, _ in AnyView(EmptyView()) }
    var endLeafControlsRevision: Int = 0
    let onKeep: (SurfacePage, String, [BookPageMediaAsset]) -> FolioLeafKeepDisposition
    let onDismiss: (SurfacePage) -> Void
    let onPlaceRibbon: (SurfacePage, String, Int, Int?) -> Void
    let onLiftRibbon: (String) -> Void
    let onOpenGlow: () -> Void
    let onExploreDeeper: () -> String?
    /// The Pages the next Explore deeper will bind, decided ahead of the tap so
    /// their leaves can be laid out while the reader is still reading.
    let onPrepareDeeper: () -> [SurfacePage]
    let onSelectOfficialCover: (PublicationOfficialMonthlyCover) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.sizeCategory) private var sizeCategory
    @Environment(\.bookReadingWindow) private var readingWindow
    @ObservedObject private var preparedIlluminations = FolioPreparedIlluminationStore.shared

    @AppStorage("pagesRisingBookIsClosed") private var isBookClosed = false
    @State private var currentLeafID: String?
    @State private var readingPosition: FolioReadingPosition?
    /// The ribbon's bookmark, drawn up out of the Book and laid over the Page.
    @State private var isBookmarkOpen = false
    @State private var preferredDocumentIndex = 0
    /// The Pages this folio last laid out, so a reader waiting on the ending
    /// leaf can be shown a Page that arrives ahead of it.
    @State private var knownDocumentIDs: Set<String> = []
    /// The Page this folio moved a waiting reader to, until they move on.
    @State private var arrivalDocumentID: String?
    @State private var coverTurn: CGFloat = 1
    @State private var isBookTransitioning = false
    @State private var riffleProgress: CGFloat = 0
    @State private var isRiffling = false
    @State private var riffleIsReversed = false
    @State private var requestedDocumentID: String?
    @StateObject private var interactionStore = FolioInteractionStore()
    @StateObject private var interleafEncounters = FolioInterleafEncounterStore()
    @State private var inspectedArtifact: FolioInspectableArtifact?
    @State private var preparedDeeperKey: String?

    private var isContentsOpen: Bool { opening == .contents }
    private var isOnReadingLeaves: Bool { opening == .reading }

    private var pageHeight: CGFloat {
        if let lectern = lecternMeasure {
            return lectern.pageHeight
        }
        if sizeCategory.isFolioAccessibilityCategory {
            if horizontalSizeClass == .compact {
                return min(700, max(600, UIScreen.main.bounds.height - 152))
            }
            return 680
        }
        // A phone laid on its side has no room for the Book at full height: the
        // boards and the charms hanging off its tail claim 152 points of a
        // window barely 380 tall. The Book stands a little shorter here and
        // lets the reader draw the last of it up by hand. It does not lie down
        // with the phone — a page that reshapes itself to whatever it is being
        // read on is a screen, and this is meant to be paper.
        if isLyingOnItsSide {
            return 430
        }
        if horizontalSizeClass == .compact {
            // The old 510-point leaf left almost a quarter of a tall phone as
            // loose wallpaper. Let the Book grow with the reading window, but
            // keep honest room for the furniture: the boards, the charms
            // hanging from its tail, and the ribbon at its head all have to
            // fit on the desk beside the paper, not merely be painted there.
            let furniture = Self.topFurniture + Self.bottomFurniture
            return min(596, max(480, UIScreen.main.bounds.height - furniture - 104))
        }
        return 600
    }

    /// A phone turned on its side: width to spare, almost no height. An iPad
    /// never reports this in either orientation, and a phone held upright never
    /// reports it at all, so everything keyed to it is landscape-only by
    /// construction — portrait and the pad workspace keep the measurements they
    /// were designed against.
    private var isLyingOnItsSide: Bool {
        verticalSizeClass == .compact
    }

    /// An iPad window big enough to hold the Book at a book's proportions.
    ///
    /// The phone's leaf is as wide as the phone, which on a phone is a page.
    /// On a 13-inch iPad the same rule made a slab 850 points wide and 600
    /// tall. Here the Book stands at the height the window gives it — most of
    /// it, with sky left above and below — and its width follows from that
    /// height, not from the glass. Nil on a phone, and in an iPad window too
    /// narrow to hold a page at those proportions: those keep the phone's
    /// measure, which was drawn for exactly that shape.
    ///
    /// A window wider than it is tall, with room for two such leaves side by
    /// side, lets the Book lie open across a spread (`liesOpen`). It is the
    /// window's shape that decides, not the device, so an iPad turned
    /// upright goes back to one leaf and a split window that is still wide
    /// keeps both.
    private var lecternMeasure: (pageHeight: CGFloat, leafWidth: CGFloat, liesOpen: Bool)? {
        Self.lecternMeasure(in: readingWindow)
    }

    /// The same measure for anything that stands in for the Book or opens
    /// over it — the title leaf at launch, a division read on the desk — so
    /// it is exactly one of the Book's own leaves.
    static func lecternLeafSize(in window: CGSize?) -> CGSize? {
        lecternMeasure(in: window).map { CGSize(width: $0.leafWidth, height: $0.pageHeight) }
    }

    private static func lecternMeasure(
        in window: CGSize?
    ) -> (pageHeight: CGFloat, leafWidth: CGFloat, liesOpen: Bool)? {
        guard UIDevice.current.userInterfaceIdiom == .pad,
              let window,
              window.width > 0, window.height > 0 else { return nil }
        let aspect = Self.maxLeafAspect
        let byHeight = window.height * 0.88 - Self.topFurniture - Self.bottomFurniture
        let widthForBook = window.width - Self.lecternReservedWidth
        // Narrower than this the window is a phone-shaped column, and the
        // phone's measure is the right one for it.
        guard widthForBook >= 420, byHeight >= 400 else { return nil }

        if window.width > window.height {
            let spreadLeafByWidth = (widthForBook - Self.spreadExtraBoard) / 2
            let pageHeight = min(byHeight, spreadLeafByWidth / aspect)
            let leafWidth = (pageHeight * aspect).rounded(.down)
            // Two phone-width leaves still make a book: an iPad mini on its
            // side opens to about that.
            if leafWidth >= 330 {
                return (pageHeight, leafWidth, true)
            }
        }
        let pageHeight = min(byHeight, widthForBook / aspect)
        return (pageHeight, (pageHeight * aspect).rounded(.down), false)
    }

    /// Everything beside the leaf an iPad window must still hold: the desk's
    /// own inset, the strip reserved for the fore-edge seals, the boards'
    /// squares, and a little sky on each side.
    private static let lecternReservedWidth: CGFloat = 16 + 48 + 62 + 64

    /// An open Book shows a board's square past the left-hand page as well
    /// as the right: the 10 points a single leaf's spine side shows becomes
    /// the same 52 the fore-edge shows.
    private static let spreadExtraBoard: CGFloat = 42

    /// The widest a leaf may stand relative to its own height. A page has been
    /// taller than it is wide since pages were cut, and a line of type that
    /// runs the full width of a sideways phone is a broadside, not a book.
    static let maxLeafAspect: CGFloat = 0.74

    /// The Book's furniture: everything it paints outside the paper itself.
    ///
    /// The boards square off 68 points above the leaf and 84 below it, and the
    /// charms hang 74 into that lower square. The ribbon's head hangs inside
    /// the upper one. Nothing is drawn beyond these, so together with the paper
    /// they are the Book's true extent.
    static let topFurniture: CGFloat = 68
    static let bottomFurniture: CGFloat = 84

    /// How far the ribbon's head escapes the top of the page block. It is cloth
    /// a thumb has to land on, so it is spent out of `topFurniture` rather than
    /// chosen freely: poke out past the boards and the head has nothing to be
    /// measured against, which is how it ended up behind the status bar.
    static let slackRibbonProtrusion: CGFloat = 26
    static let tuckedRibbonProtrusion: CGFloat = 40

    /// What the Book actually occupies, furniture included.
    ///
    /// The folio used to declare 88 points less than it painted — the height of
    /// its own top allowance, which the outer frame simply dropped. The charms
    /// fell 74 points outside the declared box as a result, and the desk hid
    /// that by shoving the whole object up ninety points, which is not
    /// centring: it is dragging the overflow back into the box. That shove was
    /// free while nothing up there had to be touched. The ribbon has to be
    /// touched, and the two needs are flatly contradictory — a reachable head
    /// wants the shove under 48, visible charms want it over 74 — for exactly
    /// as long as the Book lies about its own size. So it stops lying.
    static func declaredHeight(pageHeight: CGFloat) -> CGFloat {
        pageHeight + topFurniture + bottomFurniture
    }

    var body: some View {
        GeometryReader { proxy in
            // The tabs live mostly in the old outer margin. Only a narrow strip
            // is reserved from the leaf, so moving the seals does not turn the
            // reading column into a phone-sized receipt.
            let reservedForeEdge: CGFloat = sizeCategory.isFolioAccessibilityCategory ? 54 : 48
            let availableLeafWidth = max(260, proxy.size.width - reservedForeEdge)
            // Upright, the leaf takes what the window gives it and the clamp
            // never bites. On its side the window is wider than the Book is
            // tall, and an unheld leaf would spread until the page stopped
            // being a page — so it is held to the proportions paper has.
            let lectern = lecternMeasure
            let leafWidth = if let lectern {
                min(availableLeafWidth, lectern.leafWidth)
            } else if isLyingOnItsSide || horizontalSizeClass == .regular {
                // Any wide window the lectern did not measure still gets a
                // page's proportions, never a slab the width of the glass.
                min(availableLeafWidth, pageHeight * Self.maxLeafAspect)
            } else {
                availableLeafWidth
            }
            // Open flat across two leaves. Closed, the Book is its cover —
            // one leaf wide — and Reduce Motion keeps the single still leaf.
            let isSpread = lectern?.liesOpen == true && !isBookClosed && !reduceMotion
            // The page block: one leaf, or two meeting at the spine. The
            // boards, the fore-edge seals and the ribbon are laid out against
            // this; the type is still set against one leaf.
            let blockWidth = isSpread ? leafWidth * 2 : leafWidth
            // Whatever width the leaf did not take becomes margin on both
            // sides rather than a gutter on one: the Book sits in the middle of
            // the desk it is read on. Upright this is exactly zero, so the
            // Book does not move a point from where it has always stood.
            let sideMargin = max(0, (availableLeafWidth - blockWidth) / 2)
            // Where the right-hand page begins. The cover is hinged here.
            let rectoOrigin = isSpread ? leafWidth : 0
            // The things a hand reaches for — seals, charms, the clasp — grow
            // with the Book, a little less than its type does, so a 13-inch
            // Book does not wear a phone's bookmarks. One on every phone.
            let furnitureScale = lectern == nil ? 1 : min(1.3, max(1, leafWidth / 420))
            let metrics = FolioLayoutMetrics(
                pageWidth: leafWidth,
                pageHeight: pageHeight,
                contentSizeCategory: sizeCategory.uiContentSizeCategory
            )
            let paginated = PagesRisingFolioPaginator.paginate(
                surfaces,
                interleafTexts: interleafTexts,
                grimoireResidue: interleafEncounters.captureReceipt(grimoireResidue),
                interleafEncounters: interleafEncounters,
                placeLeaves: placeLeaves,
                metrics: metrics,
                controlPageCounts: interactionStore.controlPageCounts
            )
            let leaves = isSpread
                ? PagesRisingFolioPaginator.imposedForSpread(paginated)
                : paginated
            let tuckedEphemera = surfaces.compactMap {
                FolioEphemeraArtifact(surface: $0)
            }
            let openEphemeraID = leaves.first(where: { $0.id == currentLeafID })
                .flatMap { FolioEphemeraArtifact(surface: $0.surface)?.id }
            // Photographs prepare ahead of reading. Network availability must
            // never decide whether the Book takes a touch.

            VStack(spacing: 8) {
                ZStack(alignment: .topLeading) {
                    // The back board has to be *seen* past the block, or the
                    // Book reads as loose leaves with tabs beside them. It used
                    // to clear the leaf by eight points, which was enough to
                    // register as a pale rectangle behind the fore-edge and not
                    // enough to register as a cover. The bookmarks stand on it
                    // now, which is what makes them read as inserted into a book
                    // rather than stuck to the side of a page.
                    FolioBookBoard(cover: cover, isOpenFlat: isSpread)
                        // Squares: the overhang boards have past the paper on
                        // the three outer edges. Too small an overhang and the
                        // cover reads as a mat behind the page rather than as
                        // the thing the pages are bound into. Open flat, both
                        // boards lie out, and the left one shows the same
                        // square the right one does.
                        .frame(
                            width: blockWidth + 62 + (isSpread ? Self.spreadExtraBoard : 0),
                            height: pageHeight + 152
                        )
                        .clipped()
                        .offset(x: isSpread ? -10 - Self.spreadExtraBoard : -10, y: -68)
                        .accessibilityHidden(true)
                        .zIndex(0)

                    // These are inserted deeper than the current leaf. Their
                    // long inner ends continue beneath the paper (and beneath
                    // the front board when closed); only the handled ends are
                    // allowed to escape at the fore-edge.
                    FolioSealBookmarkRail(tabs: bindingTabs)
                        .frame(width: 66, alignment: .topLeading)
                        .scaleEffect(furnitureScale, anchor: .topLeading)
                        .offset(x: blockWidth - 18, y: 54)
                        .zIndex(0.45)

                    // Most of the ribbon stays caught beneath the current
                    // leaf. Its forked head protrudes above the page block,
                    // exactly where a real reader leaves one to be found — and
                    // it protrudes whether or not it is marking anything, so
                    // the reader meets the ribbon before they need it.
                    FolioSavedPageRibbon(
                        ribbons: savedRibbons,
                        isOpen: isBookmarkOpen,
                        onTap: {
                            BookFeedback.play(.openPage)
                            withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.46, dampingFraction: 0.82)) {
                                isBookmarkOpen.toggle()
                            }
                        }
                    )
                    // Slack cloth hangs shorter. A bookmark pulls the ribbon
                    // up, so keeping a Page visibly moves it.
                    .offset(
                        x: rectoOrigin + leafWidth * 0.69,
                        y: savedRibbons.isEmpty
                            ? -Self.slackRibbonProtrusion
                            : -Self.tuckedRibbonProtrusion
                    )
                    .animation(
                        BookMotion.direct(reduceMotion),
                        value: savedRibbons.map(\.documentID)
                    )
                    .zIndex(0.84)

                    FolioLeafBlock()
                        .frame(width: blockWidth + 4, height: pageHeight + 3)
                        .offset(x: 0, y: 1)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                        .zIndex(0.7)

                    // Loose things live between the block and the visible leaf.
                    // The leaf/cover hides their buried ends; only their handled
                    // corners escape. When the reader reaches a scrap's own leaf,
                    // that one retracts from the edge and lies on the paper.
                    if !tuckedEphemera.isEmpty {
                        FolioEphemeraRail(
                            artifacts: tuckedEphemera.filter {
                                isBookClosed || $0.id != openEphemeraID
                            },
                            leafSize: CGSize(width: leafWidth, height: pageHeight)
                        )
                        .frame(width: leafWidth, height: pageHeight)
                        .padding(.leading, rectoOrigin)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                        .zIndex(0.88)
                    }

                    Group {
                        if opening == .endpaperMap || opening == .notes {
                            FolioSealLeafPresentation(
                                kind: opening == .notes ? .capture : .place,
                                isSpread: isSpread,
                                pageSize: CGSize(width: leafWidth, height: pageHeight),
                                canRequestWeather: canRequestWeather,
                                onBack: { travel(to: .reading) },
                                onSelect: onSealChoice
                            )
                            .transition(.opacity)
                        } else if isContentsOpen || leaves.isEmpty {
                            FolioContentsPresentation(
                                entries: contentsEntries,
                                isSpread: isSpread,
                                showsBack: !leaves.isEmpty,
                                pageSize: CGSize(width: leafWidth, height: pageHeight),
                                onClose: closeContents,
                                onSelect: selectContentsEntry
                            )
                            .transition(.opacity)
                        } else if reduceMotion {
                            FolioStillPager(
                                leaves: leaves,
                                photosAreVisible: !isBookClosed && !isBookTransitioning && !isAmbientMotionPaused && isOnReadingLeaves,
                                currentLeafID: $currentLeafID,
                                interactionStore: interactionStore,
                                isBusy: isBusy,
                                isRetiring: isRetiring,
                                animatesArrival: animatesArrival,
                                selectedSurfaceID: selectedSurfaceID,
                                onOpen: onOpen,
                                moonlight: moonlight,
                                leafActions: leafActions,
                                onLeafAction: onLeafAction,
                                endLeafControls: endLeafControls,
                                endLeafControlsRevision: endLeafControlsRevision,
                                onKeep: onKeep,
                                onDismiss: onDismiss,
                                savedRibbons: savedRibbons,
                                onPlaceRibbon: onPlaceRibbon,
                                onLiftRibbon: onLiftRibbon,
                                onExploreDeeper: exploreDeeper,
                                onReturnToStart: { returnToFirstLeaf(in: leaves) },
                                onOpenInterleafSource: onOpenInterleafSource,
                                onInspectArtifact: { inspectedArtifact = $0 }
                            )
                        } else {
                            FolioCurlPager(
                                leaves: leaves,
                                photosAreVisible: !isBookClosed && !isBookTransitioning && !isAmbientMotionPaused && isOnReadingLeaves,
                                pageSize: CGSize(width: leafWidth, height: pageHeight),
                                isSpread: isSpread,
                                currentLeafID: $currentLeafID,
                                interactionStore: interactionStore,
                                isBusy: isBusy,
                                isRetiring: isRetiring,
                                animatesArrival: animatesArrival,
                                selectedSurfaceID: selectedSurfaceID,
                                onOpen: onOpen,
                                moonlight: moonlight,
                                leafActions: leafActions,
                                onLeafAction: onLeafAction,
                                endLeafControls: endLeafControls,
                                endLeafControlsRevision: endLeafControlsRevision,
                                onKeep: onKeep,
                                onDismiss: onDismiss,
                                savedRibbons: savedRibbons,
                                onPlaceRibbon: onPlaceRibbon,
                                onLiftRibbon: onLiftRibbon,
                                onExploreDeeper: exploreDeeper,
                                onReturnToStart: { returnToFirstLeaf(in: leaves) },
                                onOpenInterleafSource: onOpenInterleafSource,
                                onInspectArtifact: { inspectedArtifact = $0 }
                            )
                            // UIKit fixes the spine when the controller is
                            // made, so lying open is a different pager.
                            .id(isSpread)
                        }
                    }
                    .frame(width: blockWidth, height: pageHeight)
                    .overlay {
                        if isSpread {
                            FolioSpreadGutter()
                                .frame(width: 56)
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)
                        }
                    }
                    .clipShape(FolioDeckleEdgeShape())
                    // A greedy leaf (the contents leaf asks for infinite width)
                    // otherwise takes hits out past its own clip and swallows
                    // the fore-edge tabs standing beside it. The hit shape has
                    // to be the cut edge too, or the paper is grabbable a couple
                    // of points past where it visibly ends.
                    .contentShape(FolioDeckleEdgeShape())
                    // Falls left and down, never right. This shadow sits at
                    // zIndex 1 and the bookmark rail at 0.45, so a 14pt spill to
                    // the right painted black over the fore-edge tabs — a
                    // crisp-edged vertical band in which the bookmarks and the
                    // sky behind them were both muted. It read as a translucent
                    // film laid over that strip because that is what a soft
                    // black shadow on top of everything looks like.
                    .shadow(color: .black.opacity(0.34), radius: 9, x: -6, y: 9)
                    .opacity(reduceMotion ? (isBookClosed ? 0 : 1) : min(1, coverTurn * 1.8))
                    .scaleEffect(
                        reduceMotion ? (isBookClosed ? 0.985 : 1) : 0.985 + (0.015 * coverTurn),
                        anchor: .leading
                    )
                    .allowsHitTesting(
                        !isBookClosed
                            && !isBookTransitioning
                    )
                    .accessibilityHidden(isBookClosed)
                    .zIndex(1)

                    // Above the leaf and the illumination, but under the
                    // cover: the leaves fly inside the Book, not over it.
                    FolioRiffle(progress: riffleProgress, isReversed: riffleIsReversed)
                        .frame(width: leafWidth, height: pageHeight)
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                        .padding(.leading, rectoOrigin)
                        .zIndex(1.55)

                    if !reduceMotion {
                        FolioCoverPassingShadow(progress: coverTurn)
                            .frame(width: leafWidth, height: pageHeight)
                            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                            .padding(.leading, rectoOrigin)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                            .zIndex(1.6)
                    }

                    Button(action: openBook) {
                        FolioMonthlyCoverView(cover: cover)
                            .frame(width: leafWidth + 12, height: pageHeight + 12)
                            .clipped()
                    }
                    .buttonStyle(.plain)
                    .frame(width: leafWidth + 12, height: pageHeight + 12)
                    .offset(x: -4, y: -6)
                    .rotation3DEffect(
                        .degrees(reduceMotion ? 0 : -118 * coverTurn),
                        axis: (x: 0, y: 1, z: 0),
                        anchor: .leading,
                        perspective: 0.62
                    )
                    .offset(x: reduceMotion ? 0 : -3 * coverTurn)
                    .scaleEffect(
                        x: 1,
                        y: reduceMotion ? 1 : 1 - (0.012 * sin(.pi * coverTurn)),
                        anchor: .leading
                    )
                    .opacity(
                        reduceMotion
                            ? (isBookClosed ? 1 : 0)
                            : max(0, 1 - (coverTurn * 1.08))
                    )
                    .shadow(
                        color: .black.opacity(
                            reduceMotion
                                ? 0.58
                                : Double(0.20 + (0.42 * (1 - coverTurn)))
                        ),
                        radius: reduceMotion ? 22 : 10 + (12 * (1 - coverTurn)),
                        x: reduceMotion ? 4 : 4 + (10 * coverTurn),
                        y: 14
                    )
                    // Open flat, the cover lies over the right-hand page and
                    // is hinged at the spine, so it swings over onto the
                    // left-hand board. Placed after the turn so the hinge is
                    // the cover's own edge, not the left board's.
                    .padding(.leading, rectoOrigin)
                    // Opening the cover gives preparation useful time while
                    // the reader meets the first Page. Only leaf-turning is
                    // held until every photo boundary has settled.
                    .allowsHitTesting(isBookClosed && !isBookTransitioning)
                    .accessibilityLabel("Open \(cover.title), \(cover.dateLine)")
                    .accessibilityHint("Opens Pages Rising")
                    .zIndex(2)

                    if isBookClosed && officialCoverChoices.count > 1 {
                        Menu {
                            ForEach(officialCoverChoices) { choice in
                                Button {
                                    onSelectOfficialCover(choice)
                                    BookFeedback.play(.select)
                                } label: {
                                    Label(
                                        choice.plate.title,
                                        systemImage: choice.id == selectedOfficialCoverID
                                            ? "checkmark.circle.fill"
                                            : "book.closed"
                                    )
                                }
                            }
                        } label: {
                            Label("Choose its face", systemImage: "books.vertical.fill")
                                .font(.system(size: 10, weight: .black, design: .serif))
                                .foregroundStyle(Color(red: 0.14, green: 0.09, blue: 0.05))
                                .padding(.horizontal, 11)
                                .padding(.vertical, 8)
                                .background(
                                    BookPalette.lampGold.opacity(0.94),
                                    in: Capsule()
                                )
                                .overlay {
                                    Capsule()
                                        .stroke(Color.white.opacity(0.42), lineWidth: 1)
                                }
                                .shadow(color: .black.opacity(0.34), radius: 6, y: 3)
                        }
                        .tint(BookPalette.violet)
                        .offset(x: max(80, leafWidth - 135), y: pageHeight - 52)
                        .accessibilityLabel("Choose this month's cover")
                        .accessibilityHint(
                            "This month has \(officialCoverChoices.count) official covers."
                        )
                        .zIndex(3)
                    }

                    if !charms.isEmpty {
                        FolioBookCharmRail(charms: charms, isPaused: isAmbientMotionPaused)
                            .scaleEffect(furnitureScale, anchor: .topLeading)
                            .offset(x: 34, y: pageHeight - 20)
                            .zIndex(0.82)
                    }

                    if !isBookClosed {
                        Button(action: closeBook) {
                            FolioBookClasp()
                        }
                        .buttonStyle(.plain)
                        .hoverEffect(.lift)
                        .scaleEffect(furnitureScale, anchor: .bottomLeading)
                        .offset(x: 9, y: pageHeight - 39)
                        .accessibilityLabel("Close the Book")
                        .zIndex(1.45)
                    }

                    if isBookmarkOpen {
                        // The rest of the Book dims while the bookmark is out;
                        // a tap anywhere on it tucks the bookmark back.
                        Color.black.opacity(0.34)
                            .frame(width: blockWidth, height: pageHeight)
                            .contentShape(Rectangle())
                            .onTapGesture { closeBookmark() }
                            .transition(.opacity)
                            .accessibilityHidden(true)
                            .zIndex(4)

                        let cardWidth = min(leafWidth - 32, 300)
                        let ribbonCentre = rectoOrigin + leafWidth * 0.69 + 27
                        let cardX = min(max(rectoOrigin + 16, ribbonCentre - cardWidth / 2),
                                        rectoOrigin + leafWidth - cardWidth - 16)
                        let here = markableLeaf(in: leaves)
                        RibbonBookmarkCard(
                            ribbons: savedRibbons,
                            hereTitle: here.map { leaf in
                                leaf.surface.prompt.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty
                                    ?? leaf.surface.payload.headline
                            },
                            canTuckHere: ribbonCanTuckHere(in: leaves),
                            markedHere: ribbonMarkingHere(in: leaves),
                            isBookClosed: isBookClosed,
                            maxHeight: pageHeight + Self.tuckedRibbonProtrusion - 24,
                            onTuck: { strand in
                                tuckRibbonHere(in: leaves, movingStrand: strand)
                                closeBookmark()
                            },
                            onOpen: { ribbon in
                                closeBookmark()
                                openSavedRibbon(ribbon, in: leaves)
                            },
                            onLift: { documentID in
                                onLiftRibbon(documentID)
                            },
                            onOpenBook: {
                                closeBookmark()
                                openBook()
                            },
                            onClose: closeBookmark
                        )
                        .frame(width: cardWidth)
                        .offset(x: cardX, y: -Self.tuckedRibbonProtrusion + 4)
                        .transition(.ribbonUnroll)
                        .zIndex(4.1)
                    }
                }
                // Everything above is positioned from the leaf's own top-left
                // corner, so the whole Book — boards, fore-edge tabs, charms,
                // clasp — travels together on this one inset. Upright it is
                // zero and nothing moves.
                //
                // It has to be padding, not `.offset`. The leaves are turned by
                // `FolioCurlPager`, a UIPageViewController, and its curl
                // gestures are recognised by UIKit against the real frame it
                // was given. `.offset` is a render-time transform: it moves the
                // drawn Book but not the frame UIKit hit-tests, so the paper
                // rendered centred while every tap and drag went on landing in
                // the empty margin where the Book used to be.
                .padding(.leading, sideMargin)
                .frame(
                    width: proxy.size.width,
                    height: pageHeight + Self.bottomFurniture,
                    alignment: .topLeading
                )
                // Room for the cover's top square. The desk is a ScrollView and
                // clips its rows, so a board offset above the row is simply cut
                // away — the overhang has to be given space before it can be
                // drawn.
                .padding(.top, Self.topFurniture)

                // The Book composites with itself before it touches the room.
                //
                // Its layers are full of blend modes — multiply for ink and
                // foxing, softLight for fibre, overlay for wear. A blend mode
                // with no compositing group blends against whatever is *behind*
                // the view, and the view here is this frame: the full width of
                // the screen. So every one of those layers was quietly mixing
                // into the night sky across the whole strip beside the paper,
                // which is why the strip looked like a film over the background
                // and why hiding the board, the bookmarks, the cover, or the
                // pager one at a time never made any difference. None of them
                // owned it; the group did.
                .compositingGroup()
            }
            .focusedSceneValue(\.folioLeafCommands, FolioLeafCommands(
                turn: { delta in turnLeaf(by: delta, in: leaves, isSpread: isSpread) },
                toggleContents: { toggle(.contents) },
                isContentsOpen: isContentsOpen,
                isOnReadingLeaves: isOnReadingLeaves
            ))
            .onChange(of: travelRequest) { _, request in
                guard let request else { return }
                travelRequest = nil
                toggle(request)
            }
            .onChange(of: departureRequest) { _, request in
                guard let request else { return }
                departureRequest = nil
                // An authored scene's next node takes the kept leaf's place,
                // exactly as it does after a Keep on the leaf itself.
                guard leaves.first(where: {
                    !$0.isInterstitial && $0.documentID == request.documentID
                })?.keepNeedsAuthoredContinuation != true,
                    let next = FolioLeaf.preparedSuccessor(
                        after: request.documentID,
                        currentLeafID: currentLeafID,
                        in: leaves,
                        isSpread: isSpread
                    ) else { return }
                currentLeafID = next.id
            }
            .task(id: synchronizationKey(for: leaves, metrics: metrics)) {
                #if DEBUG
                let smokeTarget = requestedSmokeLeaf(in: leaves)
                #else
                let smokeTarget: FolioLeaf? = nil
                #endif

                if let smokeTarget {
                    currentLeafID = smokeTarget.id
                    rememberPosition(for: smokeTarget.id, in: leaves)
                } else if let requestedDocumentID,
                   let target = leaves.first(where: {
                       !$0.isEnding && !$0.isInterstitial
                           && $0.documentID == requestedDocumentID
                   }) {
                    currentLeafID = target.id
                    rememberPosition(for: target.id, in: leaves)
                    self.requestedDocumentID = nil
                    knownDocumentIDs = Set(leaves.lazy.filter { !$0.isInterstitial && !$0.isEnding }.map(\.documentID))
                } else {
                    synchronizeCurrentLeaf(in: leaves)
                }
                if leaves.isEmpty, opening == .reading {
                    opening = .contents
                }

                recordVisibleInterleaves(in: leaves, isSpread: isSpread)

                // Photo boundaries are finished while the reader is still on
                // the surrounding Pages, nearest first. Their leaf only displays
                // prepared pixels; it never begins a Photos fetch or composition
                // pass. The reader is moved first: a destination never waits on
                // a photograph it does not show.
                await preparedIlluminations.prepare(
                    boundaryIlluminationRequests(nearestTo: currentLeafID, in: leaves)
                )
            }
            .onAppear {
                let encounters = interleafEncounters
                interactionStore.onVisibleInterleafMarginalia = { [weak encounters] keys in
                    encounters?.recordMarginalia(keys)
                }
                #if DEBUG
                if ProcessInfo.processInfo.arguments.contains("--smoke-folio-cover") {
                    isBookClosed = true
                }
                #endif
                coverTurn = isBookClosed ? 0 : 1
            }
            .onChange(of: opening) { _, _ in
                recordVisibleInterleaves(in: leaves, isSpread: isSpread)
            }
            .onChange(of: isBookClosed) { _, _ in
                recordVisibleInterleaves(in: leaves, isSpread: isSpread)
            }
            .onChange(of: isAmbientMotionPaused) { _, paused in
                if !paused { recordVisibleInterleaves(in: leaves, isSpread: isSpread) }
            }
            .onChange(of: isBookTransitioning) { _, transitioning in
                if !transitioning { recordVisibleInterleaves(in: leaves, isSpread: isSpread) }
            }
            .onChange(of: currentLeafID) { _, nextID in
                rememberPosition(for: nextID, in: leaves)
                recordVisibleInterleaves(in: leaves, isSpread: isSpread)
                // Keep three photo encounters ahead, nearest first, without
                // asking the turn to wait for Photos or an iCloud download.
                let neighbours = boundaryIlluminationRequests(nearestTo: nextID, in: leaves)
                Task { await preparedIlluminations.prepare(neighbours) }
                prepareDeeperLeavesIfNearEnd(nextID, in: leaves, metrics: metrics)
            }
        }
        .frame(height: Self.declaredHeight(pageHeight: pageHeight))
        .fullScreenCover(item: $inspectedArtifact) { artifact in
            FolioExpandedArtifactView(artifact: artifact)
        }
    }

    private func recordVisibleInterleaves(in leaves: [FolioLeaf], isSpread: Bool) {
        // Every Page on an open leaf counts as met, even mid-turn or under a
        // sheet: background curation must never change it afterwards.
        if isOnReadingLeaves, !isBookClosed,
           let index = leaves.firstIndex(where: { $0.id == currentLeafID }) {
            let start = isSpread ? index - index % 2 : index
            let end = min(leaves.count, start + (isSpread ? 2 : 1))
            let sighted = leaves[start..<end].filter { $0.interstitialKind == nil && !$0.isEnding }
            DeskLeafSightings.shared.record(sighted.map(\.surface.id))
            // The quote may fill the first leaf. Keep the return available
            // across launches until its ending has been in front of the reader.
            onLeavesSighted(sighted.compactMap { leaf in
                if FirstCatchReturn.isReturn(leaf.surface) && !leaf.isLastDocumentLeaf { return nil }
                return leaf.surface
            })
        }
        guard isOnReadingLeaves, !isBookClosed, !isBookTransitioning, !isAmbientMotionPaused,
              let index = leaves.firstIndex(where: { $0.id == currentLeafID }) else { return }
        let end = min(leaves.count, index + (isSpread ? 2 : 1))
        for leaf in leaves[index..<end] {
            switch leaf.interstitialKind {
            case .quotation(let text):
                if interleafEncounters.recordVisible(text), text.kind == .receipt {
                    onGrimoireResidueSeen(text.text)
                }
            case .illustration(let name):
                interleafEncounters.recordVisual("illustration:\(name)")
                if let event = TarotEditionEncounter.interleaf(assetName: name, leafID: leaf.id, date: Date()) {
                    TarotEditionEncounterStore.shared.record(event)
                }
            case .placePlate(let place):
                interleafEncounters.recordVisual("place:\(place.anchorID)")
            default: break
            }
        }
    }

    /// Glow and Contents lead the fore-edge. They are handles for the Book's
    /// own light and divisions; the four seals below are what the reader hands
    /// the Book from the outside world.
    private var bindingTabs: [PagesRisingSealTab] {
        (showsGlow ? [glowTab] : []) + [contentsTab] + sealTabs.map(markingOpenLeaf)
    }

    /// Capture and Place are leaves of this Book. While one lies open, its
    /// bookmark is the way back to the leaf, as the Contents bookmark is.
    private func markingOpenLeaf(_ tab: PagesRisingSealTab) -> PagesRisingSealTab {
        let leaf: FolioOpening? = switch tab.id {
        case "input": .notes
        case "location": .endpaperMap
        default: nil
        }
        guard let leaf, leaf == opening else { return tab }
        var marked = tab
        marked.title = "Back to the leaf"
        return marked
    }

    /// Glow keeps its full illuminated command menu, and this bookmark is the
    /// only handle that calls it. It is also the one place the reader can read
    /// their Belief at a glance, now that the printed illumination is gone: the
    /// lamp behind it burns at whatever the score actually is.
    private var glowTab: PagesRisingSealTab {
        PagesRisingSealTab(
            id: "glow",
            title: "Belief",
            shortTitle: "Belief",
            wax: Color(red: 0.72, green: 0.49, blue: 0.16),
            seed: 47,
            isBusy: false,
            isRevealing: isGlowRevealing,
            glowLevel: Double(min(100, max(0, glowScore))) / 100,
            isLampBreathPaused: isAmbientMotionPaused,
            action: onOpenGlow
        )
    }

    private var contentsTab: PagesRisingSealTab {
        PagesRisingSealTab(
            id: "contents",
            title: isContentsOpen ? "Back to the leaf" : "Contents",
            shortTitle: "Contents",
            wax: Color(red: 0.40, green: 0.29, blue: 0.17),
            seed: 41,
            isBusy: false,
            action: { toggle(.contents) }
        )
    }

    /// Turning back to the beginning is travel too, so it riffles in reverse
    /// rather than teleporting the reader to leaf one.
    private func returnToFirstLeaf(in leaves: [FolioLeaf]) {
        guard let first = leaves.first else { return }
        riffle(reversed: true) { currentLeafID = first.id }
    }

    /// Long enough to read as travel, short enough that a reader who just
    /// wants the destination is not made to wait for the performance.
    private static let riffleDuration: Double = 0.66

    /// An arrow key turns what a thumb would: one leaf, or one sheet of an
    /// open spread. The curl itself is the pager's; this only says where to.
    private func turnLeaf(by delta: Int, in leaves: [FolioLeaf], isSpread: Bool) {
        guard !isBookClosed, isOnReadingLeaves, !isRiffling, !leaves.isEmpty else { return }
        let index = leaves.firstIndex { $0.id == currentLeafID } ?? 0
        let base = isSpread ? index - index % 2 : index
        let next = base + delta * (isSpread ? 2 : 1)
        guard leaves.indices.contains(next) else { return }
        BookSoundBank.pageTurn(forward: delta > 0)
        currentLeafID = leaves[next].id
    }

    /// The Book's own leaves lie where a bound book keeps them (see
    /// `FolioOpening`): the map and Contents before the reading leaves, the
    /// Notes after. The riffle runs whichever way a hand would turn to get
    /// there — back, left to right, toward the front board; forward, right
    /// to left, toward the back.
    private func travel(to destination: FolioOpening) {
        guard destination != opening else { return }
        guard !isBookClosed else {
            // Opening the cover is the motion. The Book falls open where it
            // was asked to, as it does for a ribbon.
            openBook()
            opening = destination
            return
        }
        riffle(reversed: destination < opening) { opening = destination }
    }

    /// A bookmark for one of the Book's own leaves turns there, or, pressed
    /// with that leaf already open, back to the reading leaf.
    private func toggle(_ destination: FolioOpening) {
        travel(to: opening == destination ? .reading : destination)
    }

    private func closeContents() {
        travel(to: .reading)
    }

    /// The Pages Rising line is not a door out of the Book. It turns the
    /// contents leaf itself, from the fore-edge toward the binding, and lets
    /// the Page already under the reader's thumb appear beneath the flight.
    /// Other contents entries still own their destinations in `ContentView`.
    private func selectContentsEntry(_ entry: PagesRisingContentsEntry) {
        guard entry.id == "pages-rising" else {
            entry.action()
            return
        }
        riffle(reversed: false) { entry.action() }
    }

    /// The leaf the ribbon would mark if it were tucked right now, or nil when
    /// there is nothing here to hold: the Book is open to its own leaves, or
    /// has settled on a boundary or ending leaf, which carry no Page.
    private func closeBookmark() {
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(response: 0.4, dampingFraction: 0.9)) {
            isBookmarkOpen = false
        }
    }

    private func markableLeaf(in leaves: [FolioLeaf]) -> FolioLeaf? {
        guard isOnReadingLeaves, !isBookClosed else { return nil }
        let index = currentLeafID.flatMap { currentID in
            leaves.firstIndex(where: { $0.id == currentID })
        } ?? 0
        guard leaves.indices.contains(index) else { return nil }
        let leaf = leaves[index]
        guard !leaf.isInterstitial, !leaf.isEnding else { return nil }
        return leaf
    }

    /// The leaf under the reader's thumb can take a strand when it's a real
    /// Page and no strand holds it yet.
    private func ribbonCanTuckHere(in leaves: [FolioLeaf]) -> Bool {
        guard let leaf = markableLeaf(in: leaves) else { return false }
        return !savedRibbons.contains { $0.marks(documentID: leaf.documentID, textRange: leaf.textRange) }
    }

    /// The strand already holding the leaf under the reader's thumb, if any.
    private func ribbonMarkingHere(in leaves: [FolioLeaf]) -> SavedPageRibbon? {
        guard let leaf = markableLeaf(in: leaves) else { return nil }
        return savedRibbons.first { $0.marks(documentID: leaf.documentID, textRange: leaf.textRange) }
    }

    private func tuckRibbonHere(in leaves: [FolioLeaf], movingStrand: Int?) {
        guard let leaf = markableLeaf(in: leaves) else { return }
        onPlaceRibbon(leaf.surface, leaf.documentID, leaf.textRange.lowerBound, movingStrand)
    }

    /// The ribbon stores a logical Page plus a text offset. Find the leaf that
    /// now owns those words, then let the ordinary Book-travel animation carry
    /// the reader there. This survives different phone sizes and repagination.
    private func openSavedRibbon(_ savedRibbon: SavedPageRibbon, in leaves: [FolioLeaf]) {
        let candidates = leaves.filter {
            !$0.isInterstitial && !$0.isEnding
                && $0.documentID == savedRibbon.documentID
        }
        guard let target = candidates.first(where: {
            $0.textRange.contains(savedRibbon.textOffset)
        }) ?? candidates.min(by: {
            abs($0.textRange.lowerBound - savedRibbon.textOffset)
                < abs($1.textRange.lowerBound - savedRibbon.textOffset)
        }) else { return }

        let travel = {
            let currentIndex = currentLeafID.flatMap { currentID in
                leaves.firstIndex(where: { $0.id == currentID })
            } ?? 0
            let targetIndex = leaves.firstIndex(where: { $0.id == target.id }) ?? currentIndex
            if isOnReadingLeaves, currentLeafID == target.id {
                BookFeedback.play(.tap)
                return
            }
            // Every reading leaf follows the map and Contents and comes before
            // the Notes, whichever leaf the ribbon marks.
            let reversed = isOnReadingLeaves ? targetIndex < currentIndex : opening > .reading
            riffle(reversed: reversed) {
                opening = .reading
                currentLeafID = target.id
                rememberPosition(for: target.id, in: leaves)
            }
        }

        guard isBookClosed else {
            travel()
            return
        }
        openBook()
        guard !reduceMotion else {
            travel()
            return
        }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.86))
            travel()
        }
    }

    /// Once the reader reaches the last Page in the binding, lay out the nine
    /// that Explore deeper would bring. Measuring them used to happen inside
    /// the riffle, on the frame the new leaves were bound. Now the riffle finds
    /// them already set, and only the binding changes.
    private func prepareDeeperLeavesIfNearEnd(
        _ leafID: String?,
        in leaves: [FolioLeaf],
        metrics: FolioLayoutMetrics
    ) {
        guard let leaf = leaves.first(where: { $0.id == leafID }),
              let lastDocumentID = leaves.last(where: { !$0.isEnding && !$0.isInterstitial })?.documentID,
              leaf.isEnding || leaf.documentID == lastDocumentID else { return }
        let key = synchronizationKey(for: leaves, metrics: metrics)
        guard preparedDeeperKey != key else { return }
        preparedDeeperKey = key
        Task { @MainActor in
            // Let the turn that brought the reader here finish first.
            do { try await Task.sleep(for: .seconds(0.45)) }
            catch { return }
            guard !Task.isCancelled, preparedDeeperKey == key else { return }
            await PagesRisingFolioPaginator.prewarm(onPrepareDeeper(), metrics: metrics)
        }
    }

    /// The last leaf deepens the current binding. The new Pages arrive beneath
    /// the thickest part of a riffle, and the Book settles on the first of them.
    private func exploreDeeper() {
        riffle(reversed: false) {
            requestedDocumentID = onExploreDeeper()
        }
    }

    /// Going somewhere else in the Book should look like the Book going there.
    /// Leaves turn past the reader, the destination changes while they are
    /// covered, and the Book settles on it — so the new leaf is revealed by
    /// the riffle rather than swapped behind it.
    private func riffle(reversed: Bool, changeDestination: @escaping () -> Void) {
        guard !isRiffling, !isBookTransitioning else { return }

        guard !reduceMotion else {
            BookFeedback.play(.openPage)
            withAnimation(BookMotion.pageTurn(true)) { changeDestination() }
            return
        }

        BookFeedback.play(.openPage)
        riffleIsReversed = reversed
        riffleProgress = 0
        isRiffling = true

        withAnimation(.timingCurve(0.28, 0.02, 0.16, 1, duration: Self.riffleDuration)) {
            riffleProgress = 1
        }

        Task { @MainActor in
            // Swap under the thickest part of the flight, so the reader never
            // sees the destination arrive — only the Book arriving at it.
            try? await Task.sleep(for: .seconds(Self.riffleDuration * 0.41))
            changeDestination()
            try? await Task.sleep(for: .seconds(Self.riffleDuration * 0.64))
            isRiffling = false
        }
    }

    private func openBook() {
        guard !isBookTransitioning else { return }
        BookFeedback.play(.openPage)
        if reduceMotion {
            isBookClosed = false
            coverTurn = 1
            return
        }

        isBookTransitioning = true
        isBookClosed = false
        withAnimation(.timingCurve(0.20, 0.72, 0.18, 1, duration: 0.82)) {
            coverTurn = 1
        }
        finishBookTransition(after: 0.82)
    }

    private func closeBook() {
        guard !isBookTransitioning else { return }
        BookFeedback.play(.tap)
        if reduceMotion {
            isBookClosed = true
            coverTurn = 0
            return
        }

        isBookTransitioning = true
        isBookClosed = true
        withAnimation(.timingCurve(0.54, 0.02, 0.22, 1, duration: 0.74)) {
            coverTurn = 0
        }
        finishBookTransition(after: 0.74)
    }

    private func finishBookTransition(after duration: Double) {
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(duration))
            isBookTransitioning = false
        }
    }

    private func synchronizationKey(
        for leaves: [FolioLeaf],
        metrics: FolioLayoutMetrics
    ) -> String {
        let leafKey = leaves.map(\.id).joined(separator: "|")
        return "\(Int(metrics.pageWidth)):\(Int(metrics.pageHeight)):\(metrics.contentSizeCategory.rawValue):\(leafKey)"
    }

    /// At most three photo encounters nearest to `leafID`. Stop walking as
    /// soon as the lookahead is full, even in a long Explore deeper binding.
    private func boundaryIlluminationRequests(
        nearestTo leafID: String?,
        in leaves: [FolioLeaf]
    ) -> [FolioPreparedIlluminationRequest] {
        guard !leaves.isEmpty else { return [] }
        let origin = leaves.firstIndex { $0.id == leafID } ?? 0
        var requests: [FolioPreparedIlluminationRequest] = []
        // Walk outward in the same distance/index order as the old sort.
        // Long bindings need no sorted index array or temporary leaf copies.
        for distance in 0..<max(origin + 1, leaves.count - origin) {
            let left = origin - distance
            if left >= 0 {
                requests.append(contentsOf: boundaryIlluminationRequests(in: leaves[left...left]))
                if requests.count >= 3 { return Array(requests.prefix(3)) }
            }
            let right = origin + distance
            if distance > 0, right < leaves.count {
                requests.append(contentsOf: boundaryIlluminationRequests(in: leaves[right...right]))
                if requests.count >= 3 { return Array(requests.prefix(3)) }
            }
        }
        return requests
    }

    private func boundaryIlluminationRequests<Leaves: Sequence>(
        in leaves: Leaves
    ) -> [FolioPreparedIlluminationRequest] where Leaves.Element == FolioLeaf {
        var requests: [FolioPreparedIlluminationRequest] = []
        for leaf in leaves {
            for fragment in leaf.fragments {
                guard case .image(.illuminatedLibraryPhoto(
                    let request, _, _
                )) = fragment.content else { continue }
                requests.append(request)
            }
        }
        return requests
    }

    #if DEBUG
    /// Launch-only visual routes. They do not change reader state; they let a
    /// locked Simulator settle directly on otherwise hard-to-reach specimens.
    private func requestedSmokeLeaf(in leaves: [FolioLeaf]) -> FolioLeaf? {
        // Once only, so Explore deeper can be tried from the ending leaf.
        guard currentLeafID == nil || leaves.first(where: { $0.id == currentLeafID }) == nil else {
            return nil
        }
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("--smoke-folio-decoration-plate") {
            return leaves.first(where: \.isDecorationPlate)
        }
        if arguments.contains("--smoke-folio-ending") {
            return leaves.first(where: \.isEnding)
        }
        return nil
    }
    #endif

    /// Repagination can move a word to a differently numbered leaf. Restore by
    /// the logical Page and text offset rather than by a brittle leaf number.
    private func synchronizeCurrentLeaf(in leaves: [FolioLeaf]) {
        guard !leaves.isEmpty else {
            currentLeafID = nil
            readingPosition = nil
            preferredDocumentIndex = 0
            return
        }

        let previouslyKnown = knownDocumentIDs
        knownDocumentIDs = Set(leaves.lazy.filter { !$0.isInterstitial && !$0.isEnding }.map(\.documentID))
        if let currentLeafID, let current = leaves.first(where: { $0.id == currentLeafID }) {
            // "That's all I set out tonight" must not stand in front of a Page
            // that has just been set out. A Keep sends the reader to the ending
            // leaf before the desk refills; the next guided card (the First
            // Mission, on night one) then landed behind them, was recorded as
            // shown, and was never seen.
            //
            // The desk refills in two steps: a stand-in desk while curation
            // runs, then the curated one. A reader still on the first leaf of
            // the Page they were moved to follows a new Page that now leads.
            if current.documentID != arrivalDocumentID { arrivalDocumentID = nil }
            let waiting = current.isEnding
                || (arrivalDocumentID != nil && current.isFirstDocumentLeaf)
            let lead = leaves.first(where: { !$0.isInterstitial && !$0.isEnding })
            let arrival: FolioLeaf? = current.isEnding
                ? leaves.first(where: {
                    !$0.isInterstitial && !$0.isEnding && !previouslyKnown.contains($0.documentID)
                })
                : lead.flatMap { $0.documentID != current.documentID && !previouslyKnown.contains($0.documentID) ? $0 : nil }
            if !previouslyKnown.isEmpty, waiting, let arrival {
                self.currentLeafID = arrival.id
                arrivalDocumentID = arrival.documentID
                rememberPosition(for: arrival.id, in: leaves)
                return
            }
            rememberPosition(for: currentLeafID, in: leaves)
            return
        }

        if let position = readingPosition,
           let restored = leaves.first(where: {
               !$0.isInterstitial && !$0.isEnding
                   && $0.documentID == position.documentID
                   && $0.textRange.contains(position.textOffset)
           }) ?? leaves
               .filter({
                   !$0.isInterstitial && !$0.isEnding
                       && $0.documentID == position.documentID
               })
               .min(by: {
                   abs($0.textRange.lowerBound - position.textOffset)
                       < abs($1.textRange.lowerBound - position.textOffset)
               }) {
            currentLeafID = restored.id
            rememberPosition(for: restored.id, in: leaves)
            return
        }

        let documentIDs = leaves.reduce(into: [String]()) { result, leaf in
            guard !leaf.isInterstitial, !leaf.isEnding else { return }
            if !result.contains(leaf.documentID) { result.append(leaf.documentID) }
        }
        guard !documentIDs.isEmpty else {
            currentLeafID = leaves[0].id
            return
        }
        let documentIndex = min(preferredDocumentIndex, max(0, documentIDs.count - 1))
        let targetID = documentIDs[documentIndex]
        let target = leaves.first(where: { $0.documentID == targetID }) ?? leaves[0]
        currentLeafID = target.id
        rememberPosition(for: target.id, in: leaves)
    }

    private func rememberPosition(for leafID: String?, in leaves: [FolioLeaf]) {
        guard let leafID, let leaf = leaves.first(where: { $0.id == leafID }) else { return }
        if leaf.isInterstitial,
           let index = leaves.firstIndex(where: { $0.id == leafID }),
           let neighboringPage = leaves.dropFirst(index + 1).first(where: {
               !$0.isInterstitial && !$0.isEnding
           }) ?? leaves[..<index].last(where: {
               !$0.isInterstitial && !$0.isEnding
           }) {
            readingPosition = FolioReadingPosition(
                documentID: neighboringPage.documentID,
                textOffset: neighboringPage.textRange.lowerBound
            )
            let documentIDs = leaves.reduce(into: [String]()) { result, candidate in
                guard !candidate.isInterstitial, !candidate.isEnding else { return }
                if !result.contains(candidate.documentID) { result.append(candidate.documentID) }
            }
            preferredDocumentIndex = documentIDs.firstIndex(of: neighboringPage.documentID) ?? 0
            return
        }
        readingPosition = FolioReadingPosition(
            documentID: leaf.documentID,
            textOffset: leaf.textRange.lowerBound
        )

        let documentIDs = leaves.reduce(into: [String]()) { result, candidate in
            guard !candidate.isInterstitial, !candidate.isEnding else { return }
            if !result.contains(candidate.documentID) { result.append(candidate.documentID) }
        }
        preferredDocumentIndex = documentIDs.firstIndex(of: leaf.documentID) ?? 0
    }
}

// MARK: - The physical Book

/// What remains visible beneath an open leaf: leather at the fore-edge, a
/// stitched hinge, page-block lines, and the monthly coat waiting underneath.
private struct FolioBookBoard: View {
    let cover: PagesRisingMonthlyCover
    var isOpenFlat: Bool = false

    var body: some View {
        if isOpenFlat {
            // Both boards lying out from the spine: the inside front cover on
            // the left, hinge to the spine and worn corners outward, the
            // inside back cover on the right. The leaves cover all but their
            // squares. `InsideFrontCover` is laid out to meet the back board
            // exactly — same head and tail, its hinge levelled and running to
            // the spine edge — so it needs no trimming here.
            HStack(spacing: 0) {
                Image("InsideFrontCover")
                    .resizable()
                openBoard
            }
            .shadow(color: .black.opacity(0.55), radius: 18, x: 5, y: 12)
        } else {
            board
                .shadow(color: .black.opacity(0.55), radius: 18, x: 5, y: 12)
        }
    }

    /// The photograph is a back board seen from inside a book lying open, so
    /// past its hinge it shows a sliver of the front board, rising above the
    /// head, and its hinge stands a little proud of the board. Two of those
    /// meeting at the spine made a peak in the middle of the open Book. Lying
    /// flat, each board starts where its head runs level (column 108 of 1024).
    private static let hingeSliver: CGFloat = 108.0 / 1024.0

    private var openBoard: some View {
        GeometryReader { proxy in
            let trim = proxy.size.width * Self.hingeSliver / (1 - Self.hingeSliver)
            Image("InsideBackCover")
                .resizable()
                .frame(width: proxy.size.width + trim, height: proxy.size.height)
                .offset(x: -trim)
        }
        .clipped()
    }

    private var board: some View {
        ZStack {
            // The real thing: a photographed cover, with its own boards, gold
            // tooling, hinge and worn corners, and its own cut-out shape in the
            // alpha channel.
            //
            // Everything painted here before failed the same way. A fill plus
            // gradients is a rectangle of colour and reads as one, and the
            // layers carried blend modes — which composite against whatever is
            // behind the view, and behind the boards is the room. That is how a
            // cover ends up looking like a film with the night showing through.
            // An opaque photograph can do neither.
            //
            // Nothing is drawn on top of it. The dashed rule, the stitched
            // hinge, the edge stroke and the wear gradients all existed to fake
            // what this image already has.
            Image("InsideBackCover")
                .resizable()
                .scaledToFill()
        }
        // The image is already a whole cover, so nothing is laid over it: no
        // stitched hinge, no dashed rule, no painted edge, no wear gradients.
        // Each of those existed to imitate something this photograph has, and
        // stacking them on top only fought it. The shadow stays, because that
        // belongs to the room rather than to the cover.
        .clipped()
    }
}

/// Where two leaves meet at the spine. The paper curves down into the
/// binding, so the gutter is the darkest part of an open book.
private struct FolioSpreadGutter: View {
    var body: some View {
        LinearGradient(
            stops: [
                .init(color: .clear, location: 0),
                .init(color: .black.opacity(0.10), location: 0.34),
                .init(color: .black.opacity(0.30), location: 0.5),
                .init(color: .black.opacity(0.10), location: 0.66),
                .init(color: .clear, location: 1)
            ],
            startPoint: .leading,
            endPoint: .trailing
        )
        .blendMode(.multiply)
    }
}

/// The leaves beneath the one being read. Their uneven fore-edge and bottom
/// signatures make the page sit on a book block instead of floating over a
/// cover illustration.
private struct FolioLeafBlock: View {
    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .topLeading) {
                ForEach(Array((0..<5).reversed()), id: \.self) { index in
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [
                                    Color(red: 0.89, green: 0.81, blue: 0.64),
                                    Color(red: 0.72, green: 0.62, blue: 0.46)
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .overlay {
                            RoundedRectangle(cornerRadius: 9, style: .continuous)
                                .stroke(BookPalette.ink.opacity(0.09), lineWidth: 0.6)
                        }
                        .frame(
                            width: proxy.size.width - CGFloat(4 - index) * 0.7,
                            height: proxy.size.height - CGFloat(4 - index) * 0.55
                        )
                        .offset(
                            x: CGFloat(index) * 0.75,
                            y: CGFloat(index) * 0.65
                        )
                }

                // Held to the block before it is clipped. `scaledToFill` makes
                // the image's own frame larger than the block, and a clip
                // applied to that frame clips nothing: the fibre is a tall
                // 4:5 photograph, so across a two-leaf spread it hung six
                // hundred points below the Book as a grey slab — 11% multiply
                // over the night is what the old fore-edge film was made of.
                Image("ParchmentFiber")
                    .resizable()
                    .scaledToFill()
                    .frame(width: proxy.size.width, height: proxy.size.height)
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    .opacity(0.11)
                    .blendMode(.multiply)

                Canvas { context, size in
                    var foreEdge = Path()
                    for y in stride(from: CGFloat(5), through: size.height - 5, by: 4.5) {
                        let inset = Int(y / 4.5).isMultiple(of: 3) ? CGFloat(1.5) : 0
                        foreEdge.move(to: CGPoint(x: inset, y: y))
                        foreEdge.addLine(to: CGPoint(x: size.width, y: y + 0.25))
                    }
                    context.stroke(
                        foreEdge,
                        with: .color(BookPalette.ink.opacity(0.14)),
                        lineWidth: 0.45
                    )
                }
                .frame(width: 13)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
                .padding(.vertical, 7)

                Canvas { context, size in
                    var signatures = Path()
                    for x in stride(from: CGFloat(8), through: size.width - 8, by: 14) {
                        signatures.move(to: CGPoint(x: x, y: 0))
                        signatures.addLine(to: CGPoint(x: x + 1, y: size.height))
                    }
                    context.stroke(
                        signatures,
                        with: .color(BookPalette.ink.opacity(0.10)),
                        lineWidth: 0.5
                    )
                }
                .frame(height: 8)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .padding(.horizontal, 10)
            }
            .shadow(color: .black.opacity(0.24), radius: 5, x: 2, y: 4)
        }
    }
}

/// The visible handles of loose Share Sheet keeps. This layer sits below the
/// active leaf and below the closed cover, so the Book itself masks everything
/// except the portions that physically escape the block.
private struct FolioEphemeraRail: View {
    let artifacts: [FolioEphemeraArtifact]
    let leafSize: CGSize

    var body: some View {
        let visible = Array(artifacts.prefix(3))
        ZStack(alignment: .topLeading) {
            ForEach(visible.indices, id: \.self) { index in
                FolioEphemeraPeek(artifact: visible[index])
                    .frame(
                        width: index == 1 ? 116 : 96,
                        height: index == 1 ? 48 : 58
                    )
                    .rotationEffect(.degrees(rotation(for: visible[index], at: index)))
                    .position(position(for: index))
                    .zIndex(Double(index))
            }
        }
    }

    private func position(for index: Int) -> CGPoint {
        switch index {
        case 0:
            return CGPoint(x: leafSize.width * 0.66, y: -4)
        case 1:
            return CGPoint(x: leafSize.width + 28, y: leafSize.height * 0.42)
        default:
            return CGPoint(x: leafSize.width * 0.28, y: -7)
        }
    }

    private func rotation(for artifact: FolioEphemeraArtifact, at index: Int) -> Double {
        let magnitude = Double(abs(artifact.seed % 5)) * 0.55 + 1.2
        return (artifact.seed + index).isMultiple(of: 2) ? magnitude : -magnitude
    }
}

private struct FolioEphemeraPeek: View {
    let artifact: FolioEphemeraArtifact

    var body: some View {
        ZStack {
            DeckledPaperScrapShape(seed: artifact.seed, amplitude: 1.2)
                .fill(paperColor)

            if artifact.kind == .image,
               let imagePath = artifact.imagePath,
               let image = BookRenderedImageCache.shared.image(for: imagePath) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .saturation(0.88)
                    .padding(6)
            } else {
                VStack(spacing: 5) {
                    ForEach(0..<3, id: \.self) { index in
                        Rectangle()
                            .fill(inkColor.opacity(index == 0 ? 0.40 : 0.22))
                            .frame(height: index == 0 ? 2 : 1)
                    }
                }
                .padding(.horizontal, 14)
            }
        }
        .clipShape(DeckledPaperScrapShape(seed: artifact.seed, amplitude: 1.2))
        .overlay {
            DeckledPaperScrapShape(seed: artifact.seed, amplitude: 1.2)
                .stroke(inkColor.opacity(0.24), lineWidth: 0.8)
        }
        .shadow(color: .black.opacity(0.30), radius: 5, x: 1, y: 4)
    }

    private var paperColor: Color {
        switch artifact.kind {
        case .image: return Color(red: 0.94, green: 0.91, blue: 0.84)
        case .link: return Color(red: 0.88, green: 0.82, blue: 0.68)
        case .text: return Color(red: 0.90, green: 0.89, blue: 0.77)
        case .file: return Color(red: 0.82, green: 0.84, blue: 0.76)
        case .mixed: return Color(red: 0.88, green: 0.80, blue: 0.72)
        }
    }

    private var inkColor: Color {
        artifact.kind == .link ? BookPalette.violet : BookPalette.ink
    }
}

private struct FolioLeatherHinge: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [.black.opacity(0.58), .black.opacity(0.12), .black.opacity(0.46)],
                startPoint: .leading,
                endPoint: .trailing
            )

            VStack(spacing: 16) {
                ForEach(0..<18, id: \.self) { _ in
                    Circle()
                        .fill(BookPalette.lampGold.opacity(0.34))
                        .frame(width: 2.5, height: 2.5)
                }
            }
        }
    }
}

/// The cover drags a soft pool of darkness across the first leaf while it
/// turns. Its opacity is zero at both resting positions; making the progress
/// animatable preserves the shadow in the middle of the journey.
private struct FolioCoverPassingShadow: View, Animatable {
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        GeometryReader { proxy in
            let passage = max(0, sin(.pi * progress))
            let shadowWidth = proxy.size.width * 0.72

            LinearGradient(
                colors: [
                    .clear,
                    .black.opacity(Double(0.34 * passage)),
                    .black.opacity(Double(0.16 * passage)),
                    .clear
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(width: shadowWidth)
            .offset(x: (-shadowWidth * 0.62) + (proxy.size.width * 0.72 * progress))
            .blendMode(.multiply)
        }
    }
}

/// The closed state deliberately uses the same title hierarchy as the monthly
/// website proof, but gives it a handled field-journal body: leather, stitches,
/// brass guards, a pressed sprig, and one grimoire sigil that has no business
/// being embossed on ordinary stationery.
struct FolioMonthlyCoverView: View {
    let cover: PagesRisingMonthlyCover

    private var usesParchmentTitleField: Bool {
        cover.artworkAssetName == "BoundVolumeCoverWeatherCabinet"
            || cover.artworkAssetName == "BoundVolumeCoverLabyrinthOfStories"
    }

    private var titleInk: Color {
        usesParchmentTitleField
            ? Color(red: 0.12, green: 0.10, blue: 0.08)
            : Color(red: 0.98, green: 0.93, blue: 0.82)
    }

    private var secondaryInk: Color {
        usesParchmentTitleField
            ? Color(red: 0.22, green: 0.17, blue: 0.12)
            : Color(red: 0.96, green: 0.89, blue: 0.76)
    }

    private var coverGold: Color {
        usesParchmentTitleField
            ? Color(red: 0.43, green: 0.28, blue: 0.10)
            : BookPalette.lampGold
    }

    private var displayTitle: String {
        if usesParchmentTitleField, cover.title == "The Labyrinth of Stories" {
            return "The Labyrinth\nof Stories"
        }
        if usesParchmentTitleField, cover.title == "Pages Still Rising" {
            return "Pages Still\nRising"
        }
        return cover.title
    }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.12, green: 0.23, blue: 0.17),
                            Color(red: 0.075, green: 0.09, blue: 0.075),
                            Color(red: 0.18, green: 0.08, blue: 0.16)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            if let artwork = cover.artworkAssetName {
                if cover.artworkIncludesCoverMatter {
                    // Some official plates arrive as complete covers, with
                    // their lettering already pressed into the artwork. Wear
                    // that cover whole; do not typeset a second title over it.
                    Image(artwork)
                        .resizable()
                        .scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                } else if usesParchmentTitleField {
                    // These plates are 1875 x 2775 while the phone folio is
                    // deliberately narrower. Fill-cropping removes story from
                    // their edges: the cabinet doors or the maze entrances.
                    // Preserve the whole commissioned plate and let the leather
                    // beneath it act as a dark mounting mat where ratios differ.
                    Image(artwork)
                        .resizable()
                        .scaledToFit()
                        .saturation(0.94)
                        .contrast(1.02)
                        .overlay {
                            LinearGradient(
                                colors: [.black.opacity(0.02), .black.opacity(0.14)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        }
                        .opacity(0.98)
                        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                } else {
                    // Keep the full cover illustration, including October's
                    // ornamental border, inside the folio's dimensions.
                    Image(artwork)
                        .resizable()
                        .scaledToFit()
                        .saturation(0.76)
                        .contrast(1.10)
                        .overlay {
                            LinearGradient(
                                colors: [.black.opacity(0.12), .black.opacity(0.48)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        }
                        .opacity(0.80)
                        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                }
            }

            Image("ParchmentFiber")
                .resizable()
                .scaledToFill()
                .opacity(cover.artworkIncludesCoverMatter ? 0 : 0.16)
                .blendMode(.softLight)
                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))

            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .stroke(BookPalette.lampGold.opacity(0.58), lineWidth: 1)
                .padding(12)
                .opacity(cover.artworkIncludesCoverMatter ? 0 : 1)

            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .stroke(
                    BookPalette.lampGold.opacity(0.32),
                    style: StrokeStyle(lineWidth: 1, dash: [2, 5])
                )
                .padding(18)
                .opacity(cover.artworkIncludesCoverMatter ? 0 : 1)

            if !cover.artworkIncludesCoverMatter {
                VStack(spacing: 9) {
                Text(cover.imprint.uppercased())
                    .font(.system(size: 10, weight: .black, design: .serif))
                    .tracking(2.0)
                    .foregroundStyle(titleInk)

                Text("FOR \(cover.readerName.uppercased())")
                    .font(.system(size: 9, weight: .bold, design: .serif))
                    .tracking(1.35)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.68)
                    .foregroundStyle(secondaryInk.opacity(0.88))
                    .padding(.horizontal, 50)

                Text(cover.monthLine.uppercased())
                    .font(.system(size: 9, weight: .bold))
                    .tracking(1.6)
                    .foregroundStyle(coverGold)

                Image(systemName: "sparkles")
                    .font(.system(size: 17, weight: .light))
                    .foregroundStyle(coverGold.opacity(0.92))
                    .padding(.vertical, 2)

                Text(displayTitle)
                    .font(.system(size: usesParchmentTitleField ? 23 : 30, weight: .bold, design: .serif))
                    .textCase(.uppercase)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.62)
                    .lineLimit(3)
                    .lineSpacing(usesParchmentTitleField ? -1 : -2)
                    .foregroundStyle(titleInk)
                    .shadow(
                        color: usesParchmentTitleField ? .white.opacity(0.40) : .black.opacity(0.62),
                        radius: usesParchmentTitleField ? 1 : 3,
                        y: usesParchmentTitleField ? 0 : 2
                    )
                    .padding(.horizontal, usesParchmentTitleField ? 54 : 38)

                Text(cover.subtitle)
                    .font(.system(.caption, design: .serif).italic().weight(.semibold))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .foregroundStyle(secondaryInk.opacity(0.90))
                    .padding(.horizontal, 46)

                Text(cover.dateLine.uppercased())
                    .font(.system(size: 9, weight: .bold))
                    .tracking(1.45)
                    .foregroundStyle(coverGold)

                Text(cover.footerLine)
                    .font(.system(size: 9, weight: .semibold, design: .serif))
                    .foregroundStyle(secondaryInk.opacity(usesParchmentTitleField ? 0.76 : 0.68))
                }
                .padding(.vertical, 46)
            }

            if !cover.artworkIncludesCoverMatter && !usesParchmentTitleField {
                MarginaliaImage(name: "MarginaliaLavender", width: 82, opacity: 0.30)
                    .rotationEffect(.degrees(-13))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                    .padding(.leading, 20)
                    .padding(.bottom, 28)
                    .accessibilityHidden(true)

                MarginaliaImage(name: "MarginaliaCompass", width: 90, opacity: 0.20)
                    .rotationEffect(.degrees(8))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .padding(.top, 24)
                    .padding(.trailing, 20)
                    .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .leading) {
            FolioLeatherHinge()
                .frame(width: 24)
                .opacity(0.92)
        }
        .overlay(alignment: .topLeading) { FolioBrassCorner().frame(width: 48, height: 48) }
        .overlay(alignment: .topTrailing) { FolioBrassCorner().frame(width: 48, height: 48).rotationEffect(.degrees(90)) }
        .overlay(alignment: .bottomTrailing) { FolioBrassCorner().frame(width: 48, height: 48).rotationEffect(.degrees(180)) }
        .overlay(alignment: .bottomLeading) { FolioBrassCorner().frame(width: 48, height: 48).rotationEffect(.degrees(270)) }
        .overlay(alignment: .trailing) {
            Capsule(style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [Color(red: 0.20, green: 0.08, blue: 0.10), Color.black.opacity(0.72)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: 22, height: 70)
                .overlay { Capsule().stroke(BookPalette.lampGold.opacity(0.42), lineWidth: 1) }
                .offset(x: 9)
        }
        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .stroke(.black.opacity(0.52), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.58), radius: 22, x: 4, y: 14)
        .contentShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(cover.title), for \(cover.readerName)")
    }
}

/// The Book going to find something in another part of itself.
///
/// Not a transition between screens: a burst of leaves turns past the reader,
/// the destination changes while they are covered, and the Book settles on
/// what was asked for. Animatable, so the whole flight interpolates from one
/// `progress` value instead of re-evaluating the folio's body per frame.
private struct FolioRiffle: View, Animatable {
    var progress: CGFloat
    var isReversed: Bool

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    /// Enough leaves to read as travel, few enough to stay cheap. Each one is
    /// a plain shape; the only text is the ghost ruling drawn into it.
    private static let leafCount = 9

    /// How much of the whole flight a single leaf occupies. The leftover time
    /// is what staggers them, so leaves overlap rather than march in file.
    private static let leafSpan: Double = 0.42

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                ForEach(0..<Self.leafCount, id: \.self) { index in
                    let stagger = Double(index) / Double(Self.leafCount)
                    let started = stagger * (1 - Self.leafSpan)
                    let raw = (Double(progress) - started) / Self.leafSpan
                    let local = min(1, max(0, raw))
                    // A leaf that has not lifted yet, or has already fallen,
                    // must not paint: otherwise the stack reads as a smear.
                    let isFlying = raw > 0.05 && raw < 0.98
                    let turn = isReversed ? (1 - local) : local

                    riffleLeaf(size: proxy.size, turn: turn, index: index)
                        .rotation3DEffect(
                            .degrees(-172 * turn),
                            axis: (x: 0, y: 1, z: 0),
                            anchor: .leading,
                            perspective: 0.58
                        )
                        // Real paper bows as it passes overhead.
                        .scaleEffect(
                            x: 1,
                            y: 1 - (0.020 * sin(.pi * turn)),
                            anchor: .leading
                        )
                        .opacity(isFlying ? 1 : 0)
                        .zIndex(turn)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func riffleLeaf(size: CGSize, turn: Double, index: Int) -> some View {
        // A page catches the lamp as it comes up, then falls into its own
        // shadow on the way down.
        let lift = sin(.pi * turn)

        return ZStack {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.93, green: 0.87, blue: 0.72),
                            Color(red: 0.84, green: 0.75, blue: 0.58)
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )

            Image("ParchmentFiber")
                .resizable()
                .scaledToFill()
                .opacity(0.16)
                .blendMode(.multiply)

            // Faint ruling, so the leaves read as pages with writing on them
            // rather than blank card stock.
            Canvas { context, canvasSize in
                var ruling = Path()
                let inset = canvasSize.width * 0.16
                for y in stride(from: canvasSize.height * 0.22, to: canvasSize.height * 0.86, by: 13) {
                    let ragged = (Int(y) % 3 == 0) ? canvasSize.width * 0.22 : 0
                    ruling.move(to: CGPoint(x: inset, y: y))
                    ruling.addLine(to: CGPoint(x: canvasSize.width - inset - ragged, y: y))
                }
                context.stroke(
                    ruling,
                    with: .color(BookPalette.ink.opacity(0.13)),
                    lineWidth: 1.1
                )
            }

            // The lamp catch, brightest as the leaf stands upright.
            LinearGradient(
                colors: [
                    .white.opacity(0.20 * lift),
                    .clear,
                    .black.opacity(0.30 * lift)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
            .blendMode(.overlay)

            // Its own shadow deepens as it turns away from the reader.
            Color.black.opacity(0.34 * turn)

            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(BookPalette.ink.opacity(0.16), lineWidth: 0.7)
        }
        .frame(
            width: size.width - CGFloat(index % 3) * 1.1,
            height: size.height - CGFloat(index % 2) * 1.4
        )
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .compositingGroup()
        .shadow(color: .black.opacity(0.42 * lift), radius: 12 * lift, x: 10 * lift, y: 5)
    }
}

/// The Book's own contents leaf: printed matter, not a menu. Every entry is a
/// destination `ContentView` already owns, so this leaf never invents a second
/// router — it only gives the Book somewhere to print its own divisions.
private struct FolioContentsPresentation: View {
    let entries: () -> [PagesRisingContentsEntry]
    let isSpread: Bool
    let showsBack: Bool
    let pageSize: CGSize
    let onClose: () -> Void
    let onSelect: (PagesRisingContentsEntry) -> Void

    var body: some View {
        // SwiftUI evaluates this child after ContentView/folio construction
        // returns. Resolving the full directory on that ancestor stack
        // overflowed it when Keep left the Book open to its Contents.
        let resolvedEntries = entries()
        Group {
            if isSpread {
                FolioContentsSpread(
                    entries: resolvedEntries, showsBack: showsBack, pageSize: pageSize,
                    onClose: onClose, onSelect: onSelect
                )
            } else {
                FolioContentsLeaf(
                    entries: resolvedEntries, showsBack: showsBack,
                    onClose: onClose, onSelect: onSelect
                )
                .frame(width: pageSize.width)
            }
        }
    }
}

/// Capture and Place as leaves of the Book rather than cards drawn out of it.
/// Place is the map pasted inside the front board, before the Contents;
/// Capture is the first of the Notes at the back, after the last reading leaf.
/// Lying open across a spread, the drawing takes the left-hand page and the
/// doors the right.
private struct FolioSealLeafPresentation: View {
    let kind: JournalSealLeafKind
    let isSpread: Bool
    let pageSize: CGSize
    let canRequestWeather: Bool
    let onBack: () -> Void
    let onSelect: (JournalSealChoice) -> Void

    var body: some View {
        if isSpread {
            HStack(spacing: 0) {
                FolioSealPlateLeaf(kind: kind)
                    .environment(\.folioLeafIsVerso, true)
                    .frame(width: pageSize.width)
                FolioSealLeaf(
                    kind: kind, showsDrawing: false, canRequestWeather: canRequestWeather,
                    onBack: onBack, onSelect: onSelect
                )
                .frame(width: pageSize.width)
            }
        } else {
            FolioSealLeaf(
                kind: kind, showsDrawing: true, canRequestWeather: canRequestWeather,
                onBack: onBack, onSelect: onSelect
            )
            .frame(width: pageSize.width)
        }
    }
}

private struct FolioSealLeaf: View {
    let kind: JournalSealLeafKind
    /// A single leaf carries its own drawing faintly under the doors; a
    /// spread gives the drawing its own page instead.
    let showsDrawing: Bool
    let canRequestWeather: Bool
    let onBack: () -> Void
    let onSelect: (JournalSealChoice) -> Void

    @AccessibilityFocusState private var headingIsFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header

            ScrollView {
                VStack(spacing: 10) {
                    ForEach(kind.choices) { choice in
                        JournalSealChoiceRow(
                            choice: choice,
                            isEnabled: choice != .weather || canRequestWeather,
                            action: {
                                BookFeedback.play(.tap)
                                onSelect(choice)
                            }
                        )
                    }
                }
                .padding(.leading, 34)
                .padding(.top, 14)
                .padding(.bottom, 8)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)

            footer
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background {
            if showsDrawing {
                FolioSealLeafDrawing(kind: kind, scale: .margin)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .parchmentSurface(accent: BookPalette.lampGold, isActive: true)
        .overlay(alignment: .leading) {
            FolioOpenLeafBinding(tint: BookPalette.lampGold)
                .frame(width: 31)
                .padding(.vertical, 8)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .onAppear { headingIsFocused = true }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(kind.runningHead)
                    .font(.system(size: 12, weight: .black, design: .serif))
                    .tracking(3.2)
                    .foregroundStyle(LeafInk.gold)
                Text(kind.title)
                    .font(.system(.title3, design: .serif).weight(.black))
                    .foregroundStyle(BookPalette.ink)
                Text(kind.aside)
                    .font(.system(size: 12, design: .serif))
                    .italic()
                    .foregroundStyle(BookPalette.ink.opacity(0.80))
            }
            Spacer(minLength: 8)
            JournalFieldDrawing(motif: kind.motif)
                .frame(width: 38, height: 38)
                .foregroundStyle(BookPalette.lampGold)
                .accessibilityHidden(true)
        }
        .padding(.leading, 34)
        .padding(.bottom, 11)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(BookPalette.lampGold.opacity(0.34))
                .frame(height: 1)
                .padding(.leading, 34)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .accessibilityFocused($headingIsFocused)
    }

    private var footer: some View {
        Button(action: onBack) {
            HStack(spacing: 7) {
                Image(systemName: kind == .place ? "arrow.uturn.forward" : "arrow.uturn.backward")
                    .font(.system(size: 10, weight: .bold))
                Text("Back to the open leaf")
                    .font(.system(size: 11, weight: .semibold, design: .serif))
            }
            .foregroundStyle(BookPalette.ink.opacity(0.62))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Close \(kind.title) and return to the open leaf")
        .padding(.top, 10)
        .padding(.leading, 34)
    }
}

/// The left-hand page of a spread opened to Capture or Place: nothing but
/// the drawing, and a line about why it is there.
private struct FolioSealPlateLeaf: View {
    let kind: JournalSealLeafKind

    private var caption: String {
        kind == .place
            ? "Pasted in before anything else, so I can't get lost in myself."
            : "Blank at the back, for whatever you bring me from out there."
    }

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            Text(caption)
                .font(.system(size: 13, design: .serif))
                .italic()
                .foregroundStyle(BookPalette.ink.opacity(0.58))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 44)
                .padding(.bottom, 28)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            FolioSealLeafDrawing(kind: kind, scale: .plate)
                .accessibilityHidden(true)
        }
        .parchmentSurface(accent: BookPalette.lampGold, isActive: true)
        .overlay(alignment: .trailing) {
            FolioOpenLeafBinding(tint: BookPalette.lampGold)
                .frame(width: 31)
                .padding(.vertical, 8)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

/// What is printed on the paper itself. The endpaper is a walked map — a
/// dotted way between three marks, hills, water, and the compass rose. The
/// Notes are ruled, with a margin, and the moth that came in on the paper.
private struct FolioSealLeafDrawing: View {
    enum Scale { case margin, plate }
    let kind: JournalSealLeafKind
    let scale: Scale

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            switch kind {
            case .place:
                FolioEndpaperMapInk()
                    .foregroundStyle(BookPalette.ink.opacity(scale == .plate ? 0.34 : 0.13))
            case .capture:
                FolioNotesRules(hasMargin: true)
            }
            JournalFieldDrawing(motif: kind.motif)
                .frame(width: scale == .plate ? 150 : 118, height: scale == .plate ? 150 : 118)
                .foregroundStyle(BookPalette.ink.opacity(scale == .plate ? 0.30 : 0.12))
                .padding(.trailing, scale == .plate ? 52 : 22)
                .padding(.bottom, scale == .plate ? 96 : 54)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct FolioEndpaperMapInk: View {
    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: w * x, y: h * y) }

            let marks = [point(0.22, 0.80), point(0.54, 0.52), point(0.76, 0.22)]
            var trail = Path()
            trail.move(to: marks[0])
            trail.addCurve(to: marks[1], control1: point(0.44, 0.88), control2: point(0.28, 0.58))
            trail.addCurve(to: marks[2], control1: point(0.84, 0.48), control2: point(0.58, 0.26))
            context.stroke(trail, with: .foreground, style: StrokeStyle(lineWidth: 1.1, lineCap: .round, dash: [1.5, 5]))

            var ink = Path()
            for mark in marks {
                ink.move(to: CGPoint(x: mark.x - 5, y: mark.y - 5))
                ink.addLine(to: CGPoint(x: mark.x + 5, y: mark.y + 5))
                ink.move(to: CGPoint(x: mark.x + 5, y: mark.y - 5))
                ink.addLine(to: CGPoint(x: mark.x - 5, y: mark.y + 5))
            }
            // Hills, kept below the running head.
            for (x, y, s) in [(0.30, 0.38, 1.0), (0.40, 0.35, 1.3), (0.50, 0.39, 0.9), (0.34, 0.48, 0.8)] {
                let base = point(x, y)
                let r = 11 * s
                ink.move(to: CGPoint(x: base.x - r, y: base.y + r * 0.6))
                ink.addLine(to: CGPoint(x: base.x, y: base.y - r * 0.6))
                ink.addLine(to: CGPoint(x: base.x + r, y: base.y + r * 0.6))
            }
            // Water in the lower corner.
            for row in 0..<3 {
                let y = h * 0.62 + CGFloat(row) * 9
                let x0 = w * 0.66 + CGFloat(row) * 6
                ink.move(to: CGPoint(x: x0, y: y))
                for step in 0..<4 {
                    let x = x0 + CGFloat(step) * 12
                    ink.addQuadCurve(to: CGPoint(x: x + 12, y: y), control: CGPoint(x: x + 6, y: y - 4))
                }
            }
            context.stroke(ink, with: .foreground, style: StrokeStyle(lineWidth: 1.05, lineCap: .round, lineJoin: .round))
        }
    }
}

private struct FolioNotesRules: View {
    let hasMargin: Bool

    var body: some View {
        Canvas { context, size in
            var rules = Path()
            var y: CGFloat = 104
            while y < size.height - 20 {
                rules.move(to: CGPoint(x: 22, y: y))
                rules.addLine(to: CGPoint(x: size.width - 16, y: y))
                y += 27
            }
            context.stroke(rules, with: .color(Color(red: 0.34, green: 0.45, blue: 0.58).opacity(0.17)), lineWidth: 0.7)
            guard hasMargin else { return }
            var margin = Path()
            margin.move(to: CGPoint(x: 52, y: 0))
            margin.addLine(to: CGPoint(x: 52, y: size.height))
            context.stroke(margin, with: .color(Color(red: 0.62, green: 0.22, blue: 0.20).opacity(0.20)), lineWidth: 0.8)
        }
    }
}

private struct FolioContentsLeaf: View {
    let entries: [PagesRisingContentsEntry]
    let showsBack: Bool
    let onClose: () -> Void
    let onSelect: (PagesRisingContentsEntry) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var expandedSections: Set<String> = []

    private static let expandableSections: Set<String> = [
        "The Wonder Compass Book", "Magic", "The Cast", "Binding and Copies", "Index of Pages"
    ]

    private var sections: [String] {
        entries.reduce(into: []) { result, entry in
            if result.last != entry.section { result.append(entry.section) }
        }
    }


    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header

            ScrollViewReader { scroller in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(sections, id: \.self) { section in
                            sectionHeading(section)
                                .id("contents-section-\(section)")

                            if !Self.expandableSections.contains(section) || expandedSections.contains(section) {
                                ForEach(entries.filter { $0.section == section }) { entry in
                                    FolioContentsRow(
                                        entry: entry,
                                        action: { onSelect(entry) }
                                    )
                                    .padding(.leading, Self.expandableSections.contains(section) ? 12 : 0)
                                    .id(entry.id)

                                    if entry.id != entries.last?.id {
                                        Rectangle()
                                            .fill(BookPalette.ink.opacity(0.10))
                                            .frame(height: 0.7)
                                            .padding(.leading, Self.expandableSections.contains(section) ? 46 : 34)
                                    }
                                }
                            }
                        }
                    }
                }
                .scrollIndicators(.hidden)
                .onAppear {
                    // A book with a crack in its spine lands on the crack. The
                    // contents leaf does the same thing, without announcing it
                    // and without moving the row out of its printed order.
                    guard let worn = entries.first(where: { $0.wear.fallsOpen }) else { return }
                    expandedSections.insert(worn.section)
                    // Reveal the gathering before asking the scroller for its
                    // row, which may have been tucked inside a closed section.
                    DispatchQueue.main.async {
                        scroller.scrollTo(worn.id, anchor: .center)
                    }
                }
            }

            footer
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .parchmentSurface(accent: BookPalette.lampGold, isActive: true)
        .overlay(alignment: .leading) {
            FolioOpenLeafBinding(tint: BookPalette.lampGold)
                .frame(width: 31)
                .padding(.vertical, 8)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder
    private func sectionHeading(_ section: String) -> some View {
        if Self.expandableSections.contains(section) {
            Button {
                BookFeedback.play(.select)
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) {
                    if expandedSections.contains(section) {
                        expandedSections.remove(section)
                    } else {
                        expandedSections.insert(section)
                    }
                }
            } label: {
                HStack(spacing: 10) {
                    Text(section)
                        .font(.system(size: 15, weight: .semibold, design: .serif))
                    Spacer(minLength: 8)
                    Image(systemName: expandedSections.contains(section) ? "chevron.down" : "chevron.right")
                        .font(.system(size: 10, weight: .bold))
                }
                .foregroundStyle(BookPalette.ink)
                .padding(.leading, 34)
                .padding(.vertical, 12)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(section)
            .accessibilityValue(expandedSections.contains(section) ? "Expanded" : "Collapsed")
            .accessibilityHint(expandedSections.contains(section) ? "Hide the entries in this section" : "Show the entries in this section")
        } else {
            Text(section)
                .font(.system(size: 11, weight: .bold, design: .serif))
                .foregroundStyle(LeafInk.gold)
                .padding(.leading, 34)
                .padding(.top, 16)
                .padding(.bottom, 4)
                .accessibilityAddTraits(.isHeader)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("CONTENTS")
                .font(.system(size: 12, weight: .black, design: .serif))
                .tracking(3.2)
                .foregroundStyle(LeafInk.gold)

            Text("What this Book is currently made of.")
                .font(.system(size: 12, design: .serif))
                .italic()
                .foregroundStyle(BookPalette.ink.opacity(0.76))
        }
        .padding(.leading, 34)
        .padding(.bottom, 11)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(BookPalette.lampGold.opacity(0.34))
                .frame(height: 1)
                .padding(.leading, 34)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private var footer: some View {
        Group {
            if showsBack {
                Button(action: onClose) {
                    HStack(spacing: 7) {
                        Image(systemName: "arrow.uturn.backward")
                            .font(.system(size: 10, weight: .bold))
                        Text("Back to the open leaf")
                            .font(.system(size: 11, weight: .semibold, design: .serif))
                    }
                    .foregroundStyle(BookPalette.ink.opacity(0.82))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close the contents and return to the open leaf")
            } else {
                Text("No loose Page is tapping tonight. The rest of me is still here.")
                    .font(.system(size: 11, design: .serif))
                    .italic()
                    .foregroundStyle(BookPalette.ink.opacity(0.52))
            }
        }
        .padding(.top, 10)
        .padding(.leading, 34)
    }
}

/// The contents of a Book lying open, set on real pages: as many as its
/// lines need, two to an opening, turned at the outer corners. Nothing
/// scrolls — a printed contents never does. Opening a gathering sets the
/// pages again, and the Book turns to wherever that gathering now falls.
private struct FolioContentsSpread: View {
    let entries: [PagesRisingContentsEntry]
    let showsBack: Bool
    let pageSize: CGSize
    let onClose: () -> Void
    let onSelect: (PagesRisingContentsEntry) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var expandedSections: Set<String> = []
    @State private var spreadIndex = 0
    @State private var didLandOnWear = false

    private static let expandableSections: Set<String> = [
        "The Wonder Compass Book", "Magic", "The Cast", "Binding and Copies", "Index of Pages"
    ]

    private enum Line: Identifiable {
        case heading(String)
        case entry(PagesRisingContentsEntry)

        var id: String {
            switch self {
            case .heading(let section): return "heading:\(section)"
            case .entry(let entry): return "entry:\(entry.id)"
            }
        }
    }

    private var sections: [String] {
        entries.reduce(into: []) { result, entry in
            if result.last != entry.section { result.append(entry.section) }
        }
    }

    private var lines: [Line] {
        sections.flatMap { section -> [Line] in
            let open = !Self.expandableSections.contains(section) || expandedSections.contains(section)
            return [.heading(section)]
                + (open ? entries.filter { $0.section == section }.map(Line.entry) : [])
        }
    }

    /// Printed heights, measured from the rows as they are set: a little
    /// generous, so a page is never asked to hold more than it can.
    private func height(of line: Line) -> CGFloat {
        switch line {
        case .heading(let section):
            return Self.expandableSections.contains(section) ? 43 : 31
        case .entry(let entry):
            let detailLines = entry.detail.isEmpty
                ? 0
                : max(1, Int(ceil(Double(entry.detail.count) / Double(max(30, (pageSize.width - 150) / 5.6)))))
            return 20 + 19 + CGFloat(detailLines) * 14 + 1
        }
    }

    private var pages: [[Line]] {
        let capacity = max(160, pageSize.height - 32 - 52 - 44)
        var pages: [[Line]] = [[]]
        var used: CGFloat = 0
        for line in lines {
            let needed = height(of: line)
            if used + needed > capacity, !(pages[pages.count - 1].isEmpty) {
                // A heading never closes a page with nothing under it.
                var carried: [Line] = []
                if case .heading = pages[pages.count - 1].last {
                    carried = [pages[pages.count - 1].removeLast()]
                }
                pages.append(carried)
                used = carried.map(height(of:)).reduce(0, +)
            }
            pages[pages.count - 1].append(line)
            used += needed
        }
        return pages
    }

    private var spreadCount: Int { max(1, (pages.count + 1) / 2) }

    var body: some View {
        let pages = pages
        let spread = min(spreadIndex, spreadCount - 1)
        HStack(spacing: 0) {
            page(pages, index: spread * 2, isVerso: true, spread: spread)
                .environment(\.folioLeafIsVerso, true)
                .frame(width: pageSize.width)
            page(pages, index: spread * 2 + 1, isVerso: false, spread: spread)
                .frame(width: pageSize.width)
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: spread)
        .onAppear {
            // A book with a crack in its spine lands on the crack.
            guard !didLandOnWear,
                  let worn = entries.first(where: { $0.wear.fallsOpen }) else { return }
            didLandOnWear = true
            expandedSections.insert(worn.section)
            if let index = self.pages.firstIndex(where: { $0.contains { $0.id == "entry:\(worn.id)" } }) {
                spreadIndex = index / 2
            }
        }
    }

    private func page(_ pages: [[Line]], index: Int, isVerso: Bool, spread: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            header(isFirst: index == 0, isEmpty: index >= pages.count)

            if index < pages.count {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(pages[index]) { line in
                        switch line {
                        case .heading(let section):
                            heading(section)
                        case .entry(let entry):
                            let indented = Self.expandableSections.contains(entry.section)
                            FolioContentsRow(entry: entry, action: { onSelect(entry) })
                                .padding(.leading, indented ? 12 : 0)
                            Rectangle()
                                .fill(BookPalette.ink.opacity(0.10))
                                .frame(height: 0.7)
                                .padding(.leading, indented ? 46 : 34)
                        }
                    }
                }
            }

            Spacer(minLength: 0)
            footer(index: index, isVerso: isVerso, spread: spread, pageCount: pages.count)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .parchmentSurface(accent: BookPalette.lampGold, isActive: true)
        .overlay(alignment: isVerso ? .trailing : .leading) {
            FolioOpenLeafBinding(tint: BookPalette.lampGold)
                .frame(width: 31)
                .padding(.vertical, 8)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    private func header(isFirst: Bool, isEmpty: Bool) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(isFirst ? "CONTENTS" : "CONTENTS, CONTINUED")
                .font(.system(size: 12, weight: .black, design: .serif))
                .tracking(3.2)
                .foregroundStyle(LeafInk.gold)
            Text(isFirst ? "What this Book is currently made of." : (isEmpty ? "That's the lot of me." : "And the rest of me."))
                .font(.system(size: 12, design: .serif))
                .italic()
                .foregroundStyle(BookPalette.ink.opacity(0.76))
        }
        .padding(.leading, 34)
        .padding(.bottom, 11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(BookPalette.lampGold.opacity(0.34))
                .frame(height: 1)
                .padding(.leading, 34)
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    @ViewBuilder
    private func heading(_ section: String) -> some View {
        if Self.expandableSections.contains(section) {
            Button {
                BookFeedback.play(.select)
                withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.18)) {
                    if expandedSections.contains(section) {
                        expandedSections.remove(section)
                    } else {
                        expandedSections.insert(section)
                    }
                    // Follow the gathering to wherever it now falls.
                    if let index = pages.firstIndex(where: { $0.contains { $0.id == "heading:\(section)" } }) {
                        spreadIndex = index / 2
                    }
                }
            } label: {
                HStack(spacing: 10) {
                    Text(section)
                        .font(.system(size: 15, weight: .semibold, design: .serif))
                    Spacer(minLength: 8)
                    Image(systemName: expandedSections.contains(section) ? "chevron.down" : "chevron.right")
                        .font(.system(size: 10, weight: .bold))
                }
                .foregroundStyle(BookPalette.ink)
                .padding(.leading, 34)
                .padding(.vertical, 12)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .hoverEffect(.highlight)
            .accessibilityLabel(section)
            .accessibilityValue(expandedSections.contains(section) ? "Expanded" : "Collapsed")
        } else {
            Text(section)
                .font(.system(size: 11, weight: .bold, design: .serif))
                .foregroundStyle(LeafInk.gold)
                .padding(.leading, 34)
                .padding(.top, 16)
                .padding(.bottom, 4)
                .accessibilityAddTraits(.isHeader)
        }
    }

    private func footer(index: Int, isVerso: Bool, spread: Int, pageCount: Int) -> some View {
        HStack(spacing: 10) {
            if isVerso {
                if spread > 0 {
                    turnMark(forward: false) { spreadIndex = spread - 1 }
                }
                Spacer(minLength: 0)
            } else {
                if showsBack {
                    Button(action: onClose) {
                        HStack(spacing: 7) {
                            Image(systemName: "arrow.uturn.backward")
                                .font(.system(size: 10, weight: .bold))
                            Text("Back to the open leaf")
                                .font(.system(size: 11, weight: .semibold, design: .serif))
                        }
                        .foregroundStyle(BookPalette.ink.opacity(0.82))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .hoverEffect(.highlight)
                    .accessibilityLabel("Close the contents and return to the open leaf")
                }
                Spacer(minLength: 0)
                if spread + 1 < spreadCount {
                    turnMark(forward: true) { spreadIndex = spread + 1 }
                }
            }
        }
        .padding(.top, 10)
        // The clasp hangs at the foot of the left-hand page's spine side.
        .padding(.leading, isVerso ? 56 : 34)
        .frame(height: 44)
    }

    private func turnMark(forward: Bool, action: @escaping () -> Void) -> some View {
        Button {
            BookSoundBank.pageTurn(forward: forward)
            withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.22)) { action() }
        } label: {
            HStack(spacing: 6) {
                if !forward {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 11, weight: .black))
                        .foregroundStyle(LeafInk.gold)
                }
                Text(forward ? "Turn over" : "Turn back")
                    .font(.system(size: 11, weight: .semibold, design: .serif))
                    .foregroundStyle(BookPalette.ink.opacity(0.82))
                if forward {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .black))
                        .foregroundStyle(LeafInk.gold)
                }
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .hoverEffect(.highlight)
        .accessibilityLabel(forward ? "Turn to more of the contents" : "Turn back in the contents")
    }
}

/// A contents line, set the way a printed one is: the entry on the left, a
/// dotted leader carrying the eye across, and its mark at the fore-edge.
private struct FolioContentsRow: View {
    let entry: PagesRisingContentsEntry
    let action: () -> Void

    @State private var isPressed = false
    @State private var showsChoices = false

    var body: some View {
        Group {
            if let url = entry.shareURL {
                ShareLink(item: url) { rowLabel }
            } else {
                Button {
                    if entry.choices.isEmpty {
                        action()
                    } else {
                        showsChoices = true
                    }
                } label: { rowLabel }
            }
        }
        .buttonStyle(.plain)
        .disabled(!entry.isEnabled)
        .opacity(entry.isEnabled ? 1 : 0.48)
        .confirmationDialog(entry.title, isPresented: $showsChoices, titleVisibility: .visible) {
            Button("Open \(entry.title)", action: action)
            ForEach(entry.choices) { choice in
                Button(choice.title, role: choice.role, action: choice.action)
            }
            Button("Cancel", role: .cancel) {}
        }
        .onLongPressGesture(minimumDuration: .infinity, pressing: { pressing in
            withAnimation(.easeOut(duration: 0.16)) { isPressed = pressing }
        }, perform: {})
        .accessibilityLabel(accessibilityLabel)
        .accessibilityHint(
            entry.shareURL != nil ? "Opens the share sheet"
                : entry.wear.isUncut
                    ? "Still folded shut. Opening it cuts it open for good"
                    : "Turns the Book to this part of itself"
        )
    }

    private var rowLabel: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: entry.systemImage)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(LeafInk.gold.opacity(entry.wear.isUncut ? 0.80 : 1))
                .frame(width: 24, alignment: .leading)

            VStack(alignment: .leading, spacing: 2) {
                Text(entry.title)
                    .font(.system(size: 15, weight: .semibold, design: .serif))
                    // Handled paper takes ink darker. The step is small on
                    // purpose: this has to read as the same row, older.
                    .foregroundStyle(BookPalette.ink.opacity(titleInk))
                    .fixedSize(horizontal: false, vertical: true)

                if !entry.detail.isEmpty {
                    Text(entry.detail)
                        .font(.system(size: 11, design: .serif))
                        .foregroundStyle(BookPalette.ink.opacity(entry.wear.isUncut ? 0.76 : 0.83))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            // An uncut gathering has no leader carrying the eye across,
            // because there is nowhere yet for the eye to be carried to.
            // It has the closed fold instead.
            if entry.wear.isUncut {
                FolioUncutBolt()
                    .frame(height: 9)
                    .layoutPriority(-1)
            } else {
                FolioLeaderDots()
                    .frame(height: 9)
                    .layoutPriority(-1)
            }

            Image(systemName: entry.shareURL != nil ? "square.and.arrow.up" : entry.wear.isUncut ? "scissors" : "chevron.right")
                .font(.system(size: entry.wear.isUncut ? 10 : 9, weight: .black))
                .foregroundStyle(BookPalette.ink.opacity(entry.wear.isUncut ? 0.70 : 0.80))
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
        .background(alignment: .trailing) {
            // The thumb goes at the fore-edge, so the soiling does too.
            FolioThumbSoil(amount: entry.wear.soiling)
                .frame(width: 46)
                .allowsHitTesting(false)
        }
        .background(alignment: .leading) {
            if entry.wear.fallsOpen {
                FolioPressedCrease()
                    .frame(width: 3)
                    .allowsHitTesting(false)
            }
        }
        .background(
            BookPalette.lampGold.opacity(isPressed ? 0.10 : 0),
            in: RoundedRectangle(cornerRadius: 6, style: .continuous)
        )
    }

    private var titleInk: Double {
        entry.wear.isUncut ? 0.82 : 0.94 + entry.wear.soiling * 0.06
    }

    /// Wear is said out loud rather than drawn only, because a smudge on paper
    /// is invisible to a reader using VoiceOver and the whole point of the mark
    /// is that the reader can see their own history in the object.
    private var accessibilityLabel: String {
        var parts = [entry.title]
        if !entry.detail.isEmpty { parts.append(entry.detail) }
        if entry.wear.isUncut {
            parts.append("Never opened. Still folded shut.")
        } else if entry.wear.fallsOpen {
            parts.append("I fall open here.")
        } else if entry.wear.soiling >= 0.2 {
            parts.append("Well thumbed.")
        }
        return parts.joined(separator: ". ")
    }
}

/// The closed head of a gathering nobody has cut. Two rules meeting in a
/// rounded fold: the bifolium as it came off the press, still joined.
private struct FolioUncutBolt: View {
    var body: some View {
        Canvas { context, size in
            let mid = size.height * 0.5
            // A narrow fold rather than a wide one. At the full leader height
            // the two rules read as an empty box waiting to be typed in, which
            // is the one thing on a printed contents leaf this must not be.
            let radius = min(1.9, size.height * 0.26)
            guard size.width > radius * 2 + 8 else { return }
            // The near rule runs only the last stretch. A bolt is one sheet
            // folded back on itself, so what the reader sees is a long edge
            // with a short doubled return at the fold — drawing both rules the
            // same length gives an outlined box instead, which reads as a
            // control rather than as paper.
            var fold = Path()
            fold.move(to: CGPoint(x: size.width * 0.62, y: mid - radius))
            fold.addLine(to: CGPoint(x: size.width - radius - 2, y: mid - radius))
            fold.addQuadCurve(
                to: CGPoint(x: size.width - radius - 2, y: mid + radius),
                control: CGPoint(x: size.width - 1, y: mid)
            )
            fold.addLine(to: CGPoint(x: 2, y: mid + radius))
            context.stroke(fold, with: .color(BookPalette.ink.opacity(0.26)), lineWidth: 0.7)
        }
        .frame(minWidth: 24)
        .accessibilityHidden(true)
    }
}

/// Fore-edge soiling. Hands leave grease and grease takes dust, so a book opens
/// at the place it is opened at long before anybody decides that it should.
///
/// Drawn as two overlapping smudges rather than one gradient, because real
/// soiling is where a thumb lands and a thumb is not a rectangle — and clipped
/// to its own band, because a blurred fill paints well outside its frame and an
/// unclipped one puts a brown cloud across the row below.
private struct FolioThumbSoil: View {
    let amount: Double

    var body: some View {
        Canvas { context, size in
            guard amount > 0.01 else { return }
            let depth = min(1, max(0, amount))
            let mid = size.height * 0.5
            // Kept small and pinned to the trailing edge: this has to read as
            // paper that has been held, and never as a mark somebody made.
            let radius = min(size.height * 0.30, 9)
            let smudges: [(CGFloat, CGFloat, CGFloat)] = [
                (size.width - radius * 0.55, mid, radius),
                (size.width - radius * 1.35, mid - radius * 0.35, radius * 0.72)
            ]
            for (x, y, spread) in smudges {
                let rect = CGRect(x: x - spread, y: y - spread, width: spread * 2, height: spread * 2)
                context.fill(
                    Path(ellipseIn: rect),
                    with: .color(BookPalette.parchmentEdge.opacity(0.11 * depth))
                )
            }
        }
        .blur(radius: 2.5)
        .clipped()
        .accessibilityHidden(true)
    }
}

/// The crease a spine takes when a book has been held open at one place often
/// enough. It sits at the binding side, because that is where the give is.
private struct FolioPressedCrease: View {
    var body: some View {
        Canvas { context, size in
            var crease = Path()
            crease.move(to: CGPoint(x: size.width * 0.5, y: size.height * 0.18))
            crease.addLine(to: CGPoint(x: size.width * 0.5, y: size.height * 0.82))
            context.stroke(
                crease,
                with: .color(BookPalette.ink.opacity(0.26)),
                style: StrokeStyle(lineWidth: 1.4, lineCap: .round)
            )
        }
        .accessibilityHidden(true)
    }
}

private struct FolioLeaderDots: View {
    var body: some View {
        Canvas { context, size in
            var dots = Path()
            let y = size.height * 0.5
            var x: CGFloat = 2
            while x < size.width - 2 {
                dots.addEllipse(in: CGRect(x: x, y: y, width: 1.3, height: 1.3))
                x += 5
            }
            context.fill(dots, with: .color(BookPalette.ink.opacity(0.30)))
        }
        .frame(minWidth: 18)
        .accessibilityHidden(true)
    }
}

private struct FolioBrassCorner: View {
    var body: some View {
        FolioCornerGuardShape()
            .fill(
                LinearGradient(
                    colors: [
                        Color(red: 0.92, green: 0.74, blue: 0.36),
                        Color(red: 0.43, green: 0.28, blue: 0.09)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .overlay {
                FolioCornerGuardShape()
                    .stroke(Color.white.opacity(0.20), lineWidth: 0.8)
            }
            .shadow(color: .black.opacity(0.38), radius: 2, y: 1)
    }
}

private struct FolioCornerGuardShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

private struct FolioBookClasp: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.18, green: 0.10, blue: 0.065),
                            Color(red: 0.35, green: 0.19, blue: 0.085),
                            .black.opacity(0.88)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Circle()
                .fill(BookPalette.lampGold.opacity(0.60))
                .frame(width: 7, height: 7)
                .overlay {
                    Circle().stroke(.black.opacity(0.45), lineWidth: 0.7)
                }
        }
        .frame(width: 29, height: 21)
        .overlay {
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .stroke(BookPalette.lampGold.opacity(0.30), lineWidth: 0.8)
        }
        .shadow(color: .black.opacity(0.40), radius: 3, x: 1, y: 2)
    }
}

private struct FolioBookCharmRail: View {
    let charms: [PagesRisingBookCharm]
    /// Something is covering the Book. The charms hang where they are and the
    /// motion sensor is let go: on an iPhone 15 its thirty samples a second,
    /// each re-rendering both charms, were the whole of the main thread's
    /// work under every opened leaf.
    var isPaused = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @StateObject private var motion = FolioCharmMotionModel()

    var body: some View {
        HStack(alignment: .top, spacing: 24) {
            ForEach(charms) { charm in
                FolioBookCharmButton(
                    charm: charm,
                    motionAngle: charm.id == "search"
                        ? motion.lightCharmAngle
                        : motion.heavyCharmAngle
                )
            }
        }
        .fixedSize()
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Tools hanging from the Book")
        .onAppear { syncMotion() }
        .onDisappear { motion.stop() }
        .onChange(of: reduceMotion) { _, _ in syncMotion() }
        .onChange(of: isPaused) { _, _ in syncMotion() }
    }

    private func syncMotion() {
        if isPaused && !reduceMotion {
            motion.stop()
        } else {
            motion.start(reduceMotion: reduceMotion)
        }
    }
}

private struct FolioBookCharmButton: View {
    let charm: PagesRisingBookCharm
    let motionAngle: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isPressed = false

    private var lean: Double {
        charm.id == "search" ? -5.5 : 4.0
    }

    private var cordLength: CGFloat {
        charm.id == "search" ? 30 : 39
    }

    var body: some View {
        Button(action: charm.action) {
            VStack(spacing: -1) {
                FolioCharmCord(
                    metal: charm.metal,
                    length: cordLength,
                    seed: charm.seed
                )

                Group {
                    if charm.id == "search" {
                        FolioMagnifyingGlassCharm(metal: charm.metal, seed: charm.seed)
                    } else {
                        FolioAlmanacCharm(metal: charm.metal, seed: charm.seed)
                    }
                }
            }
            .rotationEffect(
                .degrees(lean + (reduceMotion ? 0 : motionAngle) + (isPressed && !reduceMotion ? -2 : 0)),
                anchor: .top
            )
            .scaleEffect(isPressed ? 0.96 : 1, anchor: .top)
            .frame(width: 54, height: 94, alignment: .top)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .hoverEffect(.lift)
        .onLongPressGesture(minimumDuration: .infinity, pressing: { pressing in
            withAnimation(.spring(response: 0.25, dampingFraction: 0.68)) {
                isPressed = pressing
            }
        }, perform: {})
        .accessibilityLabel("Open \(charm.title)")
        .accessibilityHint("A charm hanging from the Book")
    }
}

/// The two tools are pendulums, not a single gyroscope decoration. The glass
/// is light and follows the hand quickly; the almanac plate carries farther
/// and settles later. Gravity supplies the resting angle and brief device
/// acceleration gives each spring a small, physically legible kick.
@MainActor
private final class FolioCharmMotionModel: ObservableObject {
    @Published private(set) var lightCharmAngle: Double = 0
    @Published private(set) var heavyCharmAngle: Double = 0

    private let manager = CMMotionManager()
    private var lastTimestamp: TimeInterval?
    private var lightAngle: Double = 0
    private var heavyAngle: Double = 0
    private var lightVelocity: Double = 0
    private var heavyVelocity: Double = 0

    /// A twentieth of a degree moves the foot of a charm, some 75 points below
    /// its hook, by under a tenth of a point. Smaller changes are not
    /// published: sensor noise
    /// on a phone lying still otherwise re-rendered both charms thirty times a
    /// second for a movement nobody could see.
    private static let visibleStep = 0.05

    func start(reduceMotion: Bool) {
        stop(reset: reduceMotion)
        guard !reduceMotion, manager.isDeviceMotionAvailable else { return }
        manager.deviceMotionUpdateInterval = 1.0 / 30.0
        manager.startDeviceMotionUpdates(to: .main) { [weak self] sample, _ in
            guard let self, let sample else { return }
            self.consume(sample)
        }
    }

    func stop() {
        stop(reset: false)
    }

    private func stop(reset: Bool) {
        manager.stopDeviceMotionUpdates()
        lastTimestamp = nil
        lightVelocity = 0
        heavyVelocity = 0
        if reset {
            lightAngle = 0
            heavyAngle = 0
            lightCharmAngle = 0
            heavyCharmAngle = 0
        }
    }

    private func consume(_ sample: CMDeviceMotion) {
        let previous = lastTimestamp ?? sample.timestamp - manager.deviceMotionUpdateInterval
        let dt = min(1.0 / 15.0, max(1.0 / 60.0, sample.timestamp - previous))
        lastTimestamp = sample.timestamp

        let gravityTarget = max(-12, min(12, sample.gravity.x * 17))
        let impulse = max(-1.4, min(1.4, sample.userAcceleration.x))
        integrate(
            angle: &lightAngle,
            velocity: &lightVelocity,
            target: gravityTarget,
            impulse: impulse * 8.0,
            stiffness: 19.0,
            dampingPerFrame: 0.82,
            dt: dt
        )
        integrate(
            angle: &heavyAngle,
            velocity: &heavyVelocity,
            target: gravityTarget * 0.72,
            impulse: impulse * 4.2,
            stiffness: 10.5,
            dampingPerFrame: 0.90,
            dt: dt
        )
        if abs(lightAngle - lightCharmAngle) >= Self.visibleStep {
            lightCharmAngle = lightAngle
        }
        if abs(heavyAngle - heavyCharmAngle) >= Self.visibleStep {
            heavyCharmAngle = heavyAngle
        }
    }

    private func integrate(
        angle: inout Double,
        velocity: inout Double,
        target: Double,
        impulse: Double,
        stiffness: Double,
        dampingPerFrame: Double,
        dt: Double
    ) {
        velocity += ((target - angle) * stiffness + impulse) * dt
        velocity *= pow(dampingPerFrame, dt * 60)
        angle = max(-15, min(15, angle + velocity * dt))
    }
}

private struct FolioCharmCord: View {
    let metal: Color
    let length: CGFloat
    let seed: Int

    var body: some View {
        Canvas { context, size in
            let linkHeight: CGFloat = 7
            let count = max(2, Int(size.height / 5.5))
            for index in 0..<count {
                let y = CGFloat(index) * 5.5
                let x = size.width / 2 + (index.isMultiple(of: 2) ? -0.8 : 0.8)
                let rect = CGRect(x: x - 2.7, y: y, width: 5.4, height: linkHeight)
                context.stroke(
                    Path(ellipseIn: rect),
                    with: .color((index.isMultiple(of: 2) ? metal : BookPalette.lampGold).opacity(0.62)),
                    lineWidth: 1.15
                )
            }
        }
        .frame(width: 14, height: length)
        .shadow(color: .black.opacity(0.38), radius: 1, x: 1, y: 1)
        .accessibilityHidden(true)
    }
}

private struct FolioMagnifyingGlassCharm: View {
    let metal: Color
    let seed: Int

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            Color(red: 0.50, green: 0.69, blue: 0.70).opacity(0.36),
                            Color(red: 0.07, green: 0.10, blue: 0.12).opacity(0.82)
                        ],
                        center: .topLeading,
                        startRadius: 2,
                        endRadius: 22
                    )
                )
                .frame(width: 36, height: 36)

            Circle()
                .strokeBorder(
                    LinearGradient(
                        colors: [metal.opacity(0.92), BookPalette.lampGold.opacity(0.62), .black.opacity(0.88)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 4.5
                )
                .frame(width: 40, height: 40)

            Capsule()
                .fill(
                    LinearGradient(
                        colors: [metal.opacity(0.84), Color(red: 0.18, green: 0.10, blue: 0.06), .black.opacity(0.92)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: 8, height: 28)
                .rotationEffect(.degrees(-42))
                .offset(x: 17, y: 20)

            FolioCharmWear(seed: seed)
                .frame(width: 40, height: 40)
        }
        .frame(width: 54, height: 58, alignment: .topLeading)
        .shadow(color: .black.opacity(0.56), radius: 5, x: 2, y: 4)
    }
}

private struct FolioAlmanacCharm: View {
    let metal: Color
    let seed: Int

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            metal.opacity(0.88),
                            Color(red: 0.43, green: 0.25, blue: 0.08),
                            Color(red: 0.12, green: 0.075, blue: 0.045)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            VStack(spacing: 6) {
                HStack(spacing: 3) {
                    Circle().fill(.black.opacity(0.42))
                    Circle().stroke(BookPalette.page.opacity(0.62), lineWidth: 1)
                    Circle().fill(BookPalette.page.opacity(0.62))
                }
                .frame(width: 25, height: 7)

                ZStack {
                    Circle()
                        .stroke(BookPalette.page.opacity(0.42), lineWidth: 1)
                    Path { path in
                        path.move(to: CGPoint(x: 4, y: 13))
                        path.addCurve(
                            to: CGPoint(x: 18, y: 4),
                            control1: CGPoint(x: 11, y: 13),
                            control2: CGPoint(x: 17, y: 9)
                        )
                    }
                    .stroke(BookPalette.page.opacity(0.60), lineWidth: 1)
                }
                .frame(width: 22, height: 22)
            }

            FolioCharmWear(seed: seed)
        }
        .frame(width: 39, height: 49)
        .overlay {
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .stroke(BookPalette.lampGold.opacity(0.62), lineWidth: 1.1)
        }
        .overlay(alignment: .top) {
            Circle()
                .stroke(metal.opacity(0.72), lineWidth: 2)
                .frame(width: 11, height: 11)
                .offset(y: -7)
        }
        .shadow(color: .black.opacity(0.56), radius: 5, x: 2, y: 4)
    }
}

private struct FolioCharmWear: View {
    let seed: Int

    var body: some View {
        Canvas { context, size in
            let mixed = abs(seed * 37)
            for index in 0..<4 {
                let x = CGFloat((mixed + index * 19) % 31) + 6
                let y = CGFloat((mixed + index * 13) % 29) + 7
                var scratch = Path()
                scratch.move(to: CGPoint(x: x, y: y))
                scratch.addLine(to: CGPoint(x: x + CGFloat(4 + index), y: y - CGFloat(2 + index % 2)))
                context.stroke(
                    scratch,
                    with: .color(.black.opacity(0.18)),
                    lineWidth: 0.7
                )
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct FolioSealBookmarkRail: View {
    let tabs: [PagesRisingSealTab]

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(tabs) { tab in
                FolioSealBookmarkButton(tab: tab)
                    .anchorPreference(key: FolioSealTabAnchorKey.self, value: .bounds) {
                        [tab.id: $0]
                    }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// The reader's one return ribbon. It is cloth, not another command tab: the
/// forked end is all that escapes the closed page block, while its long body is
/// visibly swallowed by the leaves.
///
/// The ribbon is sewn to the head of the Book whether or not it is marking
/// anything, because a ribbon nobody can see is a ribbon nobody uses. Slack, it
/// lies short and undyed against the boards, asking to be tucked. Tucked, it is
/// drawn proud of the block in full colour and will carry the reader back to
/// the exact words it was left in. It is the same piece of cloth in both
/// states — not a control that appears once you have already found the control.
/// The Book's ribbon (docs/the-knock-plan.md §4): only its head shows above
/// the Pages. Tapping it draws the bookmark it belongs to up out of the Book
/// (`RibbonBookmarkCard`). Holding anything, it stands up in full colour with
/// a knot for each Page it keeps; holding nothing, it hangs slack and pale.
private struct FolioSavedPageRibbon: View {
    let ribbons: [SavedPageRibbon]
    let isOpen: Bool
    let onTap: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isHolding: Bool { !ribbons.isEmpty }

    var body: some View {
        Button(action: onTap) {
            Image("FolioSavedPageRibbon")
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: 54, height: 152)
                .saturation(isHolding || isOpen ? 1 : 0.35)
                .opacity(isHolding || isOpen ? 1 : 0.8)
                .shadow(
                    color: .black.opacity(isHolding ? 0.50 : 0.28),
                    radius: isHolding ? 5 : 3,
                    x: 1,
                    y: isHolding ? 5 : 3
                )
                .overlay(alignment: .top) {
                    // A knot in the cloth for each Page it keeps, up where the
                    // ribbon shows above the leaves.
                    if isHolding {
                        HStack(spacing: 3) {
                            ForEach(0..<ribbons.count, id: \.self) { _ in
                                Circle()
                                    .fill(Color.black.opacity(0.28))
                                    .frame(width: 5, height: 5)
                            }
                        }
                        .padding(.top, 22)
                    }
                }
                .animation(reduceMotion ? nil : .spring(response: 0.38, dampingFraction: 0.62), value: isHolding)
                .contentShape(Rectangle())
                .accessibilityHidden(true)
        }
        .buttonStyle(.plain)
        .hoverEffect(.lift)
        .sensoryFeedback(.selection, trigger: ribbons.map(\.documentID))
        .accessibilityLabel(
            ribbons.isEmpty
                ? "Ribbon, no bookmarks"
                : "Ribbon, keeping \(ribbons.count) \(ribbons.count == 1 ? "Page" : "Pages")"
        )
        .accessibilityHint(isOpen ? "Tucks the bookmark back in" : "Draws out the bookmark")
    }
}

/// The bookmark the ribbon belongs to, drawn up out of the Book and laid over
/// the Page: the same red velvet, gold-stitched, with the embroidered eye at
/// its head and a swallowtail at its foot. The Pages it keeps are paper tags
/// stitched onto it.
private struct RibbonBookmarkCard: View {
    let ribbons: [SavedPageRibbon]
    let hereTitle: String?
    let canTuckHere: Bool
    let markedHere: SavedPageRibbon?
    let isBookClosed: Bool
    let maxHeight: CGFloat
    let onTuck: (Int?) -> Void
    let onOpen: (SavedPageRibbon) -> Void
    let onLift: (String) -> Void
    let onOpenBook: () -> Void
    let onClose: () -> Void

    static let velvet = Color(red: 0.36, green: 0.05, blue: 0.08)
    static let velvetDeep = Color(red: 0.22, green: 0.02, blue: 0.05)
    static let thread = Color(red: 0.86, green: 0.66, blue: 0.34)

    private var isFull: Bool { ribbons.count >= BookRibbons.strandCount }
    private var kept: [SavedPageRibbon] { ribbons.sorted { $0.savedAt > $1.savedAt } }

    var body: some View {
        VStack(spacing: 12) {
            crest
            VStack(spacing: 3) {
                Text("THE RIBBON")
                    .font(.system(size: 11, weight: .black, design: .serif))
                    .tracking(2)
                    .foregroundStyle(Self.thread)
                Text("It keeps your place, and the Curse can't drink a Page it's keeping.")
                    .font(.system(.caption, design: .serif).italic())
                    .multilineTextAlignment(.center)
                    .foregroundStyle(BookPalette.page.opacity(0.82))
                    .fixedSize(horizontal: false, vertical: true)
                FirstContactHowTo(
                    "ribbon",
                    text: "It holds three Pages. Use the button below to bookmark the Page you're on, and tap a tag to turn back to it.",
                    tint: Self.thread
                )
                .padding(.top, 4)
            }
            knots
            here
            ScrollView {
                VStack(spacing: 8) {
                    if kept.isEmpty {
                        Text("Nothing kept yet. Bookmark a Page you want to come back to.")
                            .font(.system(.footnote, design: .serif))
                            .multilineTextAlignment(.center)
                            .foregroundStyle(BookPalette.page.opacity(0.7))
                            .padding(.vertical, 8)
                    }
                    ForEach(kept) { ribbon in
                        tag(ribbon)
                    }
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            if isBookClosed, kept.isEmpty {
                threadButton("Open the Book", systemImage: "book", action: onOpenBook)
            }
            Button(action: onClose) {
                Text("Tuck it back")
                    .font(.system(.caption, design: .serif).weight(.semibold))
                    .foregroundStyle(Self.thread.opacity(0.9))
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.plain)
            .padding(.bottom, 30)
        }
        .padding(.horizontal, 18)
        .padding(.top, 14)
        .frame(maxHeight: maxHeight, alignment: .top)
        .fixedSize(horizontal: false, vertical: true)
        .background {
            BookmarkCloth()
                .fill(LinearGradient(colors: [Self.velvet, Self.velvetDeep, Self.velvet.opacity(0.94)],
                                     startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay {
                    // The nap of the velvet: the ribbon's own cloth, faint.
                    Image("FolioSavedPageRibbon")
                        .resizable()
                        .scaledToFill()
                        .opacity(0.32)
                        .blendMode(.softLight)
                        .clipShape(BookmarkCloth())
                }
                .overlay {
                    BookmarkCloth()
                        .inset(by: 7)
                        .stroke(Self.thread.opacity(0.85), style: StrokeStyle(lineWidth: 1.2, dash: [5, 3.5]))
                }
                .shadow(color: .black.opacity(0.55), radius: 18, x: 0, y: 12)
        }
        .environment(\.colorScheme, .dark)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    /// The embroidered eye from the ribbon's head, sewn on as a patch.
    private var crest: some View {
        // The ribbon art is 749×2048; at 92pt wide the eye sits at (46, 33).
        // Centre it in a 72pt patch.
        Image("FolioSavedPageRibbon")
            .resizable()
            .interpolation(.high)
            .frame(width: 92, height: 251)
            .offset(x: -10, y: 3)
            .frame(width: 72, height: 72, alignment: .topLeading)
            .background(Self.velvet)
            .clipShape(Circle())
            .overlay {
                Circle().stroke(Self.thread.opacity(0.8), style: StrokeStyle(lineWidth: 1.2, dash: [3, 2.5]))
            }
            .shadow(color: .black.opacity(0.4), radius: 4, y: 2)
            .accessibilityHidden(true)
    }

    private var knots: some View {
        HStack(spacing: 6) {
            ForEach(0..<BookRibbons.strandCount, id: \.self) { index in
                Circle()
                    .fill(index < ribbons.count ? Self.thread : Color.clear)
                    .overlay { Circle().stroke(Self.thread.opacity(0.7), lineWidth: 1) }
                    .frame(width: 8, height: 8)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Keeping \(ribbons.count) of \(BookRibbons.strandCount)")
    }

    /// What can be done with the Page under your thumb.
    @ViewBuilder
    private var here: some View {
        if let markedHere {
            threadButton("Take the bookmark out of this Page", systemImage: "bookmark.slash") {
                onLift(markedHere.documentID)
            }
        } else if canTuckHere {
            if !isFull {
                threadButton(hereTitle.map { "Bookmark “\($0)”" } ?? "Bookmark this Page",
                             systemImage: "bookmark.fill", prominent: true) {
                    onTuck(nil)
                }
            } else {
                Text("It's keeping all it can. Tap a tag's thread to let that one go and keep this Page instead.")
                    .font(.system(.caption2, design: .serif))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(BookPalette.page.opacity(0.78))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    /// A Page the ribbon keeps: a paper tag stitched to the velvet.
    private func tag(_ ribbon: SavedPageRibbon) -> some View {
        HStack(spacing: 0) {
            Button {
                onOpen(ribbon)
            } label: {
                HStack(spacing: 10) {
                    Circle()
                        .stroke(BookPalette.ink.opacity(0.45), lineWidth: 1)
                        .frame(width: 7, height: 7)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(ribbon.title)
                            .font(.system(.subheadline, design: .serif).weight(.semibold))
                            .foregroundStyle(BookPalette.ink)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                        Text(ribbon.documentID == markedHere?.documentID
                             ? "You're on it"
                             : "Kept \(ribbon.savedAt.formatted(.relative(presentation: .named)))")
                            .font(.system(.caption2, design: .serif).italic())
                            .foregroundStyle(BookPalette.ink.opacity(0.62))
                    }
                    Spacer(minLength: 4)
                }
                .padding(.vertical, 9)
                .padding(.leading, 10)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Go to \(ribbon.title)")

            if canTuckHere, isFull {
                Button {
                    onTuck(ribbon.strand ?? 0)
                } label: {
                    Image(systemName: "arrow.uturn.down")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(BookPalette.ink.opacity(0.7))
                        .frame(width: 36, height: 36)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Let \(ribbon.title) go and keep this Page instead")
            }
        }
        .padding(.trailing, 6)
        .background(BookPalette.page, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .inset(by: 3)
                .stroke(BookPalette.ink.opacity(0.18), style: StrokeStyle(lineWidth: 0.8, dash: [3, 2]))
        }
        .rotationEffect(.degrees(ribbon.documentID.stableHash % 2 == 0 ? -0.8 : 0.7))
        .shadow(color: .black.opacity(0.35), radius: 3, y: 2)
    }

    private func threadButton(_ title: String, systemImage: String, prominent: Bool = false,
                              action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(.system(.subheadline, design: .serif).weight(.semibold))
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .foregroundStyle(prominent ? Self.velvetDeep : Self.thread)
                .padding(.vertical, 10)
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity)
                .background {
                    Capsule()
                        .fill(prominent ? Self.thread : Color.clear)
                    Capsule()
                        .stroke(Self.thread.opacity(0.85), style: StrokeStyle(lineWidth: 1, dash: prominent ? [] : [4, 3]))
                }
        }
        .buttonStyle(.plain)
    }
}

/// A bookmark's outline: square shoulders, a swallowtail cut at the foot.
private struct BookmarkCloth: InsettableShape {
    var insetAmount: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: insetAmount, dy: insetAmount)
        let notch = min(26, r.width * 0.16)
        var path = Path()
        path.move(to: CGPoint(x: r.minX + 3, y: r.minY))
        path.addLine(to: CGPoint(x: r.maxX - 3, y: r.minY))
        path.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY + 3), control: CGPoint(x: r.maxX, y: r.minY))
        path.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        path.addLine(to: CGPoint(x: r.midX, y: r.maxY - notch))
        path.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        path.addLine(to: CGPoint(x: r.minX, y: r.minY + 3))
        path.addQuadCurve(to: CGPoint(x: r.minX + 3, y: r.minY), control: CGPoint(x: r.minX, y: r.minY))
        path.closeSubpath()
        return path
    }

    func inset(by amount: CGFloat) -> BookmarkCloth {
        var copy = self
        copy.insetAmount += amount
        return copy
    }
}

/// The bookmark unrolls downward from the ribbon's head, and rolls back up.
private struct RibbonUnrollModifier: ViewModifier {
    let progress: CGFloat

    func body(content: Content) -> some View {
        content
            .scaleEffect(x: 0.2 + 0.8 * progress, y: max(0.02, progress), anchor: .top)
            .opacity(Double(min(1, progress * 2)))
    }
}

extension AnyTransition {
    fileprivate static var ribbonUnroll: AnyTransition {
        .modifier(active: RibbonUnrollModifier(progress: 0), identity: RibbonUnrollModifier(progress: 1))
    }
}

private struct FolioSealBookmarkButton: View {
    let tab: PagesRisingSealTab
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isPressed = false
    @State private var revealBloom = false
    /// When the lamp began breathing; nil while it rests.
    @State private var breathStartedAt: Date?
    /// The ease back onto the out-breath when a sheet covers the Book.
    @State private var breathSettle: LampBreath.Settle?

    private var wearIndex: Int { abs(tab.seed) }
    private var tabWidth: CGFloat { 54 + CGFloat(wearIndex % 4) }
    private var tabHeight: CGFloat { 67 + CGFloat((wearIndex / 2) % 5) }
    private var restingX: CGFloat { CGFloat((wearIndex / 3) % 4) - 1.5 }
    private var restingY: CGFloat { CGFloat((wearIndex / 5) % 3) - 1 }
    private var restingRotation: Double { Double((wearIndex % 9) - 4) * 0.16 }
    private var wornShape: FolioWornBookmarkShape {
        FolioWornBookmarkShape(seed: tab.seed)
    }

    /// DEBUG `--perf-still-lamp`: the lamp holds its out-breath for the whole
    /// run, to measure what the breathing costs.
    private static var perfHoldsLampStill: Bool {
        #if DEBUG
        return PerfProbeSwitches.shared.stillLamp
        #else
        return false
        #endif
    }

    /// A weak Glow should be barely warm and barely moving; a full one should
    /// look like it is about to spill. Both the reach of the light and how much
    /// it breathes scale with the score, so the tier is legible without a number
    /// anywhere on the Book.
    private func lamp(swell: Double) -> some View {
        let level = min(1, max(0, tab.glowLevel))
        return ZStack {
            // Strictly proportional, with no floor: a Glow Barely There has to
            // be barely there, and Glow Too Full has to look like it is about to
            // spill. A constant base term would have flattened the bottom of the
            // ladder into one indistinguishable warmth.
            wornShape
                .fill(BookPalette.lampGold)
                .blur(radius: 4 + 24 * level * swell)
                .opacity(level * (0.30 + 0.80 * swell))
                .scaleEffect(1.0 + 0.55 * level * swell)

            // A tighter core keeps a strong Glow from reading as pure haze.
            wornShape
                .fill(BookPalette.lampGold)
                .blur(radius: 2 + 6 * level)
                .opacity(level * (0.20 + 0.40 * swell))
                .scaleEffect(1.0 + 0.10 * level)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// The lamp, breathing.
    ///
    /// The same breath it always took — SwiftUI's 3.2 s ease-in-out, rising
    /// and falling forever — but read off a 30 fps clock instead of run as a
    /// `repeatForever` animation. As an animation it re-blurred the halo at the
    /// display's full rate, and every frame the render server redid the
    /// bookmark masks and the leaf's fore-edge beside it: measured on an
    /// iPhone 15, nine tenths of what the idle desk cost the render server
    /// (about 450 of 490 ms/s) and most of its main-thread time. A swell moving
    /// a third of a point per frame does not need sixty of them: on the clock
    /// the render server spent 27% less and the main thread 38% less (same
    /// phone, runs interleaved), and bj saw no difference in the breath. The
    /// clock stops whenever the lamp is at rest.
    @ViewBuilder
    private var breathingLamp: some View {
        if reduceMotion {
            lamp(swell: 0.5)
        } else {
            TimelineView(.animation(minimumInterval: 1 / 30, paused: breathStartedAt == nil && breathSettle == nil)) { timeline in
                lamp(swell: LampBreath.swell(at: timeline.date, startedAt: breathStartedAt, settle: breathSettle))
            }
        }
    }

    private func startBreathing() {
        guard tab.glowLevel > 0.001, !reduceMotion, breathStartedAt == nil, !Self.perfHoldsLampStill else { return }
        // Pick the breath up wherever a settle left the light, so a sheet
        // dismissed mid-settle does not snap it.
        let now = Date()
        let current = LampBreath.swell(at: now, startedAt: nil, settle: breathSettle)
        breathSettle = nil
        breathStartedAt = now.addingTimeInterval(-LampBreath.risingTime(toReach: current))
    }

    private func settleBreath() {
        guard breathStartedAt != nil || breathSettle != nil else { return }
        let now = Date()
        let settle = LampBreath.Settle(
            from: LampBreath.swell(at: now, startedAt: breathStartedAt, settle: breathSettle),
            at: now
        )
        breathStartedAt = nil
        breathSettle = settle
        // Stop the clock once the light has come to rest.
        DispatchQueue.main.asyncAfter(deadline: .now() + LampBreath.settleDuration + 0.05) {
            if breathSettle == settle { breathSettle = nil }
        }
    }

    var body: some View {
        Button {
            guard !tab.isBusy else { return }
            if tab.isRevealing { PixieGuidePerch.shared.pressed() }
            tab.action()
        } label: {
            ZStack(alignment: .trailing) {
                wornShape
                    .fill(
                        LinearGradient(
                            colors: [
                                .black.opacity(0.76),
                                Color(red: 0.24, green: 0.16, blue: 0.10).opacity(0.86),
                                tab.wax.opacity(0.58),
                                tab.wax.opacity(0.68)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )

                wornShape
                    .fill(
                        LinearGradient(
                            colors: [
                                Color(red: 0.20, green: 0.11, blue: 0.055).opacity(0.30),
                                .clear,
                                .black.opacity(0.18)
                            ],
                            startPoint: .bottomLeading,
                            endPoint: .topTrailing
                        )
                    )

                Image("ParchmentFiber")
                    .resizable()
                    .scaledToFill()
                    .opacity(0.24)
                    .blendMode(.multiply)

                Rectangle()
                    .fill(.black.opacity(0.27))
                    .frame(width: 28)
                    .frame(maxWidth: .infinity, alignment: .leading)

                FolioBookmarkWear(seed: tab.seed)
                FolioBookmarkStitches(seed: tab.seed)

                // The Glow tab catches the light now and then: a sheen across
                // the wax, under the lettering so "GLOW" stays crisp.
                if tab.glowLevel > 0.001, !reduceMotion {
                    FolioGlowSheen(
                        level: min(1, max(0, tab.glowLevel)),
                        seed: tab.seed,
                        isResting: tab.isLampBreathPaused || Self.perfHoldsLampStill
                    )
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }

                Text(tab.shortTitle.uppercased())
                    .font(.system(size: 8.2, weight: .black, design: .serif))
                    .tracking(0.75)
                    .foregroundStyle(Color(red: 0.94, green: 0.87, blue: 0.73).opacity(0.92))
                    .lineLimit(1)
                    .fixedSize()
                    .rotationEffect(.degrees(90))
                    .frame(width: 34, height: tabHeight - 8)
                    .padding(.trailing, 1)

                if tab.isBusy {
                    wornShape
                        .fill(.black.opacity(0.23))
                    ProgressView()
                        .tint(Color(red: 0.90, green: 0.82, blue: 0.67))
                        .scaleEffect(0.66)
                        .frame(width: 34)
                }

                if tab.isRevealing {
                    wornShape
                        .fill(BookPalette.lampGold.opacity(revealBloom ? 0.10 : 0.40))
                    wornShape
                        .stroke(BookPalette.lampGold.opacity(revealBloom ? 0.0 : 0.92), lineWidth: 1.5)
                        .shadow(color: BookPalette.lampGold.opacity(0.85), radius: revealBloom ? 15 : 4)
                }

                wornShape
                    .stroke(.black.opacity(0.48), lineWidth: 0.9)
            }
            .frame(width: tabWidth, height: tabHeight)
            .clipShape(wornShape)
            .compositingGroup()
            // Behind the bookmark, never on it. "GLOW" is 8.2pt serif caps on
            // dark wax and gold laid over the face would eat it — and the light
            // belongs behind anyway: it is the Book's own, and the bookmark is
            // inserted into the Book, so the glow spills out from behind it.
            // This sits outside the clip on purpose; inside, the shape would cut
            // the halo to the bookmark's own outline and there would be no spill.
            .background {
                if tab.glowLevel > 0.001 {
                    breathingLamp
                }
            }
            .frame(width: 62, height: 72, alignment: .leading)
            .offset(
                x: restingX + (isPressed ? (reduceMotion ? -1 : -3) : 0),
                y: restingY
            )
            .rotationEffect(.degrees(restingRotation), anchor: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // A pointer lifts a bookmark the way a fingertip would.
        .hoverEffect(.lift)
        .disabled(tab.isBusy)
        .shadow(
            color: .black.opacity(0.50 - 0.26 * min(1, max(0, tab.glowLevel))),
            radius: 4,
            x: 2,
            y: 3
        )
        .onLongPressGesture(minimumDuration: .infinity, pressing: { pressing in
            withAnimation(.spring(response: 0.26, dampingFraction: 0.68)) {
                isPressed = pressing
            }
        }, perform: {})
        .accessibilityLabel("\(tab.title) bookmark")
        .accessibilityHint(tab.isBusy ? "Working" : "Press to open")
        .onAppear {
            // Slow on purpose. This is a lamp the reader sits beside, not an
            // indicator asking to be looked at.
            if tab.isRevealing, !reduceMotion {
                withAnimation(.easeOut(duration: 1.1).repeatForever(autoreverses: false)) {
                    revealBloom = true
                }
            }
            guard !tab.isLampBreathPaused else { return }
            startBreathing()
        }
        // Under a sheet or the Glow menu the lamp settles onto an out-breath
        // and stays there. The light is unchanged; only the swell stops, and a
        // swelling halo is a fresh blur on every frame that nobody can watch
        // through a cover. It takes up its breath again once the Book is clear.
        .onChange(of: tab.isLampBreathPaused) { _, paused in
            if paused {
                settleBreath()
            } else {
                startBreathing()
            }
        }
        // The bookmark eases out of the binding while the Book is offering it,
        // so the reveal is legible as "here, this is yours now" even with the
        // bloom suppressed for reduced motion.
        .offset(x: tab.isRevealing ? 7 : 0)
        .animation(.spring(response: 0.5, dampingFraction: 0.7), value: tab.isRevealing)
        // A glowing bookmark is a lesson's next step: the Pixie lands on it.
        // It glows already, so it only needs her.
        .background {
            PixieGuideProbe(isActive: tab.isRevealing && !tab.isBusy, priority: 1, activate: tab.action)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .onChange(of: tab.isRevealing) { _, revealing in
            guard revealing, !reduceMotion else {
                revealBloom = false
                return
            }
            revealBloom = false
            withAnimation(.easeOut(duration: 1.1).repeatForever(autoreverses: false)) {
                revealBloom = true
            }
        }
    }
}

/// A flash of light across the Glow bookmark's face, like a lamp catching
/// polished metal as it turns.
///
/// One narrow sweep of about a second, then nothing for several: brighter and
/// more often the fuller the Glow is. Between sweeps its clock is paused, so a
/// resting desk pays nothing for it; under a sheet it rests with the lamp, and
/// Reduce Motion never shows it.
private struct FolioGlowSheen: View {
    let level: Double
    let seed: Int
    let isResting: Bool

    @State private var sweepStartedAt: Date?

    private static let sweepDuration: TimeInterval = 1.0

    /// Seconds between sweeps: about nine for a faint Glow, five for a full one.
    private var interval: TimeInterval {
        9 - 4 * level + Double(abs(seed) % 7) * 0.15
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: sweepStartedAt == nil)) { timeline in
            GeometryReader { proxy in
                if let started = sweepStartedAt {
                    let raw = timeline.date.timeIntervalSince(started) / Self.sweepDuration
                    let progress = LampBreath.easeInOut(min(1, max(0, raw)))
                    band(in: proxy.size, progress: progress)
                }
            }
        }
        .task(id: isResting) {
            sweepStartedAt = nil
            guard !isResting else { return }
            // The first glint comes soon after the Book opens, so the reader
            // sees what the tab does; after that it keeps its own time.
            try? await Task.sleep(for: .seconds(1.6))
            while !Task.isCancelled {
                sweepStartedAt = Date()
                try? await Task.sleep(for: .seconds(Self.sweepDuration + 0.05))
                sweepStartedAt = nil
                try? await Task.sleep(for: .seconds(interval))
            }
        }
    }

    /// A slanted band of warm white, from the binding side to the outer edge.
    private func band(in size: CGSize, progress: Double) -> some View {
        let width = size.width * 0.42
        let travel = size.width + width * 2
        let peak = 0.22 + 0.38 * level
        return LinearGradient(
            stops: [
                .init(color: .clear, location: 0),
                .init(color: BookPalette.lampGold.opacity(peak * 0.35), location: 0.30),
                .init(color: Color(red: 1.0, green: 0.97, blue: 0.88).opacity(peak), location: 0.50),
                .init(color: BookPalette.lampGold.opacity(peak * 0.35), location: 0.70),
                .init(color: .clear, location: 1)
            ],
            startPoint: .leading,
            endPoint: .trailing
        )
        .frame(width: width, height: size.height * 1.7)
        .rotationEffect(.degrees(20))
        .position(x: -width + travel * progress, y: size.height / 2)
        .blendMode(.plusLighter)
    }
}

/// The Glow lamp's breath as a function of the clock.
///
/// Reproduces what `withAnimation(.easeInOut(duration: 3.2).repeatForever(
/// autoreverses: true))` did to the lamp: a swell from 0.55 to 1.0 and back on
/// SwiftUI's own ease-in-out curve, and `.easeOut(duration: 0.35)` back to 0.55
/// when it settles. Every lamp property is linear in the swell, so easing the
/// swell is the same as SwiftUI easing each property.
enum LampBreath {
    struct Settle: Equatable {
        var from: Double
        var at: Date
    }

    static let restingSwell = 0.55
    static let period: TimeInterval = 3.2
    static let settleDuration: TimeInterval = 0.35

    static func swell(at date: Date, startedAt: Date?, settle: Settle?) -> Double {
        if let startedAt {
            let phase = max(0, date.timeIntervalSince(startedAt)) / period
            let pass = phase.rounded(.down)
            let along = phase - pass
            // Autoreversing: up on even passes, played backwards on odd ones.
            let progress = Int(pass) % 2 == 0 ? along : 1 - along
            return restingSwell + (1 - restingSwell) * easeInOut(progress)
        }
        if let settle {
            let t = min(1, max(0, date.timeIntervalSince(settle.at) / settleDuration))
            return settle.from + (restingSwell - settle.from) * easeOut(t)
        }
        return restingSwell
    }

    /// How far into a rising pass the breath is at `swell`.
    static func risingTime(toReach swell: Double) -> TimeInterval {
        let target = min(1, max(0, (swell - restingSwell) / (1 - restingSwell)))
        var low = 0.0, high = 1.0
        for _ in 0..<30 {
            let mid = (low + high) / 2
            if easeInOut(mid) < target { low = mid } else { high = mid }
        }
        return low * period
    }

    /// SwiftUI's `.easeInOut`: cubic Bézier (0.42, 0, 0.58, 1).
    static func easeInOut(_ x: Double) -> Double { bezier(x, 0.42, 0, 0.58, 1) }
    /// SwiftUI's `.easeOut`: cubic Bézier (0, 0, 0.58, 1).
    static func easeOut(_ x: Double) -> Double { bezier(x, 0, 0, 0.58, 1) }

    private static func bezier(_ x: Double, _ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double) -> Double {
        let cx = 3 * x1, bx = 3 * (x2 - x1) - cx, ax = 1 - cx - bx
        let cy = 3 * y1, by = 3 * (y2 - y1) - cy, ay = 1 - cy - by
        func sampleX(_ t: Double) -> Double { ((ax * t + bx) * t + cx) * t }
        func sampleY(_ t: Double) -> Double { ((ay * t + by) * t + cy) * t }
        let x = min(1, max(0, x))
        // x(t) is monotonic on 0...1 for these curves; bisection is exact enough.
        var low = 0.0, high = 1.0
        for _ in 0..<40 {
            let mid = (low + high) / 2
            if sampleX(mid) < x { low = mid } else { high = mid }
        }
        return sampleY((low + high) / 2)
    }
}

/// A leaf cut by hand rather than guillotined. Deckle is the untrimmed edge
/// left when paper is made in a mould: it wanders by a point or two and never
/// repeats. A `RoundedRectangle` reads as a card, and no amount of decoration
/// laid on top of a card makes it read as paper.
///
/// The spine edge stays true. Only the three outer edges wander, which is how a
/// real bound leaf behaves — the fold is cut straight and the fore-edge is not.
struct FolioDeckleEdgeShape: Shape {
    var seed: Int = 7
    /// Kept small on purpose. Deckle is felt at a glance and examined rarely;
    /// past two points or so it stops reading as paper and starts reading as
    /// damage.
    var amplitude: CGFloat = 1.6

    func path(in rect: CGRect) -> Path {
        func jitter(_ salt: Int) -> CGFloat {
            let mixed = UInt(bitPattern: seed &* 2_654_435_761 &+ salt &* 40_503)
            return (CGFloat(mixed % 1_001) / 1_000 - 0.5) * 2 * amplitude
        }

        let corner: CGFloat = 2.5
        // Enough steps to read as a wander, few enough to stay cheap: this
        // shape is rebuilt on every leaf turn.
        let steps = 14
        var path = Path()

        path.move(to: CGPoint(x: rect.minX, y: rect.minY + corner))

        // Head, wandering.
        for step in 0...steps {
            let t = CGFloat(step) / CGFloat(steps)
            path.addLine(to: CGPoint(
                x: rect.minX + rect.width * t,
                y: rect.minY + jitter(step) + amplitude
            ))
        }

        // Fore-edge, the most worried of the three.
        for step in 0...steps {
            let t = CGFloat(step) / CGFloat(steps)
            path.addLine(to: CGPoint(
                x: rect.maxX - amplitude + jitter(step &+ 97) * 1.25,
                y: rect.minY + rect.height * t
            ))
        }

        // Tail, wandering back.
        for step in 0...steps {
            let t = CGFloat(step) / CGFloat(steps)
            path.addLine(to: CGPoint(
                x: rect.maxX - rect.width * t,
                y: rect.maxY - amplitude + jitter(step &+ 211)
            ))
        }

        // The spine edge is cut straight, so it closes plainly.
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + corner))
        path.closeSubpath()
        return path
    }
}

/// Rectangular, but cut by a hand and worried at the outer edge. The hidden
/// left edge stays long so the flag still reads as inserted beneath the leaves.
private struct FolioWornBookmarkShape: Shape {
    let seed: Int

    func path(in rect: CGRect) -> Path {
        func jitter(_ salt: Int, amplitude: CGFloat) -> CGFloat {
            let mixed = UInt(bitPattern: seed &* 31 &+ salt &* 73)
            let unit = CGFloat(mixed % 101) / 100
            return (unit - 0.5) * 2 * amplitude
        }

        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + 1.1 + jitter(0, amplitude: 0.7)))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.24, y: rect.minY + 0.8 + jitter(1, amplitude: 0.8)))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.58, y: rect.minY + 1.2 + jitter(2, amplitude: 0.9)))
        path.addLine(to: CGPoint(x: rect.maxX - 1.4, y: rect.minY + 1.1 + jitter(3, amplitude: 0.8)))
        path.addLine(to: CGPoint(x: rect.maxX - 0.5 + jitter(4, amplitude: 0.45), y: rect.minY + rect.height * 0.28))
        path.addLine(to: CGPoint(x: rect.maxX - 2.1, y: rect.minY + rect.height * 0.36))
        path.addLine(to: CGPoint(x: rect.maxX - 0.7, y: rect.minY + rect.height * 0.43))
        path.addLine(to: CGPoint(x: rect.maxX - 1.5 + jitter(5, amplitude: 0.55), y: rect.minY + rect.height * 0.72))
        path.addLine(to: CGPoint(x: rect.maxX - 0.8, y: rect.maxY - 1.7 + jitter(6, amplitude: 0.7)))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.70, y: rect.maxY - 0.8 + jitter(7, amplitude: 0.8)))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.32, y: rect.maxY - 1.3 + jitter(8, amplitude: 0.7)))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - 0.7 + jitter(9, amplitude: 0.65)))
        path.closeSubpath()
        return path
    }
}

/// Uneven handling marks: thumb-darkened patches, a partial ring, scratches,
/// and little pale scuffs where the dye has gone thin.
private struct FolioBookmarkWear: View {
    let seed: Int

    private func unit(_ salt: Int) -> CGFloat {
        let mixed = UInt(bitPattern: seed &* 97 &+ salt &* 131)
        return CGFloat(mixed % 997) / 996
    }

    var body: some View {
        Canvas { context, size in
            let dirt = Color(red: 0.14, green: 0.075, blue: 0.035)
            for index in 0..<6 {
                let width = 6 + unit(index * 4 + 1) * 14
                let height = 4 + unit(index * 4 + 2) * 10
                let x = size.width * (0.18 + unit(index * 4 + 3) * 0.70) - width / 2
                let y = size.height * (0.10 + unit(index * 4 + 4) * 0.82) - height / 2
                context.fill(
                    Path(ellipseIn: CGRect(x: x, y: y, width: width, height: height)),
                    with: .color(dirt.opacity(0.07 + Double(unit(index + 40)) * 0.09))
                )
            }

            let ringSize = 14 + unit(61) * 8
            let ringRect = CGRect(
                x: size.width * (0.44 + unit(62) * 0.26) - ringSize / 2,
                y: size.height * (0.24 + unit(63) * 0.34) - ringSize / 2,
                width: ringSize,
                height: ringSize * 0.72
            )
            context.stroke(
                Path(ellipseIn: ringRect),
                with: .color(dirt.opacity(0.11)),
                style: StrokeStyle(lineWidth: 1.1, dash: [ringSize * 0.72, ringSize * 0.35])
            )

            for index in 0..<4 {
                let y = size.height * (0.18 + unit(index + 70) * 0.65)
                let startX = size.width * (0.44 + unit(index + 80) * 0.34)
                var scratch = Path()
                scratch.move(to: CGPoint(x: startX, y: y))
                scratch.addLine(to: CGPoint(x: min(size.width - 2, startX + 5 + unit(index + 90) * 9), y: y + unit(index + 100) * 1.5 - 0.75))
                context.stroke(
                    scratch,
                    with: .color(Color(red: 0.94, green: 0.84, blue: 0.66).opacity(0.13)),
                    lineWidth: 0.65
                )
            }
        }
        .allowsHitTesting(false)
    }
}

/// The seam is intentionally incomplete. A few stitches have pulled loose and
/// no two flags have exactly the same surviving rhythm.
private struct FolioBookmarkStitches: View {
    let seed: Int

    var body: some View {
        Canvas { context, size in
            let thread = Color(red: 0.82, green: 0.70, blue: 0.50).opacity(0.28)
            let darkThread = Color.black.opacity(0.20)

            for index in 0..<8 where (index + seed).isMultiple(of: 4) == false {
                let x = 27 + CGFloat(index) * max(3.4, (size.width - 32) / 8)
                let slant: CGFloat = (index + seed).isMultiple(of: 2) ? 0.55 : -0.45
                var top = Path()
                top.move(to: CGPoint(x: x, y: 3.4))
                top.addLine(to: CGPoint(x: x + 2.0, y: 3.4 + slant))
                context.stroke(top, with: .color(thread), lineWidth: 0.7)

                var bottom = Path()
                bottom.move(to: CGPoint(x: x + 0.5, y: size.height - 3.5))
                bottom.addLine(to: CGPoint(x: x + 2.2, y: size.height - 3.5 - slant))
                context.stroke(bottom, with: .color(thread), lineWidth: 0.7)
            }

            for index in 0..<5 where (index + seed).isMultiple(of: 3) == false {
                let y = 6 + CGFloat(index) * max(5.2, (size.height - 12) / 5)
                var edge = Path()
                edge.move(to: CGPoint(x: size.width - 3.5, y: y))
                edge.addLine(to: CGPoint(x: size.width - 3.1, y: y + 2.2))
                context.stroke(edge, with: .color(thread), lineWidth: 0.7)
            }

            var buriedSeam = Path()
            buriedSeam.move(to: CGPoint(x: 27.5, y: 4))
            buriedSeam.addLine(to: CGPoint(x: 27.1, y: size.height - 4))
            context.stroke(
                buriedSeam,
                with: .color(darkThread),
                style: StrokeStyle(lineWidth: 0.6, dash: [3, 2, 1, 4])
            )
        }
        .allowsHitTesting(false)
    }
}

/// The open leaf is sewn to something, not floating in a card stack. The
/// punctures and uneven thread are intentionally quieter than the ink.
private struct FolioOpenLeafBinding: View {
    let tint: Color

    @Environment(\.folioLeafIsVerso) private var isVerso

    var body: some View {
        binding
            // A left-hand page is sewn on its right edge: the same thread and
            // gutter shadow, seen from the other side of the spine.
            .scaleEffect(x: isVerso ? -1 : 1, anchor: .center)
    }

    private var binding: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                LinearGradient(
                    colors: [
                        .black.opacity(0.18),
                        tint.opacity(0.055),
                        .clear
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )

                Canvas { context, size in
                    var thread = Path()
                    thread.move(to: CGPoint(x: 10, y: 15))
                    thread.addCurve(
                        to: CGPoint(x: 11, y: size.height - 15),
                        control1: CGPoint(x: 8, y: size.height * 0.30),
                        control2: CGPoint(x: 14, y: size.height * 0.70)
                    )
                    context.stroke(
                        thread,
                        with: .color(BookPalette.lampGold.opacity(0.23)),
                        style: StrokeStyle(lineWidth: 0.9, dash: [2, 8])
                    )

                    for index in 0..<8 {
                        let y = 25 + (size.height - 50) * CGFloat(index) / 7
                        let hole = CGRect(x: 7.5, y: y - 2, width: 5, height: 4)
                        context.fill(Path(ellipseIn: hole), with: .color(.black.opacity(0.14)))
                        context.stroke(
                            Path(ellipseIn: hole.insetBy(dx: 0.7, dy: 0.6)),
                            with: .color(BookPalette.page.opacity(0.42)),
                            lineWidth: 0.5
                        )
                    }
                }
            }
            .frame(width: 31, height: proxy.size.height)
        }
        .blendMode(.multiply)
    }
}

// MARK: - Transient folio model

private struct FolioReadingPosition: Equatable {
    var documentID: String
    var textOffset: Int
}

/// One horizontal-measure contract shared by semantic pagination and rendered
/// ink. Page families may change type, alignment, ruling, and marginalia, but
/// none of them may quietly claim paper outside these insets.
private enum FolioLeafMeasure {
    static let paperPadding: CGFloat = 18
    static let paperVerticalPadding: CGFloat = 14
    static let inkPadding: CGFloat = 14
    /// TextKit and SwiftUI occasionally disagree by a fraction of a glyph at a
    /// line end. Measure a little narrower so the rendered leaf wraps early.
    static let typesettingSafetyInset: CGFloat = 9
    /// UILabel can round a multi-line run one or two points taller than
    /// NSAttributedString.boundingRect. Reserve real paper for that rounding
    /// so the final baseline of a fragment is never shaved in half.
    static let textBoxVerticalSafetyInset: CGFloat = 6
    static let interstitialFooterHeight: CGFloat = 52
    static let interstitialFooterTopPadding: CGFloat = 6

    /// Advice has the interleaf's whole reading field, with only its turning
    /// strip and attribution reserved. Ordinary Pages also reserve controls;
    /// that smaller measure can incorrectly exclude every writing tip.
    static func writingTipBounds(pageWidth: CGFloat, pageHeight: CGFloat) -> CGRect {
        let inset = inkPadding + typesettingSafetyInset
        let top: CGFloat = 14
        let attributionAndBreath: CGFloat = 14 + 26 + 8
        return CGRect(
            x: inset, y: top,
            width: typesettingWidth(pageWidth: pageWidth),
            height: max(1, paperFieldHeight(pageHeight: pageHeight)
                - interstitialFooterHeight - interstitialFooterTopPadding
                - top - attributionAndBreath)
        )
    }

    static func typesettingWidth(pageWidth: CGFloat) -> CGFloat {
        typesettingWidth(
            fieldWidth: paperFieldWidth(pageWidth: pageWidth)
        )
    }

    static func paperFieldWidth(pageWidth: CGFloat) -> CGFloat {
        max(1, pageWidth - (paperPadding * 2))
    }

    static func paperFieldHeight(pageHeight: CGFloat) -> CGFloat {
        max(1, pageHeight - (paperVerticalPadding * 2))
    }

    /// The field is the exact width left inside the paper padding. Keeping this
    /// overload beside the page-width calculation lets the renderer and
    /// paginator consume the same equation instead of growing two almost-equal
    /// notions of where a line ends.
    static func typesettingWidth(fieldWidth: CGFloat) -> CGFloat {
        max(
            1,
            fieldWidth
                - (inkPadding * 2)
                - (typesettingSafetyInset * 2)
        )
    }
}

private struct FolioLayoutMetrics: Equatable {
    var pageWidth: CGFloat
    var pageHeight: CGFloat
    var contentSizeCategory: UIContentSizeCategory

    /// The leaf reserves a real gutter for marginalia plus fixed header and
    /// final-leaf disposition furniture. Every leaf uses the same conservative
    /// measure so turning to the last one never makes its ink jump or clip.
    var contentWidth: CGFloat { FolioLeafMeasure.typesettingWidth(pageWidth: pageWidth) }

    /// Type grows with the leaf it is set on. A phone's leaf is narrower than
    /// 420 points and keeps exactly the sizes it was drawn with; an iPad's
    /// leaf is up to twice that, and phone-sized type across it ran ninety
    /// characters to the line. The cap keeps a line near sixty-five.
    /// Accessibility sizes are already large and are left to Dynamic Type.
    var typeScale: CGFloat {
        guard !contentSizeCategory.isAccessibilityCategory else { return 1 }
        return min(1.45, max(1, pageWidth / 420))
    }

    var contentHeight: CGFloat {
        let furnitureHeight: CGFloat = contentSizeCategory.isAccessibilityCategory ? 292 : 256
        return max(214, pageHeight - furnitureHeight)
    }
}

private enum FolioTitleDevice: String, Equatable {
    case heraldic
    case specimenLabel
    case letterhead
    case cabinetPlate
    case constellation
    case illuminatedInitial
    case quietRule
    case chapterMark
    case continuation
}

private enum FolioTextFlow: String, Equatable {
    case leading
    case centered
    case offset
}

/// Horizontal intent belongs to an individual block, not the whole leaf.
/// SwiftUI's TextAlignment has no justified case, so the compositor stores
/// its own value and hands the exact NSTextAlignment to TextKit.
private enum FolioParagraphAlignment: String, Equatable {
    case leading
    case centered
    case trailing
    case justified

    var frameAlignment: Alignment {
        switch self {
        case .leading, .justified: return .leading
        case .centered: return .center
        case .trailing: return .trailing
        }
    }

    var textAlignment: TextAlignment {
        switch self {
        case .leading, .justified: return .leading
        case .centered: return .center
        case .trailing: return .trailing
        }
    }

    var nsTextAlignment: NSTextAlignment {
        switch self {
        case .leading: return .left
        case .centered: return .center
        case .trailing: return .right
        case .justified: return .justified
        }
    }
}

private enum FolioMarginSide: String, Equatable {
    case leading
    case trailing
    case none
}

private enum FolioRulingStyle: String, Equatable {
    case none
    case field
    case ledger
    case correspondence
    case constellation
}

private enum FolioTypeface: String, Equatable {
    case literary
    case field
    case archival
    case dispatch
    case luminous
}

/// The broad spatial behavior of a leaf. This is deliberately smaller than a
/// template catalog: Page dialect supplies the family resemblance, while the
/// stable document seed chooses one of a few editorial arrangements.
private enum FolioSpatialStyle: String, Equatable {
    case heroPlate
    case fieldRail
    case cabinetRail
    case letterMargin
    case quietColumn
}

/// A resolved composition, not a skin. Pagination and rendering both consume
/// this exact value, so a wide title, narrow field-note measure, or tall
/// letterhead owns real paper instead of colliding with it after layout.
private struct FolioLeafComposition: Equatable {
    var seed: Int
    var dialect: LeafVisualDialectID
    var titleDevice: FolioTitleDevice
    var textFlow: FolioTextFlow
    var rulingStyle: FolioRulingStyle
    var typeface: FolioTypeface
    var spatialStyle: FolioSpatialStyle
    var regionPattern: LeafRegionPatternID
    var headerHeight: CGFloat
    var titleScale: CGFloat
    var deckScale: CGFloat
    var bodyScale: CGFloat
    var lineSpacingScale: CGFloat
    var leadingInset: CGFloat
    var trailingInset: CGFloat
    var topInset: CGFloat
    var decorationBudget: Int
    var marginaliaSide: FolioMarginSide
    var marginaliaReserve: CGFloat
    var ghostOpacity: Double
    var inkBleedOpacity: Double
    var titleUsesAccent: Bool
    var usesAccessibleAlignment: Bool
    /// Let one word in the opening sentence take the accent ink. Reserved for
    /// Pages set at display size — a short Page is a held-up sentence, and the
    /// landing word carries it. On a full leaf of prose the same trick reads as
    /// a stray highlighter.
    var accentsOpeningPhrase: Bool = false
    /// The leaf's own type scale, from `FolioLayoutMetrics.typeScale`. One on
    /// every phone.
    var typeScale: CGFloat = 1

    /// The neighboring Page may be a single sentence set at display size.
    /// A writing tip is prose and must use its own normal reading typography.
    var writingTipComposition: FolioLeafComposition {
        var result = self
        result.bodyScale = 1
        result.lineSpacingScale = 1
        result.accentsOpeningPhrase = false
        return result
    }

    func contentWidth(for role: FolioInkRole, metrics: FolioLayoutMetrics) -> CGFloat {
        contentWidth(for: role, baseContentWidth: metrics.contentWidth)
    }

    func contentWidth(for role: FolioInkRole, baseContentWidth: CGFloat) -> CGFloat {
        let titleNarrowing: CGFloat
        switch titleDevice {
        case .heraldic, .quietRule, .constellation:
            titleNarrowing = role == .title ? 18 : 0
        case .specimenLabel, .cabinetPlate:
            titleNarrowing = role == .title ? 10 : 0
        default:
            titleNarrowing = 0
        }
        return max(1, baseContentWidth - leadingInset - trailingInset - titleNarrowing)
    }

    /// Printed privacy copy shares its row with a shield. Pagination must
    /// reserve that same shield gutter or the label gains an unmeasured line
    /// when it reaches the real leaf.
    func textWidth(for role: FolioInkRole, metrics: FolioLayoutMetrics) -> CGFloat {
        let width = contentWidth(for: role, metrics: metrics)
        return role == .privacy ? max(1, width - 22) : width
    }

    func contentHeight(metrics: FolioLayoutMetrics) -> CGFloat {
        max(180, metrics.contentHeight - max(0, headerHeight - 32) - topInset)
    }

    func pointScale(for role: FolioInkRole) -> CGFloat {
        let scale: CGFloat
        switch role {
        case .title: scale = titleScale
        case .deck: scale = deckScale
        case .body, .readerHand: scale = bodyScale
        case .handwritten, .underlined, .readerUnderlined: scale = min(1.08, bodyScale + 0.03)
        case .provenance, .privacy: scale = min(1.02, bodyScale)
        }
        return scale * typeScale
    }

    func lineSpacing(for role: FolioInkRole) -> CGFloat {
        role.lineSpacing * lineSpacingScale * typeScale
    }

    func spacingAfter(for role: FolioInkRole) -> CGFloat {
        let titleBreath: CGFloat = titleDevice == .heraldic || titleDevice == .constellation ? 6 : 0
        return (role.spacingAfter * min(1.12, lineSpacingScale) + (role == .title ? titleBreath : 0)) * typeScale
    }

    func alignment(
        for role: FolioInkRole,
        text: String,
        blockID: String
    ) -> FolioParagraphAlignment {
        if usesAccessibleAlignment { return .leading }
        if role == .privacy { return .leading }
        let choice = Int(UInt(bitPattern: "\(seed)|\(blockID)".stableHash) % 100)
        switch role {
        case .title:
            if [.heraldic, .cabinetPlate, .constellation, .quietRule, .chapterMark].contains(titleDevice) {
                return .centered
            }
            return textFlow == .centered ? .centered : .leading
        case .deck:
            if textFlow == .centered { return .centered }
            return choice < 18 && text.count < 150 ? .trailing : .leading
        case .body:
            if text.count >= 190,
               [.literary, .dispatch, .luminous].contains(typeface),
               choice < 46 {
                return .justified
            }
            if text.count < 120, textFlow == .offset, choice < 22 {
                return .trailing
            }
            return textFlow == .centered && text.count < 180 ? .centered : .leading
        case .handwritten, .underlined:
            if choice < 28 { return .trailing }
            if choice < 43 { return .centered }
            return .leading
        case .provenance:
            return choice < 38 ? .trailing : .leading
        case .privacy:
            return .leading
        case .readerHand, .readerUnderlined:
            // The reader's writing keeps the way they wrote it: flush left,
            // never justified or set off as a pull-quote.
            return .leading
        }
    }

    func tracking(for role: FolioInkRole) -> CGFloat {
        switch (typeface, role) {
        case (.archival, .title): return 1.1
        case (.dispatch, .title): return 0.7
        case (_, .provenance), (_, .privacy): return 0.25
        default: return 0
        }
    }
}

private enum FolioLeafCompositor {
    private struct Grammar {
        var dialect: LeafVisualDialectID
        var titleDevices: [FolioTitleDevice]
        var textFlows: [FolioTextFlow]
        var rulingStyles: [FolioRulingStyle]
        var typeface: FolioTypeface
        var titleScale: ClosedRange<CGFloat>
        var bodyScale: ClosedRange<CGFloat>
        var decorationBudget: ClosedRange<Int>
        var ghostOpacity: ClosedRange<Double>
        var inkBleedOpacity: ClosedRange<Double>
        var titleUsesAccent: Bool
    }

    static func plan(
        for surface: SurfacePage,
        documentID: String,
        leafIndex: Int,
        metrics: FolioLayoutMetrics
    ) -> FolioLeafComposition {
        let grammar = grammar(for: surface)
        let seed = "\(documentID)|\(leafIndex)|leaf-composition-v1".stableHash
        let isContinuation = leafIndex > 0
        let displayAmplification = displayTypeAmplification(
            for: surface,
            isContinuation: isContinuation
        )
        let spatialStyle = resolvedSpatialStyle(
            dialect: grammar.dialect,
            isContinuation: isContinuation,
            seed: seed
        )
        let regionPattern = resolvedRegionPattern(
            for: surface,
            dialect: grammar.dialect,
            leafIndex: leafIndex,
            seed: seed,
            metrics: metrics
        )
        let titleDevice = isContinuation
            ? .continuation
            : pick(grammar.titleDevices, seed: seed, salt: 3)
        var textFlow = pick(grammar.textFlows, seed: seed, salt: 5)
        if regionPattern == .heroPlate {
            textFlow = .centered
        }
        if regionPattern == .continuous || metrics.contentSizeCategory.isAccessibilityCategory { textFlow = .leading }
        let ruling = pick(grammar.rulingStyles, seed: seed, salt: 7)
        let variation = unit(seed, salt: 11)
        let bodyVariation = unit(seed, salt: 13)
        let headerHeight = resolvedHeaderHeight(titleDevice, accessibility: metrics.contentSizeCategory.isAccessibilityCategory)
        var insets = resolvedInsets(flow: textFlow, seed: seed, accessibility: metrics.contentSizeCategory.isAccessibilityCategory)
        let decorationBudget = metrics.contentSizeCategory.isAccessibilityCategory ? 1
            : LeafMarginaliaDensity.resolve(
                metadata: surface.payload.metadata, documentID: documentID,
                leafIndex: leafIndex
            ).markBudget
        let marginaliaSide: FolioMarginSide
        let marginaliaReserve: CGFloat
        if decorationBudget == 0 || metrics.contentSizeCategory.isAccessibilityCategory {
            marginaliaSide = .none
            marginaliaReserve = 0
        } else if unit(seed, salt: 43) < 0.5 {
            marginaliaSide = .leading
            marginaliaReserve = resolvedMarginaliaReserve(
                style: spatialStyle,
                metrics: metrics,
                currentInsets: insets.leading + insets.trailing
            )
            insets.leading += marginaliaReserve
        } else {
            marginaliaSide = .trailing
            marginaliaReserve = resolvedMarginaliaReserve(
                style: spatialStyle,
                metrics: metrics,
                currentInsets: insets.leading + insets.trailing
            )
            insets.trailing += marginaliaReserve
        }

        return FolioLeafComposition(
            seed: seed,
            dialect: grammar.dialect,
            titleDevice: titleDevice,
            textFlow: textFlow,
            rulingStyle: ruling,
            typeface: grammar.typeface,
            spatialStyle: spatialStyle,
            regionPattern: regionPattern,
            headerHeight: headerHeight,
            titleScale: interpolate(grammar.titleScale, unit: variation),
            deckScale: (0.97 + bodyVariation * 0.08) * displayAmplification,
            bodyScale: interpolate(grammar.bodyScale, unit: bodyVariation) * displayAmplification,
            lineSpacingScale: 0.94 + unit(seed, salt: 17) * 0.14,
            leadingInset: insets.leading,
            trailingInset: insets.trailing,
            topInset: isContinuation ? 0 : (titleDevice == .illuminatedInitial ? 5 : 0),
            decorationBudget: decorationBudget,
            marginaliaSide: marginaliaSide,
            marginaliaReserve: marginaliaReserve,
            ghostOpacity: interpolate(grammar.ghostOpacity, unit: Double(unit(seed, salt: 23))),
            inkBleedOpacity: interpolate(grammar.inkBleedOpacity, unit: Double(unit(seed, salt: 29))),
            titleUsesAccent: grammar.titleUsesAccent,
            usesAccessibleAlignment: metrics.contentSizeCategory.isAccessibilityCategory,
            accentsOpeningPhrase: displayAmplification > 1.2,
            typeScale: metrics.typeScale
        )
    }

    /// Set a short Page like a short Page.
    ///
    /// Type scale was chosen entirely by dialect and a seeded variation, so a
    /// Page holding twelve words was set at the same size as one holding three
    /// hundred — and twelve words at reading size leaves most of the leaf empty
    /// while saying nothing about how much they matter. A book does the
    /// opposite: a page with one line on it sets that line large.
    ///
    /// This runs inside `plan`, before any text is measured, so the paginator
    /// sizes the leaf against the type it will actually draw. An amplified Page
    /// may therefore need a second leaf, which is correct — it is genuinely
    /// bigger now.
    ///
    /// Continuations are left alone. They are the middle of a Page already in
    /// flow, and re-sizing mid-thought would read as a mistake rather than as
    /// emphasis.
    static func displayTypeAmplification(
        for surface: SurfacePage,
        isContinuation: Bool
    ) -> CGFloat {
        guard !isContinuation else { return 1 }

        let prose = surface.payload.headline.count + surface.payload.body.count
        switch prose {
        case ..<70: return 1.50
        case 70..<130: return 1.30
        case 130..<220: return 1.14
        default: return 1
        }
    }

    private static func grammar(for surface: SurfacePage) -> Grammar {
        let dialect = resolvedDialect(for: surface)
        switch dialect {
        case .fieldJournal:
            return Grammar(dialect: dialect, titleDevices: [.heraldic, .specimenLabel, .quietRule], textFlows: [.centered, .leading, .offset], rulingStyles: [.field, .none], typeface: .field, titleScale: 1.03...1.22, bodyScale: 0.98...1.08, decorationBudget: 1...3, ghostOpacity: 0.025...0.055, inkBleedOpacity: 0.55...0.90, titleUsesAccent: false)
        case .correspondence:
            return Grammar(dialect: dialect, titleDevices: [.letterhead, .quietRule, .specimenLabel], textFlows: [.leading, .offset], rulingStyles: [.correspondence, .none], typeface: .dispatch, titleScale: 0.94...1.08, bodyScale: 0.98...1.04, decorationBudget: 1...3, ghostOpacity: 0.018...0.042, inkBleedOpacity: 0.32...0.62, titleUsesAccent: true)
        case .weatherCabinet:
            return Grammar(dialect: dialect, titleDevices: [.cabinetPlate, .specimenLabel, .constellation], textFlows: [.leading, .offset], rulingStyles: [.ledger, .constellation, .none], typeface: .archival, titleScale: 0.96...1.12, bodyScale: 0.96...1.03, decorationBudget: 1...3, ghostOpacity: 0.018...0.045, inkBleedOpacity: 0.28...0.54, titleUsesAccent: true)
        case .archive:
            return Grammar(dialect: dialect, titleDevices: [.specimenLabel, .chapterMark, .quietRule], textFlows: [.leading, .offset], rulingStyles: [.ledger, .none], typeface: .archival, titleScale: 0.94...1.10, bodyScale: 0.97...1.04, decorationBudget: 0...2, ghostOpacity: 0.045...0.082, inkBleedOpacity: 0.22...0.48, titleUsesAccent: true)
        case .grimoire:
            return Grammar(dialect: dialect, titleDevices: [.constellation, .chapterMark, .illuminatedInitial], textFlows: [.leading, .centered], rulingStyles: [.constellation, .none], typeface: .luminous, titleScale: 1.02...1.18, bodyScale: 0.98...1.06, decorationBudget: 1...3, ghostOpacity: 0.045...0.075, inkBleedOpacity: 0.58...0.92, titleUsesAccent: true)
        case .quotation:
            return Grammar(dialect: dialect, titleDevices: [.quietRule, .illuminatedInitial], textFlows: [.centered, .leading], rulingStyles: [.none], typeface: .literary, titleScale: 1.05...1.26, bodyScale: 1.00...1.08, decorationBudget: 0...2, ghostOpacity: 0.012...0.032, inkBleedOpacity: 0.18...0.36, titleUsesAccent: false)
        case .atlas:
            return Grammar(dialect: dialect, titleDevices: [.specimenLabel, .cabinetPlate, .chapterMark], textFlows: [.leading, .offset], rulingStyles: [.ledger, .field], typeface: .field, titleScale: 0.96...1.12, bodyScale: 0.96...1.04, decorationBudget: 1...3, ghostOpacity: 0.025...0.052, inkBleedOpacity: 0.35...0.68, titleUsesAccent: true)
        case .illuminatedPlate:
            return Grammar(dialect: dialect, titleDevices: [.illuminatedInitial, .quietRule, .chapterMark], textFlows: [.centered, .leading], rulingStyles: [.none], typeface: .literary, titleScale: 0.98...1.14, bodyScale: 0.96...1.02, decorationBudget: 1...3, ghostOpacity: 0.010...0.025, inkBleedOpacity: 0.16...0.32, titleUsesAccent: false)
        case .storybook:
            return Grammar(dialect: dialect, titleDevices: [.chapterMark, .constellation, .heraldic], textFlows: [.leading, .centered], rulingStyles: [.none, .constellation], typeface: .literary, titleScale: 1.02...1.20, bodyScale: 0.99...1.07, decorationBudget: 1...3, ghostOpacity: 0.035...0.065, inkBleedOpacity: 0.42...0.76, titleUsesAccent: false)
        case .plainLeaf:
            return Grammar(dialect: dialect, titleDevices: [.quietRule, .specimenLabel], textFlows: [.leading, .offset], rulingStyles: [.field, .none], typeface: .literary, titleScale: 0.98...1.12, bodyScale: 0.98...1.05, decorationBudget: 0...2, ghostOpacity: 0.025...0.048, inkBleedOpacity: 0.28...0.58, titleUsesAccent: false)
        }
    }

    private static func resolvedDialect(for surface: SurfacePage) -> LeafVisualDialectID {
        if let raw = surface.payload.metadata["leafVisualDialect"],
           let explicit = LeafVisualDialectID(rawValue: raw) {
            return explicit
        }
        let tags = Set((surface.payload.metadata["tags"] ?? "")
            .components(separatedBy: CharacterSet(charactersIn: ",|;"))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() })
        if !tags.isDisjoint(with: Set(["play", "playful", "mission", "field", "dare"])) { return .fieldJournal }
        if !tags.isDisjoint(with: Set(["letter", "dispatch", "postage"])) { return .correspondence }
        if !tags.isDisjoint(with: Set(["weather", "sky", "forecast"])) { return .weatherCabinet }
        if !tags.isDisjoint(with: Set(["map", "compass", "place", "location"])) { return .atlas }

        switch surface.type {
        // A Spell is an instruction copied out of somebody else's practice, so
        // it takes the grimoire hand rather than the field-journal one.
        case .spell:
            return .grimoire
        // A recipe is a page out of somebody's kitchen notebook.
        case .recipe:
            return .fieldJournal
        case .diary, .souvenir, .body, .fuel, .wickerDare, .gamePage, .plainPage:
            return .fieldJournal
        case .letter, .note, .gossip, .pactDispatch, .facultyResearch,
             .supportGuild, .inkrestOfficeHours:
            return .correspondence
        case .mood, .weather, .todaysSky:
            return .weatherCabinet
        case .aboutYou, .creatorNote, .bookOfYou, .bookRemembered,
             .bookConnections, .bookNotices, .neighbours, .inventory, .bindery,
             .bookPocket, .packPage, .calendar, .helpTips, .radio,
             .frontMatter:
            return .archive
        case .lore, .bookFae, .faeBargain, .tarot, .wordNegotiation,
             .theBleed, .askTheBook, .twoReadings, .enchantment,
             .glowInvitation:
            return .grimoire
        case .quotes, .affirmations, .rest, .quip, .bookAside:
            return .quotation
        case .location, .anchor, .wonderCompass, .marginsAtlas, .bookJump:
            return .atlas
        case .illuminatedPhoto, .illustration:
            return .illuminatedPlate
        case .narrativeOS, .taleBound, .academyClass, .elective,
             .festival, .welcome, .castBond, .pactVerdict, .pactErrand:
            return .storybook
        }
    }

    private static func resolvedHeaderHeight(_ device: FolioTitleDevice, accessibility: Bool) -> CGFloat {
        let base: CGFloat
        switch device {
        case .heraldic, .constellation: base = 58
        case .cabinetPlate, .chapterMark: base = 48
        case .letterhead, .illuminatedInitial: base = 44
        case .specimenLabel, .quietRule: base = 38
        case .continuation: base = 30
        }
        return accessibility ? min(base, 44) : base
    }

    private static func resolvedSpatialStyle(
        dialect: LeafVisualDialectID,
        isContinuation: Bool,
        seed: Int
    ) -> FolioSpatialStyle {
        switch dialect {
        case .fieldJournal, .atlas:
            return .fieldRail
        case .correspondence:
            return .letterMargin
        case .weatherCabinet, .archive:
            return .cabinetRail
        case .grimoire, .storybook:
            return !isContinuation && unit(seed, salt: 61) < 0.62
                ? .heroPlate
                : .fieldRail
        case .quotation, .illuminatedPlate:
            return .quietColumn
        case .plainLeaf:
            return unit(seed, salt: 67) < 0.44 ? .fieldRail : .quietColumn
        }
    }

    /// Selects a measured flow grammar, not a painted template. Page families
    /// keep a recognizable editorial rhythm. Brief authored matter can use
    /// theatrical regions; prose and accessibility keep one reading column.
    private static func resolvedRegionPattern(
        for surface: SurfacePage,
        dialect: LeafVisualDialectID,
        leafIndex: Int,
        seed: Int,
        metrics: FolioLayoutMetrics
    ) -> LeafRegionPatternID {
        guard !metrics.contentSizeCategory.isAccessibilityCategory else {
            return .continuous
        }

        // A prose continuation has no new semantic section. Preserve its
        // reading column rather than slicing a paragraph into decorative fields.
        guard leafIndex == 0 else { return .continuous }
        let body = surface.pagesRisingLeafBody.trimmingCharacters(in: .whitespacesAndNewlines)
        let visibleCharacterCount = [surface.prompt, surface.payload.headline, surface.detail, body]
            .reduce(0) { $0 + $1.count }
        let isSingleShortThought = body.count <= 220 && !body.contains("\n") && visibleCharacterCount <= 520
        if let raw = surface.payload.metadata["leafRegionPattern"],
           let explicit = LeafRegionPatternID(rawValue: raw) {
            // Multi-field recipes remain an authored option for brief matter.
            // Substantial prose always uses the complete measured column.
            return isSingleShortThought ? explicit : .continuous
        }
        if dialect == .quotation, isSingleShortThought { return .heroPlate }
        if dialect == .illuminatedPlate, body.isEmpty { return .sectionedCabinet }
        return .continuous
    }

    /// Marginalia owns paper before the paginator runs. On a narrow phone this
    /// intentionally creates another leaf instead of drawing a moth over a
    /// sentence. Always leave a viable reading column, even on compact Books.
    private static func resolvedMarginaliaReserve(
        style: FolioSpatialStyle,
        metrics: FolioLayoutMetrics,
        currentInsets: CGFloat
    ) -> CGFloat {
        // On a phone, prose is still the main object on the leaf. Marginalia
        // may borrow a narrow rail, but it must never turn the reading measure
        // into a receipt. Larger marks can fall into the lower blank field (or
        // decline to print) instead of taking another forty points from every
        // line of ink.
        let desired: CGFloat
        switch style {
        case .heroPlate: desired = 18
        case .fieldRail: desired = 28
        case .cabinetRail: desired = 26
        case .letterMargin: desired = 24
        case .quietColumn: desired = 18
        }
        // Preserve roughly four fifths of the typesetting field, with a
        // comfortable literary floor on ordinary phones. Very small Books use
        // the available measure rather than manufacturing width off-paper.
        let minimumReadingMeasure = min(
            220,
            max(176, metrics.contentWidth * 0.82)
        )
        let available = max(
            0,
            metrics.contentWidth - currentInsets - minimumReadingMeasure
        )
        return min(desired, available)
    }

    private static func resolvedInsets(
        flow: FolioTextFlow,
        seed: Int,
        accessibility: Bool
    ) -> (leading: CGFloat, trailing: CGFloat) {
        guard !accessibility else { return (0, 0) }
        switch flow {
        case .leading: return (0, 0)
        // Alignment already centers the type. These are only a little breath,
        // not a second pair of page margins.
        case .centered: return (4 + unit(seed, salt: 31) * 4, 4 + unit(seed, salt: 37) * 4)
        case .offset:
            return unit(seed, salt: 41) < 0.5 ? (8, 0) : (0, 8)
        }
    }

    private static func pick<T>(_ values: [T], seed: Int, salt: Int) -> T {
        values[Int(UInt(bitPattern: (seed &+ salt &* 7_919).stableScramble) % UInt(values.count))]
    }

    private static func unit(_ seed: Int, salt: Int) -> CGFloat {
        let raw = UInt(bitPattern: (seed &+ salt &* 4_049).stableScramble) % 10_000
        return CGFloat(raw) / 9_999
    }

    private static func interpolate(_ range: ClosedRange<CGFloat>, unit: CGFloat) -> CGFloat {
        range.lowerBound + (range.upperBound - range.lowerBound) * unit
    }

    private static func interpolate(_ range: ClosedRange<Double>, unit: Double) -> Double {
        range.lowerBound + (range.upperBound - range.lowerBound) * unit
    }

    private static func integer(in range: ClosedRange<Int>, seed: Int, salt: Int) -> Int {
        let count = max(1, range.upperBound - range.lowerBound + 1)
        return range.lowerBound + Int(UInt(bitPattern: (seed &+ salt &* 2_977).stableScramble) % UInt(count))
    }
}

private enum FolioTextRegionKind: String, Equatable {
    case primary
    case secondary
    case margin
    case provenance
    case media
}

/// A real measured rectangle in the printable field. Regions carry semantic
/// permissions and reading order; they are not arbitrary decorations. A
/// fragment can only enter a compatible region, and overflow walks the
/// region chain before asking the paginator for another leaf.
private struct FolioTextRegion: Identifiable, Equatable {
    var id: String
    var kind: FolioTextRegionKind
    var frame: CGRect
    var allowedRoles: [FolioInkRole]
    var maximumBlocks: Int? = nil

    func accepts(_ role: FolioInkRole) -> Bool {
        allowedRoles.contains(role.layoutRole)
    }
}

/// One measured piece of a sentence-tip leaf: the label, the sentence to look
/// at, and what the Book says about it.
private struct FolioWritingTipBlock {
    var text: String
    var role: FolioInkRole
    var alignment: FolioParagraphAlignment
    var pointSize: CGFloat
    var height: CGFloat
    var gapAfter: CGFloat
}

/// The tip's reading blocks, then its foot: the sign-off on one side and the
/// Book's handwritten aside on the other. The aside is measured with the rest,
/// so a tip that fits always has its margin note and the note never depends on
/// leftover paper.
private struct FolioWritingTipLayout {
    var blocks: [FolioWritingTipBlock]
    var aside: FolioWritingTipBlock
    var signOffWidth: CGFloat
    var asideWidth: CGFloat
    /// Aside under the sign-off instead of beside it, at accessibility sizes.
    var stacksFoot: Bool

    static let signOffHeight: CGFloat = 26

    var readingHeight: CGFloat { blocks.reduce(0) { $0 + $1.height + $1.gapAfter } }
    var footHeight: CGFloat {
        stacksFoot ? Self.signOffHeight + 6 + aside.height : max(Self.signOffHeight, aside.height)
    }
    /// The sign-off row was always outside the tip's bounds; only the part of
    /// the foot that stands taller than it counts against them.
    var heightAgainstBounds: CGFloat { readingHeight + max(0, footHeight - Self.signOffHeight) }
}

/// A turn of visual paper between two complete Pages. It deliberately has no
/// Page type of its own: the neighboring documents keep their identity and
/// numbering, while this leaf acts as binding-space between them.
private enum FolioInterstitialKind: Equatable {
    case marginalia
    case quotation(InterleafCuration.Text)
    /// A chart of one of the reader's own places, come across between two
    /// Pages rather than looked up in a room.
    case placePlate(leaf: GazetteerLeaf)
    case libraryPhoto(request: FolioPreparedIlluminationRequest)
    case illustration(assetName: String)

    var fillsLeafWithArtwork: Bool {
        switch self {
        case .libraryPhoto, .illustration: return true
        default: return false
        }
    }

    var quoteAttribution: String {
        switch self {
        case .quotation(let text): return text.attribution
        default: return ""
        }
    }

    var carriesMarginalia: Bool {
        switch self {
        case .marginalia, .quotation:
            return true
        case .placePlate, .libraryPhoto, .illustration:
            return false
        }
    }
}

private struct FolioLeaf: Identifiable, Equatable {
    var id: String
    var documentID: String
    /// The visible paper this leaf was paginated against. A page-curl
    /// controller owns a wider transition canvas, so asking the host for its
    /// proposed size can silently typeset beyond the actual fore-edge.
    var pageSize: CGSize
    var surface: SurfacePage
    var fragments: [FolioFragment]
    var inkRegions: [FolioTextRegion] = []
    var textRange: ClosedRange<Int>
    var documentLeafIndex: Int
    var documentLeafCount: Int
    var globalLeafIndex: Int
    var globalLeafCount: Int
    var ghostText: String?
    var composition: FolioLeafComposition
    var decorationRecipe: LeafDecorationRecipe
    var inkUsedHeight: CGFloat
    var interactionKind: FolioInteractionLeafKind? = nil
    var controlPageIndex = 0
    /// Interaction is another measured block. When there is honest room it
    /// shares the final reading leaf; otherwise it receives a leaf of its own.
    var interactionPlacement: CGRect? = nil
    /// Boundary paper belongs to neither neighboring Page. Page-local leaves
    /// never carry this value, so a multi-leaf Page remains uninterrupted.
    var interstitialKind: FolioInterstitialKind? = nil
    /// The Book running out of what it set for tonight. Carried as a real leaf
    /// so both pagers reach it with their ordinary index arithmetic, instead of
    /// each growing a special case at the end of the block.
    var isEnding: Bool = false

    var isInterstitial: Bool { interstitialKind != nil }
    var isFullLeafArtworkInterstitial: Bool { interstitialKind?.fillsLeafWithArtwork == true }
    /// Retains the old smoke-test vocabulary while making the stronger
    /// document-boundary contract explicit in the model.
    var isDecorationPlate: Bool { isInterstitial }

    var isFirstDocumentLeaf: Bool { documentLeafIndex == 0 }
    var isLastDocumentLeaf: Bool { documentLeafIndex == documentLeafCount - 1 }

    var keepNeedsAuthoredContinuation: Bool {
        surface.payload.metadata["authoredStoryNodeID"] != nil
            || surface.payload.metadata["authoredMissionOffer"] == "true"
    }

    /// The next Page is already in the binding. Resolve the visible handoff
    /// from those leaves, before saving/dismissal publishes a replacement desk.
    /// A reader who turned elsewhere while the ink sank keeps that position.
    static func preparedSuccessor(
        after documentID: String,
        currentLeafID: String?,
        in leaves: [FolioLeaf],
        isSpread: Bool = false
    ) -> FolioLeaf? {
        guard let currentIndex = leaves.firstIndex(where: { $0.id == currentLeafID }) else { return nil }
        let visibleIndices = isSpread
            ? [currentIndex - currentIndex % 2, currentIndex - currentIndex % 2 + 1]
            : [currentIndex]
        guard let departingIndex = visibleIndices.last(where: {
            leaves.indices.contains($0) && leaves[$0].documentID == documentID
                && !leaves[$0].isEnding && !leaves[$0].isInterstitial
        }) else { return nil }
        return leaves.dropFirst(departingIndex + 1).first {
            $0.isEnding || (!$0.isInterstitial && $0.documentID != documentID)
        }
    }

    /// One emergence per Page or interleaf in this folio's reading session.
    /// Page identity survives changes to pagination, font size and curl hosts.
    var inkEmergenceID: String? {
        if isInterstitial { return "interleaf|\(documentID)" }
        guard isFirstDocumentLeaf else { return nil }
        return "page|\(documentID)"
    }

    var decorativeMarginNote: String? {
        if interactionKind == .generationRequest { return "Psst. Tell me to start." }
        if interactionKind == .conversation { return "Come talk to me." }
        if interactionKind == .response { return "Your ink goes here." }
        if interactionKind == .storyChoices { return "Three paths are scratching at the paper." }
        guard documentLeafCount > 1 else { return nil }
        if isFirstDocumentLeaf { return "It wouldn't all sit still. Turn me." }
        if isLastDocumentLeaf { return "I caught the last loose lines here." }
        return documentLeafIndex.isMultiple(of: 2)
            ? "It ran over. I put it here."
            : "More ink hiding under the leaf."
    }
}

private struct FolioFragment: Identifiable, Equatable {
    enum Content: Equatable {
        case text(String)
        case image(FolioMedia)
    }

    var id: String
    var content: Content
    var role: FolioInkRole
    var textRange: ClosedRange<Int>
    var measuredHeight: CGFloat
    var pointSize: CGFloat
    var spacingAfter: CGFloat
    var alignment: FolioParagraphAlignment = .leading
    /// Exact paper-field coordinates resolved by the paginator. Rendering does
    /// not infer a new width or stack order from UIKit's page-curl canvas.
    var placement: CGRect = .zero

    var plainText: String? {
        guard case .text(let text) = content else { return nil }
        return text
    }
}

/// A kept Share Sheet receipt translated into the material vocabulary of the
/// folio. The archive Page remains authoritative; this is only the handful of
/// fields needed to draw and inspect the loose object tucked into today's
/// binding.
private struct FolioEphemeraArtifact: Equatable {
    enum Kind: String, Equatable {
        case link
        case text
        case image
        case file
        case mixed

        var title: String {
            switch self {
            case .link: return "Web clipping"
            case .text: return "Loose note"
            case .image: return "Photograph"
            case .file: return "Tucked file"
            case .mixed: return "Mixed scrap"
            }
        }

        var symbolName: String {
            switch self {
            case .link: return "link"
            case .text: return "note.text"
            case .image: return "photo.on.rectangle.angled"
            case .file: return "doc"
            case .mixed: return "square.stack.3d.up"
            }
        }
    }

    var id: String
    var kind: Kind
    var title: String
    var body: String
    var sourceName: String
    var urlString: String?
    var imagePath: String?
    var attachments: [BookPageExternalAttachment]
    var seed: Int

    init?(surface: SurfacePage) {
        let metadata = surface.payload.metadata
        guard metadata["pagesRisingEphemera"] == "true"
                || metadata["externalShare"] == "true" else {
            return nil
        }

        let tags = (metadata["tags"] ?? "")
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        let taggedKind = tags.first(where: { $0.hasPrefix("external-kind:") })
            .map { String($0.dropFirst("external-kind:".count)) }
        let imagePath = surface.mediaAssets.first(where: {
            $0.kind == .renderedImageFile && !$0.isPagewrightPDF
        })?.reference
        let resolvedKind = Kind(rawValue: metadata["ephemeraKind"] ?? taggedKind ?? "")
            ?? (imagePath == nil ? .text : .image)
        let resolvedID = metadata["keptPageID"]?.nonEmpty ?? surface.id
        let resolvedAttachments: [BookPageExternalAttachment]
        if let encoded = metadata["externalAttachments"]?.data(using: .utf8),
           let decoded = try? JSONDecoder().decode(
               [BookPageExternalAttachment].self,
               from: encoded
           ) {
            resolvedAttachments = decoded
        } else {
            resolvedAttachments = []
        }

        self.kind = resolvedKind
        self.id = resolvedID
        self.title = metadata["sourceTitle"]?.nonEmpty
            ?? surface.prompt.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty
            ?? resolvedKind.title
        self.body = surface.pagesRisingReadingBody
            .trimmingCharacters(in: .whitespacesAndNewlines)
        self.sourceName = metadata["sourceName"]?.nonEmpty ?? "another app"
        self.urlString = metadata["url"]?.nonEmpty
        self.imagePath = imagePath
        self.attachments = resolvedAttachments
        self.seed = resolvedID.stableHash
    }

    var label: String {
        "\(kind.title): \(title)"
    }

    var previewBody: String {
        var text = body
        if let urlString {
            text = text.replacingOccurrences(of: urlString, with: "")
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

private enum FolioMedia: Equatable {
    var hasSeparatePigment: Bool {
        switch self {
        case .illuminated, .illuminatedLibraryPhoto, .ephemera: true
        default: false
        }
    }
    case asset(name: String, label: String)
    case fittedAsset(name: String, label: String)
    case file(path: String, label: String)
    case fittedFile(path: String, label: String)
    case photoLibrary(identifier: String, label: String)
    case fittedPhotoLibrary(identifier: String, label: String)
    case illuminatedLibraryPhoto(
        request: FolioPreparedIlluminationRequest,
        fallbackDecoration: LeafDecorationRecipe,
        label: String
    )
    case illuminated(draft: IlluminatedPhotoDraft, label: String)
    case ephemera(FolioEphemeraArtifact)
    /// A chart of one of the reader's places, on the paper between two Pages.
    case placePlate(leaf: GazetteerLeaf, frame: CGSize)

    var label: String {
        switch self {
        case .asset(_, let label), .fittedAsset(_, let label),
             .file(_, let label), .fittedFile(_, let label),
             .photoLibrary(_, let label), .fittedPhotoLibrary(_, let label),
             .illuminatedLibraryPhoto(_, _, let label),
             .illuminated(_, let label):
            return label
        case .ephemera(let artifact):
            return artifact.label
        case .placePlate(let leaf, _):
            return leaf.title
        }
    }
}

/// One piece of a leaf the reader asked the Book to hold closer.
///
/// The UUID belongs to this act of inspection, not to the underlying asset. A
/// reader can close a picture and tap the same one again without SwiftUI
/// mistaking it for an already-presented sheet destination.
private struct FolioInspectableArtifact: Identifiable {
    enum Content {
        case media(FolioMedia)
        case marginalia(IlluminationAsset)
        case handwriting(String)
        case ephemera(FolioEphemeraArtifact)
    }

    let id = UUID()
    var content: Content
    var label: String
    var accent: Color
    var rotationDegrees: Double = 0

    static func media(_ media: FolioMedia, accent: Color) -> Self {
        if case .ephemera(let artifact) = media {
            return Self(
                content: .ephemera(artifact),
                label: artifact.label,
                accent: accent
            )
        }
        return Self(content: .media(media), label: media.label, accent: accent)
    }

    static func marginalia(_ asset: IlluminationAsset, accent: Color) -> Self {
        Self(
            content: .marginalia(asset),
            label: asset.folioInspectionTitle,
            accent: accent
        )
    }

    static func handwriting(_ text: String, accent: Color) -> Self {
        Self(content: .handwriting(text), label: "Handwritten in the margin", accent: accent)
    }
}

/// Tarot uses the same zoomable full-screen inspector as illustrated leaves.
/// Only a revealed face receives this modifier; opening it never turns the
/// next card or changes a saved draw.
private struct TarotCardPreviewOnTap: ViewModifier {
    let card: TarotCardDefinition
    let isReversed: Bool
    @State private var inspectedArtifact: FolioInspectableArtifact?

    func body(content: Content) -> some View {
        content
            .accessibilityHidden(true)
            .overlay {
                Button {
                    BookFeedback.pressTick()
                    var artifact = FolioInspectableArtifact.media(
                        .fittedAsset(name: card.assetName, label: "\(card.name)\(isReversed ? ", reversed" : "")"),
                        accent: BookPalette.violet
                    )
                    artifact.rotationDegrees = isReversed ? 180 : 0
                    inspectedArtifact = artifact
                } label: {
                    Color.clear.contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Open \(card.name)\(isReversed ? ", reversed" : "") full screen")
                .accessibilityValue(TarotDeck.marginalia(for: card.id)?.accessibleDescription ?? "")
                .accessibilityHint("Pinch or double-tap the preview to look closer")
            }
            .fullScreenCover(item: $inspectedArtifact) { artifact in
                FolioExpandedArtifactView(artifact: artifact)
            }
    }
}

extension View {
    func tarotCardPreviewOnTap(_ card: TarotCardDefinition, isReversed: Bool = false) -> some View {
        modifier(TarotCardPreviewOnTap(card: card, isReversed: isReversed))
    }
}

private extension IlluminationAsset {
    /// Paper, tape, wear, and watermarks remain physical furniture. Everything
    /// with a mark of its own — including the Pixie, goblins, botanicals,
    /// stamps, scraps, portraits, and scribbles — may be brought closer.
    var folioInspectionTitle: String {
        id
            .replacingOccurrences(of: "illumination_", with: "")
            .replacingOccurrences(of: "marginalia_", with: "")
            .replacingOccurrences(of: "academy_note_", with: "")
            .replacingOccurrences(of: "academy_warning_", with: "")
            .replacingOccurrences(of: "doodle_", with: "")
            .replacingOccurrences(of: "stamp_", with: "")
            .replacingOccurrences(of: "_", with: " ")
            .capitalized
    }
}

private enum FolioInkRole: Equatable {
    case title
    case deck
    case body
    case handwritten
    case underlined
    /// The reader's own words, in their hand and ink. Laid out wherever the
    /// Book's prose may go; only the hand changes.
    case readerHand
    /// The reader's own words that the Book has underlined.
    case readerUnderlined
    case provenance
    case privacy

    /// The role whose place on the leaf this one takes: the reader's writing
    /// sits where prose or a marked line would, so the region plans don't
    /// need to know whose hand it is.
    var layoutRole: FolioInkRole {
        switch self {
        case .readerHand: return .body
        case .readerUnderlined: return .underlined
        default: return self
        }
    }

    var isReaders: Bool { self == .readerHand || self == .readerUnderlined }

    var textStyle: UIFont.TextStyle {
        switch self {
        case .title: return .title2
        case .deck: return .body
        case .body, .readerHand: return .body
        case .handwritten, .underlined, .readerUnderlined: return .callout
        case .provenance, .privacy: return .footnote
        }
    }

    var basePointSize: CGFloat {
        switch self {
        case .title: return 25
        case .deck: return 17
        case .body: return 17.5
        // A hand sits smaller on its line than print does; these match the
        // serif's apparent size rather than its nominal one.
        case .readerHand: return 19
        case .readerUnderlined: return 17.5
        case .handwritten, .underlined: return 16
        case .provenance, .privacy: return 13
        }
    }

    var lineSpacing: CGFloat {
        switch self {
        case .title: return 2
        case .deck: return 3
        case .body, .readerHand: return 4
        case .handwritten, .underlined, .readerUnderlined: return 3
        case .provenance, .privacy: return 2
        }
    }

    var spacingAfter: CGFloat {
        switch self {
        case .title: return 14
        case .deck: return 12
        case .body, .readerHand: return 11
        case .handwritten: return 13
        case .underlined, .readerUnderlined: return 10
        case .provenance, .privacy: return 8
        }
    }

    func uiFont(category: UIContentSizeCategory, composition: FolioLeafComposition) -> UIFont {
        let traits = UITraitCollection(preferredContentSizeCategory: category)
        let resolvedPointSize = basePointSize * composition.pointScale(for: self)
        let base = uiFont(pointSize: resolvedPointSize, composition: composition)
        return UIFontMetrics(forTextStyle: textStyle).scaledFont(for: base, compatibleWith: traits)
    }

    /// Rebuilds the exact face used during TextKit pagination after its scaled
    /// point size has been stored on a fragment. SwiftUI's `Text` can adopt the
    /// page-curl transition canvas as an ideal single-line width; UILabel stays
    /// pinned to the paper measure and uses the same wrapping engine as the
    /// paginator.
    func uiFont(pointSize: CGFloat, composition: FolioLeafComposition) -> UIFont {
        let base: UIFont
        switch self {
        case .title:
            base = FolioTypography.titleFont(
                size: pointSize,
                typeface: composition.typeface,
                device: composition.titleDevice
            )
        case .deck:
            base = FolioTypography.deckFont(size: pointSize, typeface: composition.typeface)
        case .body:
            base = FolioTypography.bodyFont(size: pointSize, typeface: composition.typeface)
        case .handwritten:
            base = BookHand.book.uiFont(pointSize)
        case .readerHand, .readerUnderlined:
            base = BookHand.reader.uiFont(pointSize)
        case .underlined:
            base = FolioTypography.serifFont(size: pointSize, weight: .semibold)
        case .provenance, .privacy:
            base = composition.typeface == .archival
                ? .monospacedSystemFont(ofSize: pointSize, weight: .medium)
                : .systemFont(ofSize: pointSize, weight: .semibold)
        }
        return base
    }

    func swiftUIFont(pointSize: CGFloat, composition: FolioLeafComposition? = nil) -> Font {
        let typeface = composition?.typeface ?? .literary
        let device = composition?.titleDevice ?? .quietRule
        switch self {
        case .title:
            return FolioTypography.swiftTitleFont(size: pointSize, typeface: typeface, device: device)
        case .deck:
            return FolioTypography.swiftDeckFont(size: pointSize, typeface: typeface)
        case .body:
            return FolioTypography.swiftBodyFont(size: pointSize, typeface: typeface)
        case .handwritten:
            if UIFont(name: BookHand.book.fontName, size: pointSize) != nil {
                return BookHand.book.font(fixedSize: pointSize)
            }
            return .system(size: pointSize, weight: .regular, design: .serif).italic()
        case .readerHand, .readerUnderlined:
            return BookHand.reader.font(fixedSize: pointSize)
        case .underlined:
            return .system(size: pointSize, weight: .semibold, design: .serif)
        case .provenance, .privacy:
            return .system(
                size: pointSize,
                weight: typeface == .archival ? .medium : .semibold,
                design: typeface == .archival ? .monospaced : .default
            )
        }
    }
}

private enum FolioTypography {
    static func titleFont(size: CGFloat, typeface: FolioTypeface, device: FolioTitleDevice) -> UIFont {
        switch (typeface, device) {
        case (.dispatch, _):
            return serifItalicFont(size: size)
        case (.archival, .specimenLabel), (.archival, .cabinetPlate):
            return .monospacedSystemFont(ofSize: size, weight: .semibold)
        case (.field, .specimenLabel):
            return .systemFont(ofSize: size, weight: .semibold)
        default:
            return serifFont(size: size, weight: .semibold)
        }
    }

    static func deckFont(size: CGFloat, typeface: FolioTypeface) -> UIFont {
        switch typeface {
        case .dispatch, .luminous: return serifItalicFont(size: size)
        case .archival: return .monospacedSystemFont(ofSize: size, weight: .regular)
        default: return serifFont(size: size, weight: .regular)
        }
    }

    static func bodyFont(size: CGFloat, typeface: FolioTypeface) -> UIFont {
        switch typeface {
        case .field, .literary, .dispatch, .luminous: return serifFont(size: size, weight: .regular)
        case .archival: return serifFont(size: size, weight: .regular)
        }
    }

    static func swiftTitleFont(size: CGFloat, typeface: FolioTypeface, device: FolioTitleDevice) -> Font {
        switch (typeface, device) {
        case (.dispatch, _):
            return .system(size: size, weight: .medium, design: .serif).italic()
        case (.archival, .specimenLabel), (.archival, .cabinetPlate):
            return .system(size: size, weight: .semibold, design: .monospaced)
        case (.field, .specimenLabel):
            return .system(size: size, weight: .semibold, design: .rounded)
        default:
            return .system(size: size, weight: .semibold, design: .serif)
        }
    }

    static func swiftDeckFont(size: CGFloat, typeface: FolioTypeface) -> Font {
        switch typeface {
        case .dispatch, .luminous:
            return .system(size: size, weight: .regular, design: .serif).italic()
        case .archival:
            return .system(size: size, weight: .regular, design: .monospaced)
        default:
            return .system(size: size, weight: .regular, design: .serif)
        }
    }

    static func swiftBodyFont(size: CGFloat, typeface: FolioTypeface) -> Font {
        .system(size: size, weight: .regular, design: .serif)
    }

    static func serifFont(size: CGFloat, weight: UIFont.Weight) -> UIFont {
        let base = UIFont.systemFont(ofSize: size, weight: weight)
        guard let descriptor = base.fontDescriptor.withDesign(.serif) else { return base }
        return UIFont(descriptor: descriptor, size: size)
    }

    static func serifItalicFont(size: CGFloat) -> UIFont {
        let base = serifFont(size: size, weight: .regular)
        guard let descriptor = base.fontDescriptor.withSymbolicTraits(.traitItalic) else {
            return .italicSystemFont(ofSize: size)
        }
        return UIFont(descriptor: descriptor, size: size)
    }
}

/// Builds the printable rectangles consumed by both TextKit pagination and
/// SwiftUI rendering. Exact offsets vary gently from the stable composition
/// seed, but every region remains inside the same measured paper contract.
private enum FolioLeafRegionPlanner {
    static func regions(
        for composition: FolioLeafComposition,
        metrics: FolioLayoutMetrics
    ) -> [FolioTextRegion] {
        let top = 14 + composition.topInset
        let contentHeight = composition.contentHeight(metrics: metrics)
        let baseX = FolioLeafMeasure.inkPadding + FolioLeafMeasure.typesettingSafetyInset
        let mainX = baseX + composition.leadingInset
        let mainWidth = composition.contentWidth(for: .body, metrics: metrics)
        let bottom = top + contentHeight

        func frame(
            x: CGFloat,
            y: CGFloat,
            width: CGFloat,
            height: CGFloat
        ) -> CGRect {
            CGRect(
                x: max(baseX, x),
                y: max(top, y),
                width: max(1, min(width, mainX + mainWidth - max(baseX, x))),
                height: max(1, min(height, bottom - max(top, y)))
            )
        }

        func region(
            _ id: String,
            _ kind: FolioTextRegionKind,
            _ rect: CGRect,
            _ roles: [FolioInkRole],
            maximumBlocks: Int? = nil
        ) -> FolioTextRegion {
            FolioTextRegion(
                id: id,
                kind: kind,
                frame: rect,
                allowedRoles: roles,
                maximumBlocks: maximumBlocks
            )
        }

        let allRoles: [FolioInkRole] = [
            .title, .deck, .body, .handwritten, .underlined, .provenance, .privacy
        ]
        let proseRoles: [FolioInkRole] = [.title, .deck, .body]
        let noteRoles: [FolioInkRole] = [.handwritten, .underlined]
        let filingRoles: [FolioInkRole] = [.provenance, .privacy]
        let horizontalJitter = (unit(composition.seed, salt: 5) - 0.5) * 8
        let verticalJitter = (unit(composition.seed, salt: 7) - 0.5) * 10

        switch composition.regionPattern {
        case .continuous:
            return [
                region(
                    "continuous",
                    .primary,
                    frame(x: mainX, y: top, width: mainWidth, height: contentHeight),
                    allRoles
                )
            ]

        case .heroPlate:
            let heroY = top + 12 + max(0, verticalJitter)
            let heroHeight = contentHeight * 0.59
            let noteWidth = min(112, mainWidth * 0.48)
            let noteX: CGFloat = composition.marginaliaSide == .trailing
                ? mainX + mainWidth - noteWidth
                : mainX
            return [
                region(
                    "hero",
                    .primary,
                    frame(
                        x: mainX + 2,
                        y: heroY,
                        width: mainWidth - 4,
                        height: heroHeight
                    ),
                    proseRoles,
                    maximumBlocks: 3
                ),
                region(
                    "hero-margin",
                    .margin,
                    frame(
                        x: noteX,
                        y: top + contentHeight * 0.64,
                        width: noteWidth,
                        height: contentHeight * 0.20
                    ),
                    noteRoles,
                    maximumBlocks: 2
                ),
                region(
                    "hero-filing",
                    .provenance,
                    frame(
                        x: mainX + mainWidth * 0.10,
                        y: top + contentHeight * 0.87,
                        width: mainWidth * 0.80,
                        height: contentHeight * 0.13
                    ),
                    filingRoles,
                    maximumBlocks: 2
                )
            ]

        case .staggeredField:
            let inset: CGFloat = 8
            let upperLeads = unit(composition.seed, salt: 13) < 0.5
            let upperX = mainX + (upperLeads ? 0 : inset) + horizontalJitter * 0.25
            let lowerX = mainX + (upperLeads ? inset : 0) - horizontalJitter * 0.25
            return [
                region(
                    "field-upper",
                    .primary,
                    frame(
                        x: upperX,
                        y: top,
                        width: mainWidth - inset,
                        height: contentHeight * 0.34
                    ),
                    proseRoles + noteRoles,
                    maximumBlocks: 3
                ),
                region(
                    "field-lower",
                    .secondary,
                    frame(
                        x: lowerX,
                        y: top + contentHeight * 0.40 + verticalJitter * 0.18,
                        width: mainWidth - inset,
                        height: contentHeight * 0.47
                    ),
                    [.deck, .body, .handwritten, .underlined]
                ),
                region(
                    "field-filing",
                    .provenance,
                    frame(
                        x: mainX,
                        y: top + contentHeight * 0.90,
                        width: mainWidth,
                        height: contentHeight * 0.10
                    ),
                    filingRoles,
                    maximumBlocks: 2
                )
            ]

        case .sectionedCabinet:
            return [
                region(
                    "cabinet-heading",
                    .primary,
                    frame(
                        x: mainX + 4,
                        y: top,
                        width: mainWidth - 8,
                        height: contentHeight * 0.32
                    ),
                    [.title, .deck],
                    maximumBlocks: 3
                ),
                region(
                    "cabinet-body",
                    .secondary,
                    frame(
                        x: mainX + horizontalJitter * 0.35,
                        y: top + contentHeight * 0.38,
                        width: mainWidth - abs(horizontalJitter * 0.35),
                        height: contentHeight * 0.41
                    ),
                    [.deck, .body, .handwritten, .underlined]
                ),
                region(
                    "cabinet-filing",
                    .provenance,
                    frame(
                        x: mainX + 7,
                        y: top + contentHeight * 0.83,
                        width: mainWidth - 14,
                        height: contentHeight * 0.17
                    ),
                    filingRoles + noteRoles,
                    maximumBlocks: 3
                )
            ]

        case .letterWithPostscript:
            return [
                region(
                    "letter-body",
                    .primary,
                    frame(
                        x: mainX,
                        y: top,
                        width: mainWidth,
                        height: contentHeight * 0.62
                    ),
                    proseRoles,
                    maximumBlocks: 5
                ),
                region(
                    "letter-postscript",
                    .secondary,
                    frame(
                        x: mainX + 12 + max(0, horizontalJitter * 0.35),
                        y: top + contentHeight * 0.68,
                        width: mainWidth - 18,
                        height: contentHeight * 0.17
                    ),
                    [.body, .handwritten, .underlined],
                    maximumBlocks: 3
                ),
                region(
                    "letter-filing",
                    .provenance,
                    frame(
                        x: mainX,
                        y: top + contentHeight * 0.89,
                        width: mainWidth,
                        height: contentHeight * 0.11
                    ),
                    filingRoles,
                    maximumBlocks: 2
                )
            ]
        }
    }

    private static func unit(_ seed: Int, salt: Int) -> CGFloat {
        let raw = UInt(bitPattern: (seed &+ salt &* 6_131).stableScramble) % 10_000
        return CGFloat(raw) / 9_999
    }
}

// MARK: - Semantic pagination

private struct FolioDraftBlock {
    var id: String
    var role: FolioInkRole
    var text: String?
    var media: FolioMedia?
    var startOffset: Int
    var preferredAlignment: FolioParagraphAlignment? = nil
    var minimumFragmentLines: Int = 1
}

/// Identifies a paginated document. The Page's own identifier is not enough:
/// generated prose arrives into the same `SurfacePage` id, so the key has to
/// close over every field `draftBlocks` actually reads, plus the metrics that
/// decide where a line breaks.
private struct FolioDocumentCacheKey: Hashable {
    let documentID: String
    let contentHash: Int
    let pageWidth: Int
    let pageHeight: Int
    let contentSizeCategory: String

    init(surface: SurfacePage, metrics: FolioLayoutMetrics) {
        documentID = surface.payload.metadata["pagesRisingFolioDocumentID"]?.nonEmpty
            ?? surface.id
        var hasher = Hasher()
        hasher.combine(surface.id)
        hasher.combine(surface.type)
        hasher.combine(surface.sourceID)
        hasher.combine(surface.intent.rawValue)
        hasher.combine(surface.renderStyle.rawValue)
        hasher.combine(surface.score)
        hasher.combine(surface.reason)
        hasher.combine(surface.prompt)
        hasher.combine(surface.detail)
        hasher.combine(surface.payload.headline)
        hasher.combine(surface.payload.body)
        hasher.combine(surface.pagesRisingReadingBody)
        // Dictionary iteration order is not stable, so sort before hashing or
        // the key changes between two identical Pages and never hits.
        for pair in surface.payload.metadata.sorted(by: { $0.key < $1.key }) {
            hasher.combine(pair.key)
            hasher.combine(pair.value)
        }
        contentHash = hasher.finalize()
        pageWidth = Int(metrics.pageWidth.rounded())
        pageHeight = Int(metrics.pageHeight.rounded())
        contentSizeCategory = metrics.contentSizeCategory.rawValue
    }
}

/// A reading keeps its chosen ink still. Only actual visible leaves update
/// durable history; preparing neighbouring pages consumes nothing.
@MainActor
private final class FolioInterleafEncounterStore: ObservableObject {
    private static let historyKey = "interleafTextLastSeen.v1"
    private static let visualHistoryKey = "interleafVisualLastSeen.v1"
    private static let persistenceQueue = DispatchQueue(label: "book.interleaf-history", qos: .utility)
    // A new opening can arrive before the queued write completes. Keep the
    // latest snapshots on the reading actor so it still sees the encounter.
    private static var latestHistory: [String: Date]?
    private static var latestVisualHistory: [String: Date]?
    let id = UUID()
    let selectionDate = Date()
    private(set) var history: [String: Date]
    private(set) var visualHistory: [String: Date]
    private var illustrationChoices: [String: String] = [:]
    private var placeChoices: [String: String] = [:]
    private var choices: [String: InterleafCuration.Text] = [:]
    private var decorationChoices: [String: (baseline: LeafDecorationRecipe, chosen: LeafDecorationRecipe)] = [:]
    private var visited = Set<String>()
    private var captured = false
    private var receipt: String?

    init() {
        history = Self.latestHistory ?? UserDefaults.standard.data(forKey: Self.historyKey)
            .flatMap { try? JSONDecoder().decode([String: Date].self, from: $0) } ?? [:]
        visualHistory = Self.latestVisualHistory ?? UserDefaults.standard.data(forKey: Self.visualHistoryKey)
            .flatMap { try? JSONDecoder().decode([String: Date].self, from: $0) } ?? [:]
        Self.latestHistory = history
        Self.latestVisualHistory = visualHistory
    }

    func retainBoundaries(text: Set<String>, illustrations: Set<String>, places: Set<String>, decorations: Set<String>) {
        choices = choices.filter { text.contains($0.key) }
        illustrationChoices = illustrationChoices.filter { illustrations.contains($0.key) }
        placeChoices = placeChoices.filter { places.contains($0.key) }
        decorationChoices = decorationChoices.filter { decorations.contains($0.key) }
    }

    func chooseDecoration(for boundaryID: String, baseline: LeafDecorationRecipe,
                          make: (Set<String>, Set<String>) -> LeafDecorationRecipe) -> LeafDecorationRecipe {
        if let held = decorationChoices[boundaryID], held.baseline == baseline { return held.chosen }
        let recent = visualHistory.filter { selectionDate.timeIntervalSince($0.value) < 7 * 86_400 }
        let assets = Set(recent.keys.filter { $0.hasPrefix("margin-asset:") }.map { String($0.dropFirst("margin-asset:".count)) })
        let snippets = Set(recent.keys.filter { $0.hasPrefix("margin-note:") }.map { String($0.dropFirst("margin-note:".count)) })
        let chosen = make(assets, snippets)
        decorationChoices[boundaryID] = (baseline, chosen)
        return chosen
    }

    func recordMarginalia(_ keys: [String]) {
        let fresh = keys.filter { visited.insert($0).inserted }
        guard !fresh.isEmpty else { return }
        let now = Date()
        for key in fresh { visualHistory[key] = now }
        visualHistory = visualHistory.filter { now.timeIntervalSince($0.value) < 180 * 86_400 }
        Self.latestVisualHistory = visualHistory
        Self.persist(visualHistory, forKey: Self.visualHistoryKey)
    }

    func captureReceipt(_ line: String?) -> String? {
        if !captured { receipt = line; captured = true }
        return receipt
    }

    func choose(
        for boundaryID: String, from candidates: [InterleafCuration.Text],
        excluding: Set<String>, seed: Int
    ) -> InterleafCuration.Text? {
        // Keep existing printed ink still, but let NEW boundaries read the live
        // history after a Keep, a dismissal, or an Explore deeper append.
        if let chosen = choices[boundaryID], candidates.contains(chosen),
           chosen.historyKeys.isDisjoint(with: excluding) { return chosen }
        let reserved = choices.filter { $0.key != boundaryID }.values
            .reduce(into: Set<String>()) { $0.formUnion($1.historyKeys) }
        let chosen = InterleafCuration.text(
            from: candidates, recentlySeen: history, excluding: excluding.union(reserved),
            now: selectionDate, seed: seed
        )
        choices[boundaryID] = chosen
        return chosen
    }

    func chooseIllustration(
        for boundaryID: String, from illustrations: [InterleafIllustration],
        context: IlluminationPlacementContext, excluding: Set<String>, seed: Int
    ) -> String? {
        let reserved = Set(illustrationChoices.filter { $0.key != boundaryID }.values)
        let blocked = excluding.union(reserved)
        let eligible = illustrations.filter { $0.isEligible(in: context) && !blocked.contains($0.resolvedAssetName) }
        if let held = illustrationChoices[boundaryID], eligible.contains(where: { $0.resolvedAssetName == held }) {
            return held
        }
        let seen = Dictionary(eligible.compactMap { plate -> (String, Date)? in
            visualHistory["illustration:\(plate.resolvedAssetName)"].map { (plate.resolvedAssetName, $0) }
        }, uniquingKeysWith: { max($0, $1) })
        let chosen = InterleafIllustrationLibrary.select(
            from: eligible, context: context, seed: seed, recentlySeen: seen, now: Date()
        )?.resolvedAssetName
        illustrationChoices[boundaryID] = chosen
        return chosen
    }

    func choosePlace(for boundaryID: String, from places: [GazetteerLeaf], excluding: Set<String>) -> GazetteerLeaf? {
        if let held = placeChoices[boundaryID], !excluding.contains(held),
           let leaf = places.first(where: { $0.anchorID == held }) { return leaf }
        let reserved = Set(placeChoices.filter { $0.key != boundaryID }.values)
        let seen = Dictionary(places.compactMap { leaf -> (String, Date)? in
            visualHistory["place:\(leaf.anchorID)"].map { (leaf.anchorID, $0) }
        }, uniquingKeysWith: { max($0, $1) })
        let pool = InterleafCuration.visualPool(
            places.map(\.anchorID), recentlySeen: seen, excluding: excluding.union(reserved),
            now: Date(), allowsRecentFallback: false
        )
        let chosen = places.first { pool.contains($0.anchorID) }
        placeChoices[boundaryID] = chosen?.anchorID
        return chosen
    }

    func recordVisual(_ key: String) {
        guard visited.insert(key).inserted else { return }
        let now = Date()
        visualHistory[key] = now
        visualHistory = visualHistory.filter { now.timeIntervalSince($0.value) < 180 * 86_400 }
        Self.latestVisualHistory = visualHistory
        Self.persist(visualHistory, forKey: Self.visualHistoryKey)
    }

    func recordVisible(_ text: InterleafCuration.Text) -> Bool {
        guard visited.insert(text.id).inserted else { return false }
        let now = Date()
        for key in text.historyKeys { history[key] = now }
        history = history.filter { now.timeIntervalSince($0.value) < 180 * 86_400 }
        Self.latestHistory = history
        Self.persist(history, forKey: Self.historyKey)
        return true
    }

    private static func persist(_ snapshot: [String: Date], forKey key: String) {
        // Once per newly visible item, never per animation frame. A single
        // utility queue keeps writes ordered without encoding on a page turn.
        persistenceQueue.async {
            guard let data = try? JSONEncoder().encode(snapshot) else { return }
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}

/// The opening identity keeps yesterday's choices out of this binding. Live
/// encounter history governs new boundaries, but viewing an already chosen leaf
/// must not invalidate its layout or reassemble the whole Book.
private struct FolioDeskCacheKey: Hashable {
    let documents: [FolioDocumentCacheKey]
    let interleafTexts: [InterleafCuration.Text]
    /// Part of the key: a cached layout keyed without it would keep serving a
    /// mark the Book has already let go, or miss a fresh one entirely.
    let grimoireResidue: String?
    let textEncounterID: UUID
    /// Include the complete candidates: updated reasons and map coordinates
    /// must invalidate a binding even when its anchor identities are unchanged.
    let placeLeaves: [GazetteerLeaf]
    let canReadPhotoLibrary: Bool
    let illustrationSignature: Data
    let controlPageCounts: [String]

    @MainActor
    init(
        surfaces: [SurfacePage],
        interleafTexts: [InterleafCuration.Text],
        grimoireResidue: String?,
        interleafEncounters: FolioInterleafEncounterStore,
        placeLeaves: [GazetteerLeaf],
        metrics: FolioLayoutMetrics,
        illustrationSignature: Data,
        controlPageCounts: [String: Int]
    ) {
        self.controlPageCounts = controlPageCounts.map { "\($0.key)=\($0.value)" }.sorted()
        self.illustrationSignature = illustrationSignature
        documents = surfaces.map { FolioDocumentCacheKey(surface: $0, metrics: metrics) }
        self.interleafTexts = interleafTexts
        self.grimoireResidue = grimoireResidue
        self.textEncounterID = interleafEncounters.id
        self.placeLeaves = placeLeaves
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        canReadPhotoLibrary = status == .authorized || status == .limited
    }
}

private enum PagesRisingFolioPaginator {
    /// Imposition for a Book lying open. A spread is a left-hand leaf at an
    /// even index and a right-hand one after it. A Page of two or more leaves
    /// that begins on a right-hand page is cut in half by a turn, so it is
    /// moved to begin on the left, where its first two leaves face each
    /// other. The paper between Pages pays for the move: a plain marginalia
    /// leaf before it is lifted out, or, when that leaf is a plate worth
    /// seeing, a quiet ornament leaf is laid in beside it. Nothing a reader
    /// wrote, and no Page, is ever moved off the block.
    static func imposedForSpread(_ leaves: [FolioLeaf]) -> [FolioLeaf] {
        var imposed: [FolioLeaf] = []
        imposed.reserveCapacity(leaves.count + 4)
        var index = 0
        while index < leaves.count {
            let leaf = leaves[index]
            let beginsLongPage = !leaf.isInterstitial
                && !leaf.isEnding
                && leaf.isFirstDocumentLeaf
                && leaf.documentLeafCount >= 2
            if beginsLongPage, !imposed.count.isMultiple(of: 2) {
                if let previous = imposed.last, previous.interstitialKind == .marginalia {
                    imposed.removeLast()
                } else if let previous = imposed.last {
                    var ornament = previous
                    ornament.id = "\(leaf.documentID)::spread-ornament"
                    ornament.documentID = ornament.id
                    ornament.interstitialKind = .marginalia
                    ornament.fragments = []
                    ornament.inkRegions = []
                    ornament.ghostText = nil
                    ornament.isEnding = false
                    imposed.append(ornament)
                }
            }
            imposed.append(leaf)
            index += 1
        }
        let count = imposed.filter { !$0.isEnding }.count
        for position in imposed.indices {
            imposed[position].globalLeafIndex = position
            imposed[position].globalLeafCount = count
        }
        return imposed
    }

    /// Laying out a leaf costs real TextKit measurement: a binary search per
    /// block, each candidate measured over an O(n) prefix. A three-Page desk
    /// carrying a nightly braid measures out around 22ms, and `paginate` is
    /// called from a view body that re-evaluates on unrelated desk state. The
    /// result is a pure function of (Page content, metrics), so memoise it and
    /// let ordinary redraws cost nothing.
    ///
    /// Cached per document rather than per desk: one Page finishing its prose
    /// must not throw away the pagination of the two beside it.
    @MainActor private static var documentCache: [FolioDocumentCacheKey: [FolioLeaf]] = [:]
    @MainActor private static var documentCacheOrder: [FolioDocumentCacheKey] = []
    /// Room for a long evening of Explore deeper. The folio re-reads every
    /// document in order on each change, so a cache smaller than the folio
    /// evicts each document just before it is asked for again: at 24, the
    /// third pull of nine re-measured every Page in the Book.
    private static let documentCacheLimit = 160
    @MainActor private static var heldIllustrations: [InterleafIllustration]?
    @MainActor private static var heldIllustrationSignature = Data()

    /// The plate list rarely changes, but the binding key used to re-encode
    /// all of it to JSON on every body pass. Encode it once per distinct list.
    @MainActor
    private static func illustrationSignature(for illustrations: [InterleafIllustration]) -> Data {
        if heldIllustrations == illustrations { return heldIllustrationSignature }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let signature = (try? encoder.encode(illustrations)) ?? Data()
        heldIllustrations = illustrations
        heldIllustrationSignature = signature
        return signature
    }

    @MainActor private static var deskCache: [FolioDeskCacheKey: [FolioLeaf]] = [:]
    @MainActor private static var deskCacheOrder: [FolioDeskCacheKey] = []
    private static let deskCacheLimit = 4

    private struct FolioRegionCursor {
        var region: FolioTextRegion
        var usedHeight: CGFloat = 0
        var blockIDs: [String] = []

        var remainingHeight: CGFloat {
            max(0, region.frame.height - usedHeight)
        }

        func canAccept(
            role: FolioInkRole,
            blockID: String,
            minimumHeight: CGFloat
        ) -> Bool {
            guard region.accepts(role), remainingHeight >= minimumHeight else {
                return false
            }
            guard let maximumBlocks = region.maximumBlocks,
                  !blockIDs.contains(blockID) else { return true }
            return blockIDs.count < maximumBlocks
        }

        mutating func consume(height: CGFloat, blockID: String) {
            usedHeight = min(region.frame.height, usedHeight + max(0, height))
            if !blockIDs.contains(blockID) { blockIDs.append(blockID) }
        }
    }

    private static func nextRegionIndex(
        for role: FolioInkRole,
        blockID: String,
        cursors: [FolioRegionCursor],
        minimumHeight: CGFloat
    ) -> Int? {
        cursors.indices.first { index in
            cursors[index].canAccept(
                role: role,
                blockID: blockID,
                minimumHeight: minimumHeight
            )
        }
    }

    /// A region owns its gross width; title apparatus may narrow inside it and
    /// privacy furniture reserves a shield gutter only during text measurement.
    private static func fragmentWidth(
        for role: FolioInkRole,
        region: FolioTextRegion,
        composition: FolioLeafComposition,
        metrics: FolioLayoutMetrics
    ) -> CGFloat {
        let bodyWidth = composition.contentWidth(for: .body, metrics: metrics)
        let roleWidth = composition.contentWidth(for: role, metrics: metrics)
        let roleNarrowing = max(0, bodyWidth - roleWidth)
        return max(1, region.frame.width - roleNarrowing)
    }

    private static func fragmentPlacement(
        role: FolioInkRole,
        displayWidth: CGFloat,
        measuredHeight: CGFloat,
        cursor: FolioRegionCursor,
        alignment: FolioParagraphAlignment
    ) -> CGRect {
        let horizontalRoom = max(0, cursor.region.frame.width - displayWidth)
        let x: CGFloat
        switch alignment {
        case .centered:
            x = cursor.region.frame.minX + horizontalRoom / 2
        case .trailing:
            x = cursor.region.frame.maxX - displayWidth
        case .leading, .justified:
            x = cursor.region.frame.minX
        }
        return CGRect(
            x: x,
            y: cursor.region.frame.minY + cursor.usedHeight,
            width: displayWidth,
            height: measuredHeight
        )
    }

    private static func placeMedia(
        _ media: FolioMedia,
        block: FolioDraftBlock,
        height: CGFloat,
        spacingAfter: CGFloat,
        regionIndex: Int,
        cursors: inout [FolioRegionCursor],
        fragments: inout [FolioFragment]
    ) {
        let region = cursors[regionIndex].region
        let placement = CGRect(
            x: region.frame.minX,
            y: region.frame.minY + cursors[regionIndex].usedHeight,
            width: region.frame.width,
            height: max(1, height)
        )
        let offset = block.startOffset
        fragments.append(FolioFragment(
            id: "\(block.id)-image",
            content: .image(media),
            role: block.role,
            textRange: offset...offset,
            measuredHeight: max(1, height),
            pointSize: 0,
            spacingAfter: spacingAfter,
            alignment: .centered,
            placement: placement
        ))
        cursors[regionIndex].consume(
            height: height + spacingAfter,
            blockID: block.id
        )
    }

    /// Lays out Pages before they are bound, one per frame, so a later
    /// `paginate` finds them in the cache.
    @MainActor
    static func prewarm(_ surfaces: [SurfacePage], metrics: FolioLayoutMetrics) async {
        for surface in surfaces {
            guard !Task.isCancelled else { return }
            _ = cachedPaginate(surface, metrics: metrics)
            try? await Task.sleep(for: .milliseconds(16))
        }
    }

    @MainActor
    private static func cachedPaginate(
        _ surface: SurfacePage,
        metrics: FolioLayoutMetrics,
        preparedKey: FolioDocumentCacheKey? = nil
    ) -> [FolioLeaf] {
        let key = preparedKey ?? FolioDocumentCacheKey(surface: surface, metrics: metrics)
        if let hit = documentCache[key] { return hit }

        let leaves = paginate(surface, metrics: metrics)
        #if DEBUG
        let audit = layoutAuditMessages(
            for: leaves,
            surface: surface,
            metrics: metrics
        )
        if !audit.isEmpty {
            debugPrint("[PagesRisingFolio] \(surface.id): \(audit.joined(separator: "; "))")
        }
        #endif
        documentCache[key] = leaves
        documentCacheOrder.append(key)
        if documentCacheOrder.count > documentCacheLimit {
            let evicted = documentCacheOrder.removeFirst()
            documentCache.removeValue(forKey: evicted)
        }
        return leaves
    }

    private static func layoutAuditMessages(
        for leaves: [FolioLeaf],
        surface: SurfacePage,
        metrics: FolioLayoutMetrics
    ) -> [String] {
        var messages: [String] = []
        let expectedMediaCount = preferredMedia(for: surface).count
        let placedMediaCount = leaves
            .flatMap(\.fragments)
            .filter {
                if case .image = $0.content { return true }
                return false
            }
            .count
        if placedMediaCount != expectedMediaCount {
            messages.append("media \(placedMediaCount)/\(expectedMediaCount)")
        }

        for (index, leaf) in leaves.enumerated() {
            let fieldBounds = CGRect(
                x: 0,
                y: 0,
                width: FolioLeafMeasure.paperFieldWidth(pageWidth: metrics.pageWidth),
                height: leaf.composition.contentHeight(metrics: metrics) + 18
            )
            for fragment in leaf.fragments {
                let rect = fragment.placement
                if !rect.minX.isFinite || !rect.minY.isFinite
                    || !rect.width.isFinite || !rect.height.isFinite {
                    messages.append("leaf \(index + 1) has non-finite ink")
                } else if !fieldBounds.insetBy(dx: -1, dy: -1).contains(rect) {
                    messages.append("leaf \(index + 1) has ink outside paper")
                }
                if case .image(.file(let path, _)) = fragment.content,
                   !FileManager.default.fileExists(atPath: path) {
                    messages.append("leaf \(index + 1) has a missing plate")
                }
            }
            if let interaction = leaf.interactionPlacement {
                if !fieldBounds.insetBy(dx: -1, dy: -1).contains(interaction) {
                    messages.append("leaf \(index + 1) has interaction outside paper")
                }
                if leaf.fragments.contains(where: {
                    interaction.intersects($0.placement.insetBy(dx: -4, dy: -4))
                }) {
                    messages.append("leaf \(index + 1) overlaps interaction and ink")
                }
            }
        }
        return messages
    }

    @MainActor
    static func paginate(
        _ surfaces: [SurfacePage],
        interleafTexts: [InterleafCuration.Text],
        grimoireResidue: String?,
        interleafEncounters: FolioInterleafEncounterStore,
        placeLeaves: [GazetteerLeaf],
        metrics: FolioLayoutMetrics,
        controlPageCounts: [String: Int]
    ) -> [FolioLeaf] {
        let illustrations = InterleafIllustrationLibrary.available
        let deskKey = FolioDeskCacheKey(
            surfaces: surfaces,
            interleafTexts: interleafTexts,
            grimoireResidue: grimoireResidue,
            interleafEncounters: interleafEncounters,
            placeLeaves: placeLeaves,
            metrics: metrics,
            illustrationSignature: illustrationSignature(for: illustrations),
            controlPageCounts: controlPageCounts
        )
        if let cached = deskCache[deskKey] { return cached }

        let mixSeed = (surfaces.first?.id ?? "folio").stableHash
        var textBoundaries = Set<String>()
        var illustrationBoundaries = Set<String>()
        var placeBoundaries = Set<String>()
        var decorationBoundaries = Set<String>()
        for (index, pair) in zip(surfaces, surfaces.dropFirst()).enumerated() {
            let id = "between::\(pair.0.id)::\(pair.1.id)"
            decorationBoundaries.insert(id)
            switch InterleafCuration.slot(at: index, seed: mixSeed) {
            case .illustration: illustrationBoundaries.insert(id)
            case .other:
                switch InterleafCuration.otherIndex(at: index, seed: mixSeed) % 5 {
                case 0, 2: textBoundaries.insert(id)
                case 1: placeBoundaries.insert(id)
                default: break
                }
            case .photo: break
            }
        }
        interleafEncounters.retainBoundaries(
            text: textBoundaries, illustrations: illustrationBoundaries, places: placeBoundaries,
            decorations: decorationBoundaries
        )
        // The binding key already hashed these exact ordered documents.
        // Reuse those keys when looking up each document's measured leaves.
        var documents = surfaces.enumerated().map { index, surface in
            cachedPaginate(surface, metrics: metrics, preparedKey: deskKey.documents[index])
        }

        // Overflow controls are ordinary leaves in this same binding. Each
        // uses the first control leaf's geometry and the Page's shared draft.
        for documentIndex in documents.indices {
            guard let template = documents[documentIndex].last,
                  template.interactionKind == .pageControls else { continue }
            let count = controlPageCounts[template.documentID] ?? 1
            for pageIndex in 1..<max(1, count) {
                var leaf = template
                leaf.id = "\(template.id)::controls::\(pageIndex)"
                leaf.controlPageIndex = pageIndex
                let offset = template.textRange.lowerBound + pageIndex
                leaf.textRange = offset...offset
                documents[documentIndex].append(leaf)
            }
        }

        for documentIndex in documents.indices {
            let count = documents[documentIndex].count
            for leafIndex in documents[documentIndex].indices {
                documents[documentIndex][leafIndex].documentLeafIndex = leafIndex
                documents[documentIndex][leafIndex].documentLeafCount = count
            }
        }

        var flattened: [FolioLeaf] = []
        var usedIllustrations = Set<String>()
        var usedPlaces = Set<String>()
        var usedTextKeys = Set<String>()
        var previousDecoration: LeafDecorationRecipe?
        var reservedDecorations: [LeafDecorationRecipe] = []
        let texts = InterleafCuration.rotationTexts(interleafTexts, grimoireResidue: grimoireResidue)
        for documentIndex in documents.indices {
            flattened.append(contentsOf: documents[documentIndex])
            guard surfaces.indices.contains(documentIndex + 1) else { continue }
            let interleaf = boundaryInterstitial(
                from: surfaces[documentIndex],
                to: surfaces[documentIndex + 1],
                boundaryIndex: documentIndex,
                mixSeed: mixSeed,
                mixIndex: documentIndex,
                usedIllustrations: usedIllustrations,
                usedPlaces: usedPlaces,
                illustrations: illustrations,
                interleafTexts: texts,
                interleafEncounters: interleafEncounters,
                usedTextKeys: usedTextKeys,
                placeLeaves: placeLeaves,
                previousDecoration: previousDecoration,
                neighborIsCrowded: [documents[documentIndex].last, documents[documentIndex + 1].first]
                    .compactMap { $0 }.contains { $0.decorationRecipe.density == .rich || $0.decorationRecipe.density == .overdone },
                reservedDecorations: reservedDecorations,
                metrics: metrics
            )
            flattened.append(interleaf)
            previousDecoration = interleaf.interstitialKind?.carriesMarginalia == true ? interleaf.decorationRecipe : nil
            if let previousDecoration { reservedDecorations = Array((reservedDecorations + [previousDecoration]).suffix(3)) }
            if case .quotation(let text)? = interleaf.interstitialKind {
                usedTextKeys.formUnion(text.historyKeys)
            }
            if let kind = interleaf.interstitialKind, case .illustration(let name) = kind {
                usedIllustrations.insert(name)
            }
            if case .placePlate(let place)? = interleaf.interstitialKind { usedPlaces.insert(place.anchorID) }
        }

        #if DEBUG
        assert(
            flattened.filter(\.isInterstitial).count == max(0, surfaces.count - 1),
            "Pages Rising must have exactly one interstitial at every Page boundary."
        )
        for index in flattened.indices where flattened[index].isInterstitial {
            assert(
                flattened.indices.contains(index - 1)
                    && flattened.indices.contains(index + 1)
                    && !flattened[index - 1].isInterstitial
                    && !flattened[index + 1].isInterstitial
                    // Generated prose deliberately keeps its SurfacePage id
                    // while receiving a distinct folio document id. The
                    // boundary separates documents, not archive identities.
                    && flattened[index - 1].documentID != flattened[index + 1].documentID,
                "An interstitial must sit between two complete, different folio documents."
            )
        }
        #endif

        let totalLeafCount = flattened.count
        for leafIndex in flattened.indices {
            flattened[leafIndex].globalLeafIndex = leafIndex
            flattened[leafIndex].globalLeafCount = totalLeafCount
        }

        for leafIndex in flattened.indices {
            let neighborIndex = flattened.indices.contains(leafIndex + 1)
                ? leafIndex + 1
                : leafIndex - 1
            guard flattened.indices.contains(neighborIndex),
                  !flattened[leafIndex].isInterstitial,
                  !flattened[neighborIndex].isInterstitial,
                  flattened[leafIndex].documentID == flattened[neighborIndex].documentID else {
                continue
            }
            flattened[leafIndex].ghostText = flattened[neighborIndex]
                .fragments
                .compactMap(\.plainText)
                .first
                .map { ghostExcerpt(from: $0) }
        }

        // Turning past the last leaf used to hit a wall with no signal. Give
        // the block a closing leaf instead: the Book says it has reached the
        // end of tonight's setting, and offers somewhere deeper to go. It is
        // appended after numbering so "leaf 2 of 2" stays truthful.
        if var closing = flattened.last {
            // Keeping the last Page must not evict the closing leaf the
            // handoff just presented when the desk publishes its replacement.
            closing.id = "pages-rising::ending"
            closing.isEnding = true
            closing.fragments = []
            closing.ghostText = nil
            closing.globalLeafIndex = totalLeafCount
            flattened.append(closing)
        }

        deskCache[deskKey] = flattened
        deskCacheOrder.append(deskKey)
        if deskCacheOrder.count > deskCacheLimit {
            let evicted = deskCacheOrder.removeFirst()
            deskCache.removeValue(forKey: evicted)
        }

        return flattened
    }

    /// Decoration plates and interaction-only leaves have no prose fragments
    /// of their own, so let the Page's actual reading matter supply their
    /// subjects. Ordinary paginated leaves use only the ink printed on that
    /// leaf, allowing the marginalia to change as the reader turns.
    private static func decorationSemanticText(for surface: SurfacePage) -> String {
        [
            surface.prompt,
            surface.detail,
            surface.payload.headline,
            surface.pagesRisingReadingBody
        ]
        .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        .filter { !$0.isEmpty }
        .joined(separator: "\n")
    }

    /// Every two Pages have one visual leaf between them. Its kind is stable
    /// within the balanced binding; photographs are ranked and prepared away
    /// from pagination using already-authorized metadata.
    @MainActor
    private static func boundaryInterstitial(
        from leading: SurfacePage,
        to trailing: SurfacePage,
        boundaryIndex: Int,
        mixSeed: Int,
        mixIndex: Int,
        usedIllustrations: Set<String>,
        usedPlaces: Set<String>,
        illustrations: [InterleafIllustration],
        interleafTexts: [InterleafCuration.Text],
        interleafEncounters: FolioInterleafEncounterStore,
        usedTextKeys: Set<String>,
        placeLeaves: [GazetteerLeaf],
        previousDecoration: LeafDecorationRecipe?,
        neighborIsCrowded: Bool,
        reservedDecorations: [LeafDecorationRecipe],
        metrics: FolioLayoutMetrics
    ) -> FolioLeaf {
        let boundaryID = "between::\(leading.id)::\(trailing.id)"
        let seed = "\(boundaryID)|\(boundaryIndex)|interstitial-v1".stableHash
        var composition = FolioLeafCompositor.plan(
            for: trailing,
            documentID: boundaryID,
            leafIndex: 0,
            metrics: metrics
        )
        composition.titleDevice = .continuation
        composition.textFlow = .centered
        composition.spatialStyle = .heroPlate
        composition.regionPattern = .heroPlate
        composition.headerHeight = 0
        composition.leadingInset = 0
        composition.trailingInset = 0
        composition.topInset = 0
        composition.marginaliaSide = .none
        composition.marginaliaReserve = 0
        let writingTipComposition = composition.writingTipComposition
        let writingTipBounds = FolioLeafMeasure.writingTipBounds(
            pageWidth: metrics.pageWidth, pageHeight: metrics.pageHeight
        )
        let slot = InterleafCuration.slot(at: mixIndex, seed: mixSeed)
        let otherIndex = InterleafCuration.otherIndex(at: mixIndex, seed: mixSeed)
        let textCandidates: [InterleafCuration.Text]
        if slot == .other && (otherIndex % 5 == 0 || otherIndex % 5 == 2) {
            // A writing tip is one whole thought on one leaf. Measure with the
            // same type, width, and spacing used below; never scroll, cut the
            // explanation, or shrink it to make an unsuitable tip fit.
            textCandidates = interleafTexts.filter { candidate in
                guard candidate.kind == .writingTip else { return true }
                guard let lesson = InterleafWritingCraft.lesson(forTextID: candidate.id) else { return false }
                return writingTipLayout(
                    lesson, metrics: metrics, composition: writingTipComposition, width: writingTipBounds.width
                ).heightAgainstBounds <= writingTipBounds.height
            }
        } else {
            textCandidates = interleafTexts
        }
        let kind = interstitialKind(
            boundaryID: boundaryID,
            seed: seed,
            slot: slot,
            otherIndex: otherIndex,
            photoRequest: FolioPreparedIlluminationRequest(
                boundaryID: boundaryID,
                seed: seed,
                themeTags: LeafDecorationLibrary.resolvedMotifs(
                    pageType: trailing.type, metadata: trailing.payload.metadata,
                    semanticText: decorationSemanticText(for: leading) + "\n" + decorationSemanticText(for: trailing)
                ),
                relatedIdentifiers: (leading.mediaAssets + trailing.mediaAssets)
                    .filter { $0.kind == .photoLibraryAsset }.map(\.reference)
            ),
            interleafTexts: textCandidates,
            interleafEncounters: interleafEncounters, usedTextKeys: usedTextKeys,
            placeLeaves: placeLeaves,
            illustrationContext: LeafDecorationLibrary.resolvedPlacementContext(
                motifs: LeafDecorationLibrary.resolvedMotifs(
                    pageType: trailing.type, metadata: trailing.payload.metadata,
                    semanticText: decorationSemanticText(for: leading) + "\n" + decorationSemanticText(for: trailing)
                ) + LeafDecorationLibrary.resolvedMotifs(
                    pageType: leading.type, metadata: leading.payload.metadata,
                    semanticText: ""
                ) + TarotDeck.interleafSubjectTags(
                    in: decorationSemanticText(for: leading) + "\n" + decorationSemanticText(for: trailing)
                ), metadata: trailing.payload.metadata
            ),
            usedIllustrations: usedIllustrations, usedPlaces: usedPlaces,
            illustrations: illustrations
        )
        if case .quotation(let text) = kind, text.kind == .writingTip {
            composition = writingTipComposition
        }
        composition.decorationBudget = kind.carriesMarginalia ? 3 : 0
        let regions = FolioLeafRegionPlanner.regions(
            for: composition,
            metrics: metrics
        )
        let quotation: InterleafCuration.Text?
        if case .quotation(let text) = kind { quotation = text } else { quotation = nil }
        let decoration = InterleafCuration.decorationContext(
            quotation: quotation,
            neighboringText: decorationSemanticText(for: leading) + "\n" + decorationSemanticText(for: trailing),
            pageType: trailing.type, metadata: trailing.payload.metadata, seed: seed
        )
        var recipe = LeafDecorationLibrary.recipe(
            pageType: decoration.pageType,
            metadata: decoration.metadata,
            semanticText: decoration.text,
            documentID: boundaryID,
            leafIndex: 0,
            decorationPlate: true
        )
        if kind.carriesMarginalia {
            let baseline = recipe
            recipe = interleafEncounters.chooseDecoration(for: boundaryID, baseline: baseline) { recentAssets, recentNotes in
                InterleafCuration.curatedDecoration(
                    baseline: baseline, pageType: decoration.pageType, metadata: decoration.metadata,
                    semanticText: decoration.text, documentID: boundaryID, previous: previousDecoration,
                    recentAssets: recentAssets, recentNotes: recentNotes, neighborIsCrowded: neighborIsCrowded,
                    reservedAssets: Set(reservedDecorations.flatMap { [$0.primaryAsset?.assetName, $0.secondaryAsset?.assetName].compactMap { $0 } }),
                    reservedNotes: Set(reservedDecorations.compactMap { $0.handwrittenSnippet.map { "\($0.packID)|\($0.id)" } })
                )
            }
        }
        composition.decorationBudget = kind.carriesMarginalia
            ? (metrics.contentSizeCategory.isAccessibilityCategory ? 1 : recipe.density.markBudget) : 0
        // A sentence tip prints its own handwritten aside, measured with the
        // rest of it. The margin library adds no second note beside it.
        if case .quotation(let tip) = kind, tip.kind == .writingTip {
            recipe.handwrittenSnippet = nil
        }
        // Keep the cabinet's composed marks as the honest fallback for a
        // library photograph that cannot be fetched or rendered. The visible
        // leaf should never collapse to a blank sheet inside another sheet.
        let photoFallbackDecoration = recipe
        var fragments: [FolioFragment] = []
        switch kind {
        case .quotation(let quotation) where quotation.kind == .writingTip
            && InterleafWritingCraft.lesson(forTextID: quotation.id) != nil:
            let lesson = InterleafWritingCraft.lesson(forTextID: quotation.id)!
            let tip = writingTipLayout(
                lesson, metrics: metrics, composition: composition, width: writingTipBounds.width
            )
            var y = writingTipBounds.minY
            for (index, block) in tip.blocks.enumerated() {
                fragments.append(FolioFragment(
                    id: "\(boundaryID)::tip-\(index)",
                    content: .text(block.text),
                    role: block.role,
                    textRange: -1...(-1),
                    measuredHeight: block.height,
                    pointSize: block.pointSize,
                    spacingAfter: 0,
                    alignment: block.alignment,
                    placement: CGRect(x: writingTipBounds.minX, y: y,
                                      width: writingTipBounds.width, height: block.height)
                ))
                y += block.height + block.gapAfter
            }
            fragments.append(FolioFragment(
                id: "\(boundaryID)::quotation-provenance",
                content: .text(kind.quoteAttribution),
                role: .provenance,
                textRange: -1...(-1),
                measuredHeight: FolioWritingTipLayout.signOffHeight,
                pointSize: 11,
                spacingAfter: 0,
                alignment: .leading,
                placement: CGRect(x: writingTipBounds.minX, y: y,
                                  width: tip.signOffWidth, height: FolioWritingTipLayout.signOffHeight)
            ))
            fragments.append(FolioFragment(
                id: "\(boundaryID)::tip-aside",
                content: .text(tip.aside.text),
                role: .handwritten,
                textRange: -1...(-1),
                measuredHeight: tip.aside.height,
                pointSize: tip.aside.pointSize,
                spacingAfter: 0,
                alignment: tip.aside.alignment,
                placement: CGRect(
                    x: tip.stacksFoot ? writingTipBounds.minX : writingTipBounds.maxX - tip.asideWidth,
                    y: tip.stacksFoot ? y + FolioWritingTipLayout.signOffHeight + 6 : y,
                    width: tip.asideWidth, height: tip.aside.height)
            ))
        case .quotation(let quotation):
            let text = quotation.text
            let isWritingTip = quotation.kind == .writingTip
            let quoteAlignment: FolioParagraphAlignment = isWritingTip ? .leading : .centered
            let paperWidth = FolioLeafMeasure.paperFieldWidth(pageWidth: metrics.pageWidth)
            let quoteWidth = isWritingTip ? writingTipBounds.width : max(1, paperWidth - 84)
            let quotePointSize: CGFloat = isWritingTip
                ? FolioInkRole.body.uiFont(category: metrics.contentSizeCategory, composition: composition).pointSize
                : (metrics.contentSizeCategory.isAccessibilityCategory ? 18 : 20)
            let quoteFont = FolioInkRole.body.uiFont(
                category: metrics.contentSizeCategory,
                composition: composition
            ).withSize(quotePointSize)
            let quoted = isWritingTip ? text : "“\(text)”"
            let quoteHeight = min(
                max(82, measuredTextHeight(
                    quoted,
                    role: .body,
                    font: quoteFont,
                    width: quoteWidth,
                    composition: composition,
                    alignment: quoteAlignment
                )),
                isWritingTip ? writingTipBounds.height : max(82, composition.contentHeight(metrics: metrics) - 104)
            )
            let quoteX = isWritingTip ? writingTipBounds.minX : 42
            let quoteY = isWritingTip ? writingTipBounds.minY : max(28, (composition.contentHeight(metrics: metrics) - quoteHeight) * 0.42)
            fragments = [
                FolioFragment(
                    id: "\(boundaryID)::quotation",
                    content: .text(quoted),
                    role: .body,
                    textRange: -1...(-1),
                    measuredHeight: quoteHeight,
                    pointSize: quotePointSize,
                    spacingAfter: 0,
                    alignment: quoteAlignment,
                    placement: CGRect(
                        x: quoteX,
                        y: quoteY,
                        width: quoteWidth,
                        height: quoteHeight
                    )
                ),
                FolioFragment(
                    id: "\(boundaryID)::quotation-provenance",
                    content: .text(kind.quoteAttribution),
                    role: .provenance,
                    textRange: -1...(-1),
                    measuredHeight: 26,
                    pointSize: 11,
                    spacingAfter: 0,
                    alignment: quoteAlignment,
                    placement: CGRect(
                        x: quoteX,
                        y: isWritingTip ? quoteY + quoteHeight + 14 : min(
                            composition.contentHeight(metrics: metrics) - 30,
                            quoteY + quoteHeight + 14
                        ),
                        width: quoteWidth,
                        height: 26
                    )
                )
            ]
        case .libraryPhoto, .illustration, .placePlate:
            recipe.primaryAsset = nil
            recipe.secondaryAsset = nil
            recipe.supportAsset = nil
            recipe.fasteningAsset = nil
            recipe.handwrittenSnippet = nil
            recipe.companionAssets = []
            let paperWidth = FolioLeafMeasure.paperFieldWidth(pageWidth: metrics.pageWidth)
            // Illustrations and illuminated photographs own the whole leaf.
            // Maps retain their inset composition and navigation space.
            let frame = kind.fillsLeafWithArtwork ? CGRect(
                origin: .zero,
                size: CGSize(width: metrics.pageWidth, height: metrics.pageHeight)
            ) : CGRect(
                x: 24,
                y: 18,
                width: max(1, paperWidth - 48),
                height: max(1, composition.contentHeight(metrics: metrics) - 36)
            )
            let media: FolioMedia?
            switch kind {
            case .placePlate(let leaf):
                media = .placePlate(leaf: leaf, frame: frame.size)
            case .libraryPhoto(let request):
                media = .illuminatedLibraryPhoto(
                    request: request,
                    fallbackDecoration: photoFallbackDecoration,
                    label: "An illuminated photograph from your library"
                )
            case .illustration(let assetName):
                let label = illustrations.first {
                    $0.resolvedAssetName == assetName
                }?.title ?? "An illustration between Pages"
                media = assetName.hasPrefix("/")
                    ? .fittedFile(path: assetName, label: label)
                    : .fittedAsset(name: assetName, label: label)
            case .marginalia, .quotation:
                media = nil
            }
            if let media {
                fragments = [FolioFragment(
                    id: "\(boundaryID)::visual",
                    content: .image(media),
                    role: .body,
                    textRange: -1...(-1),
                    measuredHeight: frame.height,
                    pointSize: 0,
                    spacingAfter: 0,
                    alignment: .centered,
                    placement: frame
                )]
            }
        case .marginalia:
            break
        }

        return FolioLeaf(
            id: boundaryID,
            documentID: boundaryID,
            pageSize: CGSize(width: metrics.pageWidth, height: metrics.pageHeight),
            surface: trailing,
            fragments: fragments,
            inkRegions: regions,
            textRange: -1...(-1),
            documentLeafIndex: 0,
            documentLeafCount: 0,
            globalLeafIndex: 0,
            globalLeafCount: 1,
            ghostText: nil,
            composition: composition,
            decorationRecipe: recipe,
            inkUsedHeight: fragments.first?.placement.maxY ?? 0,
            interstitialKind: kind
        )
    }

    @MainActor
    private static func interstitialKind(
        boundaryID: String,
        seed: Int,
        slot: InterleafCuration.Slot,
        otherIndex: Int,
        photoRequest: FolioPreparedIlluminationRequest,
        interleafTexts: [InterleafCuration.Text],
        interleafEncounters: FolioInterleafEncounterStore,
        usedTextKeys: Set<String>,
        placeLeaves: [GazetteerLeaf],
        illustrationContext: IlluminationPlacementContext,
        usedIllustrations: Set<String>,
        usedPlaces: Set<String>,
        illustrations: [InterleafIllustration]
    ) -> FolioInterstitialKind {

        // Ten consecutive boundaries contain two photos, three illustrated
        // plates and five quieter encounters. Missing personal material does
        // not silently become a bonus illustration slot.
        switch slot {
        case .photo:
            let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
            return status == .authorized || status == .limited
                ? .libraryPhoto(request: photoRequest) : .marginalia
        case .illustration:
            return interleafEncounters.chooseIllustration(
                for: boundaryID, from: illustrations, context: illustrationContext,
                excluding: usedIllustrations, seed: seed &+ 7_919
            ).map { .illustration(assetName: $0) } ?? .marginalia
        case .other:
            switch otherIndex % 5 {
            case 0, 2:
                return interleafEncounters.choose(
                    for: boundaryID, from: interleafTexts,
                    excluding: usedTextKeys, seed: seed
                ).map { .quotation($0) } ?? .marginalia
            case 1:
                return interleafEncounters.choosePlace(
                    for: boundaryID, from: placeLeaves, excluding: usedPlaces
                ).map { .placePlate(leaf: $0) } ?? .marginalia
            default: return .marginalia
            }
        }
    }

    private static func paginate(
        _ surface: SurfacePage,
        metrics: FolioLayoutMetrics
    ) -> [FolioLeaf] {
        let documentID = surface.payload.metadata["pagesRisingFolioDocumentID"]?.nonEmpty
            ?? surface.id
        let blocks = draftBlocks(for: surface)
        var leaves: [FolioLeaf] = []
        var fragments: [FolioFragment] = []
        var composition = FolioLeafCompositor.plan(
            for: surface,
            documentID: documentID,
            leafIndex: 0,
            metrics: metrics
        )
        var regions = FolioLeafRegionPlanner.regions(for: composition, metrics: metrics)
        var cursors = regions.map { FolioRegionCursor(region: $0) }

        func finishLeaf() {
            guard !fragments.isEmpty else { return }
            let lower = fragments.map(\.textRange.lowerBound).min() ?? 0
            let upper = fragments.map(\.textRange.upperBound).max() ?? lower
            let ordinal = leaves.count
            let usedHeight = fragments.map { $0.placement.maxY }.max() ?? 0
            let decorationRecipe = LeafDecorationLibrary.recipe(
                pageType: surface.type,
                metadata: surface.payload.metadata,
                semanticText: fragments.compactMap(\.plainText).joined(separator: "\n"),
                documentID: documentID,
                leafIndex: ordinal
            )
            leaves.append(FolioLeaf(
                id: "\(documentID)::\(lower)::\(ordinal)",
                documentID: documentID,
                pageSize: CGSize(width: metrics.pageWidth, height: metrics.pageHeight),
                surface: surface,
                fragments: fragments,
                inkRegions: regions,
                textRange: lower...upper,
                documentLeafIndex: ordinal,
                documentLeafCount: 1,
                globalLeafIndex: 0,
                globalLeafCount: 1,
                ghostText: nil,
                composition: composition,
                decorationRecipe: decorationRecipe,
                inkUsedHeight: usedHeight
            ))
            fragments = []
            composition = FolioLeafCompositor.plan(
                for: surface,
                documentID: documentID,
                leafIndex: leaves.count,
                metrics: metrics
            )
            regions = FolioLeafRegionPlanner.regions(for: composition, metrics: metrics)
            cursors = regions.map { FolioRegionCursor(region: $0) }
        }

        for (blockPosition, block) in blocks.enumerated() {
            if let media = block.media {
                var placed = false
                while !placed {
                    let spacingAfter = composition.spacingAfter(for: block.role)
                    let desiredHeight = mediaHeight(
                        for: media,
                        composition: composition,
                        metrics: metrics
                    )
                    guard let regionIndex = nextRegionIndex(
                        for: block.role,
                        blockID: block.id,
                        cursors: cursors,
                        minimumHeight: min(72, desiredHeight + spacingAfter)
                    ) else {
                        if !fragments.isEmpty {
                            finishLeaf()
                            continue
                        }
                        if composition.regionPattern != .continuous {
                            composition.regionPattern = .continuous
                            regions = FolioLeafRegionPlanner.regions(
                                for: composition,
                                metrics: metrics
                            )
                            cursors = regions.map { FolioRegionCursor(region: $0) }
                            continue
                        }
                        // Every production blueprint includes a body-capable
                        // region. This defensive path keeps malformed pack art
                        // direction from trapping pagination in an empty loop.
                        guard let fallbackIndex = cursors.firstIndex(where: {
                            $0.region.accepts(block.role)
                        }) ?? cursors.indices.first else { break }
                        let available = max(1, cursors[fallbackIndex].remainingHeight - spacingAfter)
                        placeMedia(
                            media,
                            block: block,
                            height: min(desiredHeight, available),
                            spacingAfter: spacingAfter,
                            regionIndex: fallbackIndex,
                            cursors: &cursors,
                            fragments: &fragments
                        )
                        placed = true
                        continue
                    }

                    let available = max(1, cursors[regionIndex].remainingHeight - spacingAfter)
                    placeMedia(
                        media,
                        block: block,
                        height: min(desiredHeight, available),
                        spacingAfter: spacingAfter,
                        regionIndex: regionIndex,
                        cursors: &cursors,
                        fragments: &fragments
                    )
                    placed = true
                }
                continue
            }

            guard let text = block.text else { continue }
            let characters = Array(text)
            guard !characters.isEmpty else { continue }
            var consumed = 0

            while consumed < characters.count {
                while consumed < characters.count, characters[consumed].isWhitespace {
                    consumed += 1
                }
                guard consumed < characters.count else { break }

                var font = block.role.uiFont(
                    category: metrics.contentSizeCategory,
                    composition: composition
                )
                let spacingAfter = composition.spacingAfter(for: block.role)
                let minimumFragmentHeight = CGFloat(max(1, block.minimumFragmentLines))
                    * (font.lineHeight + composition.lineSpacing(for: block.role))
                    + spacingAfter
                guard let regionIndex = nextRegionIndex(
                    for: block.role,
                    blockID: block.id,
                    cursors: cursors,
                    minimumHeight: minimumFragmentHeight
                ) else {
                    if !fragments.isEmpty {
                        finishLeaf()
                        continue
                    }
                    if composition.regionPattern != .continuous {
                        composition.regionPattern = .continuous
                        regions = FolioLeafRegionPlanner.regions(
                            for: composition,
                            metrics: metrics
                        )
                        cursors = regions.map { FolioRegionCursor(region: $0) }
                        continue
                    }
                    // See the corresponding media fallback above. Exhausting
                    // an incompatible empty blueprint should still advance the
                    // document rather than hang the Book.
                    guard let fallbackIndex = cursors.firstIndex(where: {
                        $0.region.accepts(block.role)
                    }) ?? cursors.indices.first else { break }
                    cursors[fallbackIndex].usedHeight = 0
                    continue
                }

                let displayWidth = fragmentWidth(
                    for: block.role,
                    region: cursors[regionIndex].region,
                    composition: composition,
                    metrics: metrics
                )
                let width = block.role == .privacy
                    ? max(1, displayWidth - 22)
                    : displayWidth
                let available = max(0, cursors[regionIndex].remainingHeight - spacingAfter)
                let remainingText = String(characters[consumed...])
                let alignment = block.preferredAlignment
                    ?? composition.alignment(
                        for: block.role,
                        text: remainingText,
                        blockID: block.id
                    )
                if block.role == .title, consumed == 0 {
                    // A title sized to fill the whole box leaves its own
                    // attribution nowhere to sit, and a short deck then
                    // splits across leaves. Hold back what the deck needs.
                    var deckReserve: CGFloat = 0
                    if let nextTextBlock = blocks.dropFirst(blockPosition + 1).first(where: {
                        $0.text?.nonEmpty != nil
                    }), nextTextBlock.role == .deck, let nextText = nextTextBlock.text?.nonEmpty {
                        let nextFont = nextTextBlock.role.uiFont(
                            category: metrics.contentSizeCategory,
                            composition: composition
                        )
                        let wholeDeck = measuredTextHeight(
                            nextText,
                            role: nextTextBlock.role,
                            font: nextFont,
                            width: fragmentWidth(
                                for: nextTextBlock.role,
                                region: cursors[regionIndex].region,
                                composition: composition,
                                metrics: metrics
                            ),
                            composition: composition,
                            alignment: nextTextBlock.preferredAlignment ?? alignment
                        ) + composition.spacingAfter(for: nextTextBlock.role)
                        if wholeDeck <= nextFont.lineHeight * 6 {
                            deckReserve = min(wholeDeck, available * 0.4)
                        }
                    }
                    font = titleFontFittingWholeBlock(
                        String(characters),
                        baseFont: font,
                        width: width,
                        height: max(1, available - deckReserve),
                        composition: composition,
                        alignment: alignment
                    )
                    if fragments.isEmpty,
                       composition.regionPattern != .continuous,
                       let nextTextBlock = blocks.dropFirst(blockPosition + 1).first(where: {
                           $0.text?.nonEmpty != nil
                       }) {
                        let titleHeight = measuredTextHeight(
                            remainingText,
                            role: block.role,
                            font: font,
                            width: width,
                            composition: composition,
                            alignment: alignment
                        )
                        let nextFont = nextTextBlock.role.uiFont(
                            category: metrics.contentSizeCategory,
                            composition: composition
                        )
                        var nextMinimum = CGFloat(max(1, nextTextBlock.minimumFragmentLines))
                            * (nextFont.lineHeight + composition.lineSpacing(for: nextTextBlock.role))
                            + composition.spacingAfter(for: nextTextBlock.role)
                        // A short attribution or deck is a single thought: it
                        // may not be split across leaves ("…Saint-Exupéry, The"
                        // / "Little Prince"). When the whole of it is only a
                        // few lines, the box must hold all of it or give way.
                        if let nextText = nextTextBlock.text?.nonEmpty {
                            let nextWholeHeight = measuredTextHeight(
                                nextText,
                                role: nextTextBlock.role,
                                font: nextFont,
                                width: fragmentWidth(
                                    for: nextTextBlock.role,
                                    region: cursors[regionIndex].region,
                                    composition: composition,
                                    metrics: metrics
                                ),
                                composition: composition,
                                alignment: nextTextBlock.preferredAlignment ?? alignment
                            ) + composition.spacingAfter(for: nextTextBlock.role)
                            if nextWholeHeight <= nextFont.lineHeight * 6 {
                                nextMinimum = max(nextMinimum, nextWholeHeight)
                            }
                        }
                        if available - titleHeight < nextMinimum {
                            composition.regionPattern = .continuous
                            regions = FolioLeafRegionPlanner.regions(
                                for: composition,
                                metrics: metrics
                            )
                            cursors = regions.map { FolioRegionCursor(region: $0) }
                            continue
                        }
                    }
                }
                var fittingCount = largestFittingPrefix(
                    characters: Array(characters[consumed...]),
                    role: block.role,
                    font: font,
                    width: width,
                    height: available,
                    composition: composition,
                    alignment: alignment
                )
                fittingCount = balancedFittingPrefix(
                    characters: Array(characters[consumed...]),
                    initialCount: fittingCount,
                    role: block.role,
                    font: font,
                    width: width,
                    composition: composition,
                    alignment: alignment,
                    minimumLines: block.minimumFragmentLines
                )

                if block.role == .title,
                   fittingCount < characters.count - consumed,
                   fragments.isEmpty,
                   composition.regionPattern != .continuous {
                    // A display title may shrink within its editorial range,
                    // but it may not be amputated by a decorative opening
                    // box. Fall back to the full reading field and measure it
                    // again before allowing the title to continue.
                    composition.regionPattern = .continuous
                    regions = FolioLeafRegionPlanner.regions(
                        for: composition,
                        metrics: metrics
                    )
                    cursors = regions.map { FolioRegionCursor(region: $0) }
                    continue
                }

                if fittingCount == 0 {
                    if fragments.isEmpty,
                       composition.regionPattern == .continuous {
                        // The continuous fallback is deliberately taller than
                        // one line in production. If an extreme font metric
                        // still disagrees, advance one grapheme rather than
                        // entering a pagination loop; the outer paper clip is
                        // the final safety boundary.
                        fittingCount = 1
                    } else {
                    // This box has no honest baseline left. Exhaust it and let
                    // the same paragraph try the next compatible region on
                    // this leaf before creating another leaf.
                        cursors[regionIndex].usedHeight = cursors[regionIndex].region.frame.height
                        continue
                    }
                }

                let end = min(characters.count, consumed + fittingCount)
                let fragmentText = String(characters[consumed..<end])
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                let measuredHeight = measuredTextHeight(
                    fragmentText,
                    role: block.role,
                    font: font,
                    width: width,
                    composition: composition,
                    alignment: alignment
                )
                let placement = fragmentPlacement(
                    role: block.role,
                    displayWidth: displayWidth,
                    measuredHeight: measuredHeight,
                    cursor: cursors[regionIndex],
                    alignment: alignment
                )
                let lower = block.startOffset + consumed
                let upper = block.startOffset + end - 1
                fragments.append(FolioFragment(
                    id: "\(block.id)-\(lower)",
                    content: .text(fragmentText),
                    role: block.role,
                    textRange: lower...upper,
                    measuredHeight: measuredHeight,
                    pointSize: font.pointSize,
                    spacingAfter: spacingAfter,
                    alignment: alignment,
                    placement: placement
                ))
                cursors[regionIndex].consume(
                    height: measuredHeight + spacingAfter,
                    blockID: block.id
                )
                consumed = end
            }
        }

        finishLeaf()

        if leaves.isEmpty {
            let fallbackComposition = FolioLeafCompositor.plan(
                for: surface,
                documentID: documentID,
                leafIndex: 0,
                metrics: metrics
            )
            let fallbackRecipe = LeafDecorationLibrary.recipe(
                pageType: surface.type,
                metadata: surface.payload.metadata,
                semanticText: decorationSemanticText(for: surface),
                documentID: documentID,
                leafIndex: 0
            )
            let fallbackRegions = FolioLeafRegionPlanner.regions(
                for: fallbackComposition,
                metrics: metrics
            )
            let fallback = FolioFragment(
                id: "fallback",
                content: .text(surface.prompt),
                role: .title,
                textRange: 0...0,
                measuredHeight: 44,
                pointSize: FolioInkRole.title.basePointSize,
                spacingAfter: 0,
                alignment: fallbackComposition.alignment(
                    for: .title,
                    text: surface.prompt,
                    blockID: "fallback"
                ),
                placement: fallbackRegions.first.map {
                    CGRect(
                        x: $0.frame.minX,
                        y: $0.frame.minY,
                        width: $0.frame.width,
                        height: min(44, $0.frame.height)
                    )
                } ?? CGRect(x: 24, y: 18, width: max(1, metrics.contentWidth), height: 44)
            )
            leaves = [FolioLeaf(
                id: "\(documentID)::0::0",
                documentID: documentID,
                pageSize: CGSize(width: metrics.pageWidth, height: metrics.pageHeight),
                surface: surface,
                fragments: [fallback],
                inkRegions: fallbackRegions,
                textRange: 0...0,
                documentLeafIndex: 0,
                documentLeafCount: 1,
                globalLeafIndex: 0,
                globalLeafCount: 1,
                ghostText: nil,
                composition: fallbackComposition,
                decorationRecipe: fallbackRecipe,
                inkUsedHeight: fallback.placement.maxY
            )]
        }

        leaves = rebalancedSparseLeaves(leaves, metrics: metrics)

        let isKeptReadback = surface.payload.metadata["keptPageID"]?.nonEmpty != nil
            || surface.payload.metadata["keptPage"] == "true"
        if !isKeptReadback, surface.pagesRisingNeedsUserInitiatedGeneration || surface.leafPresentation == .shortAnswer {
            let kind: FolioInteractionLeafKind = surface.pagesRisingNeedsUserInitiatedGeneration
                ? .generationRequest : .response
            let desiredHeight = interactionHeight(for: surface, kind: kind, metrics: metrics)
            if let lastIndex = leaves.indices.last,
               let placement = interactionPlacement(
                    after: leaves[lastIndex].fragments,
                    composition: leaves[lastIndex].composition,
                    desiredHeight: desiredHeight,
                    metrics: metrics
               ) {
                leaves[lastIndex].interactionKind = kind
                leaves[lastIndex].interactionPlacement = placement
                leaves[lastIndex].inkUsedHeight = max(
                    leaves[lastIndex].inkUsedHeight,
                    placement.maxY
                )
            } else {
                let ordinal = leaves.count
                let interactionComposition = FolioLeafCompositor.plan(
                    for: surface,
                    documentID: documentID,
                    leafIndex: ordinal,
                    metrics: metrics
                )
                let interactionRecipe = LeafDecorationLibrary.recipe(
                    pageType: surface.type,
                    metadata: surface.payload.metadata,
                    semanticText: decorationSemanticText(for: surface),
                    documentID: documentID,
                    leafIndex: ordinal
                )
                let offset = (leaves.last?.textRange.upperBound ?? 0) + 1
                leaves.append(FolioLeaf(
                    id: "\(documentID)::interaction::\(ordinal)",
                    documentID: documentID,
                    pageSize: CGSize(width: metrics.pageWidth, height: metrics.pageHeight),
                    surface: surface,
                    fragments: [],
                    inkRegions: FolioLeafRegionPlanner.regions(
                        for: interactionComposition,
                        metrics: metrics
                    ),
                    textRange: offset...offset,
                    documentLeafIndex: ordinal,
                    documentLeafCount: 1,
                    globalLeafIndex: 0,
                    globalLeafCount: 1,
                    ghostText: nil,
                    composition: interactionComposition,
                    decorationRecipe: interactionRecipe,
                    inkUsedHeight: desiredHeight,
                    interactionKind: kind
                ))
            }
        }

        return leaves
    }

    private static func interactionHeight(
        for surface: SurfacePage,
        kind: FolioInteractionLeafKind,
        metrics: FolioLayoutMetrics
    ) -> CGFloat {
        switch kind {
        case .pageControls:
            // Full forms own a fresh end leaf; they are never squeezed into
            // the fixed-height response box underneath a paragraph.
            return metrics.contentHeight
        case .generationRequest:
            return 174
        case .conversation:
            return 214
        case .storyChoices:
            return 356
        case .response:
            return 146
        }
    }

    private static func interactionPlacement(
        after fragments: [FolioFragment],
        composition: FolioLeafComposition,
        desiredHeight: CGFloat,
        metrics: FolioLayoutMetrics
    ) -> CGRect? {
        let contentHeight = composition.contentHeight(metrics: metrics)
        let inkBottom = fragments.map { $0.placement.maxY + $0.spacingAfter }.max()
            ?? composition.topInset
        let top = inkBottom + (fragments.isEmpty ? 0 : 14)
        let bottomBreath: CGFloat = 8
        guard top + desiredHeight + bottomBreath <= contentHeight else { return nil }
        return CGRect(
            x: FolioLeafMeasure.inkPadding
                + FolioLeafMeasure.typesettingSafetyInset
                + composition.leadingInset,
            y: top,
            width: composition.contentWidth(for: .body, metrics: metrics),
            height: desiredHeight
        )
    }

    private struct LayoutQuality {
        var sparseLeafCount = 0
        var orphanFragmentCount = 0
        var score: Int { sparseLeafCount * 45 + orphanFragmentCount * 30 }
    }

    /// Regional recipes sometimes leave a single continuation line on fresh
    /// paper even though the preceding continuous leaf has room. Try one
    /// bounded, deterministic reflow candidate and keep it only when its
    /// editorial score improves. This is deliberately not a render-time
    /// search: the winning document is cached with the rest of pagination.
    private static func rebalancedSparseLeaves(
        _ source: [FolioLeaf],
        metrics: FolioLayoutMetrics
    ) -> [FolioLeaf] {
        guard source.count > 1 else { return source }
        var candidate = source
        var index = 1
        while index < candidate.count {
            guard isAccidentallySparse(candidate[index]),
                  let merged = mergingSparseLeaf(
                    candidate[index],
                    into: candidate[index - 1],
                    metrics: metrics
                  ) else {
                index += 1
                continue
            }
            candidate[index - 1] = merged
            candidate.remove(at: index)
        }
        return quality(of: candidate).score < quality(of: source).score
            ? candidate
            : source
    }

    private static func isAccidentallySparse(_ leaf: FolioLeaf) -> Bool {
        guard !leaf.isDecorationPlate,
              leaf.interactionKind == nil,
              !leaf.fragments.isEmpty,
              leaf.fragments.allSatisfy({
                  if case .text = $0.content { return true }
                  return false
              }) else { return false }
        let inkHeight = leaf.fragments.reduce(CGFloat.zero) {
            $0 + $1.measuredHeight + $1.spacingAfter
        }
        let characterCount = leaf.fragments.compactMap(\.plainText).reduce(0) { $0 + $1.count }
        return inkHeight < 92 || characterCount < 150
    }

    private static func mergingSparseLeaf(
        _ sparse: FolioLeaf,
        into previous: FolioLeaf,
        metrics: FolioLayoutMetrics
    ) -> FolioLeaf? {
        guard previous.composition.regionPattern == .continuous,
              let region = previous.inkRegions.first else { return nil }
        var merged = previous
        var y = max(
            region.frame.minY,
            previous.fragments.map { $0.placement.maxY + $0.spacingAfter }.max()
                ?? region.frame.minY
        ) + 8
        var moved: [FolioFragment] = []

        for fragment in sparse.fragments {
            guard case .text(let text) = fragment.content else { return nil }
            let displayWidth = fragmentWidth(
                for: fragment.role,
                region: region,
                composition: previous.composition,
                metrics: metrics
            )
            let textWidth = fragment.role == .privacy
                ? max(1, displayWidth - 22)
                : displayWidth
            let font = fragment.role.uiFont(
                pointSize: fragment.pointSize,
                composition: previous.composition
            )
            let height = measuredTextHeight(
                text,
                role: fragment.role,
                font: font,
                width: textWidth,
                composition: previous.composition,
                alignment: fragment.alignment
            )
            guard y + height + fragment.spacingAfter <= region.frame.maxY else {
                return nil
            }
            let horizontalRoom = max(0, region.frame.width - displayWidth)
            let x: CGFloat
            switch fragment.alignment {
            case .centered: x = region.frame.minX + horizontalRoom / 2
            case .trailing: x = region.frame.maxX - displayWidth
            case .leading, .justified: x = region.frame.minX
            }
            var updated = fragment
            updated.measuredHeight = height
            updated.placement = CGRect(x: x, y: y, width: displayWidth, height: height)
            moved.append(updated)
            y += height + fragment.spacingAfter
        }

        merged.fragments.append(contentsOf: moved)
        let lower = min(previous.textRange.lowerBound, sparse.textRange.lowerBound)
        let upper = max(previous.textRange.upperBound, sparse.textRange.upperBound)
        merged.textRange = lower...upper
        merged.inkUsedHeight = max(previous.inkUsedHeight, y)
        return merged
    }

    private static func quality(of leaves: [FolioLeaf]) -> LayoutQuality {
        var quality = LayoutQuality()
        for leaf in leaves {
            if isAccidentallySparse(leaf) { quality.sparseLeafCount += 1 }
            for fragment in leaf.fragments {
                guard let text = fragment.plainText,
                      [.body, .deck].contains(fragment.role.layoutRole) else { continue }
                let font = fragment.role.uiFont(
                    pointSize: fragment.pointSize,
                    composition: leaf.composition
                )
                let width = fragment.role == .privacy
                    ? max(1, fragment.placement.width - 22)
                    : fragment.placement.width
                if measuredLineCount(
                    text,
                    role: fragment.role,
                    font: font,
                    width: width,
                    composition: leaf.composition,
                    alignment: fragment.alignment
                ) == 1,
                   text.count < 120 {
                    quality.orphanFragmentCount += 1
                }
            }
        }
        return quality
    }

    private static func draftBlocks(for surface: SurfacePage) -> [FolioDraftBlock] {
        var blocks: [FolioDraftBlock] = []
        var textCursor = 0
        var blockIndex = 0
        var seenParagraphs = Set<String>()

        func appendText(_ rawText: String, role: FolioInkRole, key: String) {
            let paragraphs = rawText
                .removingLegacyRenderedPlateReceipts()
                .replacingOccurrences(of: "\r\n", with: "\n")
                .components(separatedBy: "\n\n")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            for paragraph in paragraphs {
                let fingerprint = normalized(paragraph)
                guard !fingerprint.isEmpty,
                      seenParagraphs.insert(fingerprint).inserted else { continue }
                let count = max(1, paragraph.count)
                blocks.append(FolioDraftBlock(
                    id: "\(key)-\(blockIndex)",
                    role: role,
                    text: paragraph,
                    media: nil,
                    startOffset: textCursor,
                    minimumFragmentLines: [.body, .deck].contains(role.layoutRole) ? 2 : 1
                ))
                textCursor += count + 1
                blockIndex += 1
            }
        }

        func appendMedia(_ media: FolioMedia) {
            blocks.append(FolioDraftBlock(
                id: "media-\(blockIndex)",
                role: .body,
                text: nil,
                media: media,
                startOffset: textCursor
            ))
            textCursor += 2
            blockIndex += 1
        }

        // A carried-in scrap is one loose object resting on the bound leaf. Its
        // full text, source, and attachments live inside the inspectable object;
        // typesetting them again as ordinary leaf paragraphs would turn one
        // physical thing back into a decorated Plain Page.
        if let artifact = FolioEphemeraArtifact(surface: surface) {
            appendMedia(.ephemera(artifact))
            return blocks
        }

        let prompt = surface.prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        let headline = surface.payload.headline.trimmingCharacters(in: .whitespacesAndNewlines)
        let detail = surface.detail.trimmingCharacters(in: .whitespacesAndNewlines)
        let body = surface.pagesRisingLeafBody
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let isEnchantmentPreview = surface.type == .enchantment
            && surface.pagesRisingNeedsUserInitiatedGeneration
        let responseOwnsInstruction = responseBoxOwnsInstruction(surface)
        let readingBody = droppingLeadingEditorialCopy(
            body,
            matching: isEnchantmentPreview
                ? [detail, prompt, headline]
                : [prompt, headline, detail]
        )
        let showsReadingBody = (revealsReadingBody(surface) || isEnchantmentPreview)
            && !responseOwnsInstruction
            && !readingBody.isEmpty
            && !equivalent(readingBody, prompt)
            && !equivalent(readingBody, detail)

        // One Page gets one title. Old cards used `prompt` as the tappable hook
        // and `headline` as the title revealed after opening; printing both is
        // a card transition accidentally fossilized on paper. Simple capture
        // Pages keep the question itself. Written Pages keep their headline.
        let title = surface.payload.metadata["folioTitle"]?.nonEmpty
            ?? (responseOwnsInstruction
                ? (surface.payload.metadata["handOpened"] == "true" ? detail : prompt)
                : (headline.nonEmpty ?? prompt))
        appendText(title, role: .title, key: "title")

        // Legacy cards needed a short deck because their body was hidden behind
        // Open. The folio puts the writing on paper immediately. Printing both
        // makes most Pages define themselves twice, then repeat the action a
        // third time in the response box. Keep `detail` only when there is no
        // body to read on this leaf; the body is the canonical Page writing.
        if !isEnchantmentPreview, !showsReadingBody, !responseOwnsInstruction {
            appendText(detail, role: .deck, key: "detail")
        }

        if surface.leafPresentation != .activityPreview, let margin = surface.payload.metadata["bookActedMargin"]?
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !margin.isEmpty {
            let title = surface.payload.metadata["bookActedMarginTitle"]?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let heading = title.flatMap { $0.isEmpty ? nil : "\($0): " } ?? ""
            if surface.payload.metadata["bookInterjectionPhysicalAct"] == "underline",
               let excerpt = surface.payload.metadata["bookInterjectionTargetExcerpt"]?
                .trimmingCharacters(in: .whitespacesAndNewlines),
               !excerpt.isEmpty {
                // The excerpt is always a line of the reader's kept writing.
                appendText("“\(excerpt)”", role: .readerUnderlined, key: "underlined-excerpt")
            }
            appendText("\(heading)\(margin)", role: .handwritten, key: "acted-margin")
        }

        let media = surface.leafPresentation == .activityPreview ? [] : preferredMedia(for: surface)
        if showsReadingBody {
            let bodyParagraphs = readingBody
                .replacingOccurrences(of: "\r\n", with: "\n")
                .components(separatedBy: "\n\n")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            var mediaAfterParagraph: [Int: [FolioMedia]] = [:]
            for (mediaIndex, item) in media.enumerated() {
                let target = max(
                    0,
                    min(
                        max(0, bodyParagraphs.count - 1),
                        ((mediaIndex + 1) * max(1, bodyParagraphs.count)) / (media.count + 1) - 1
                    )
                )
                mediaAfterParagraph[target, default: []].append(item)
            }
            // The Book's question is set the way the Book would mark it: it
            // underlines your sentence, then writes its wondering in the margin.
            // Anywhere else, a paragraph the reader wrote is in their hand.
            let isBookAsk = surface.payload.metadata["bookAsks"] == "true"
            let readerWords = ReaderWords.decoded(surface.payload.metadata)
            for (paragraphIndex, paragraph) in bodyParagraphs.enumerated() {
                let role: FolioInkRole = isBookAsk
                    ? (paragraphIndex == 0 ? .readerUnderlined : (paragraphIndex == 1 ? .handwritten : .body))
                    : (ReaderWords.isReaders(paragraph, among: readerWords) ? .readerHand : .body)
                appendText(paragraph, role: role, key: "body-\(paragraphIndex)")
                for item in mediaAfterParagraph[paragraphIndex] ?? [] {
                    appendMedia(item)
                }
            }
        } else {
            for item in media { appendMedia(item) }
        }

        // `reason` is the Curator's ranking receipt. It remains available on the
        // Surface and in evidence paths, but it is not automatically Book prose.
        // A source that has written a real reader-facing provenance sentence may
        // opt in. This stops mechanical selection explanations from padding
        // every Page after the Page has already spoken for itself.
        if surface.payload.metadata["showReasonInFolio"] == "true" {
            let reason = surface.reason.trimmingCharacters(in: .whitespacesAndNewlines)
            let alreadyPrintedReason = blocks.contains { block in
                guard let text = block.text else { return false }
                return equivalent(text, reason)
            }
            if !reason.isEmpty, !alreadyPrintedReason {
                appendText(reason, role: .provenance, key: "reason")
            }
        }

        if let privacy = surface.payload.metadata["privacy"]?.readerFacingPrivacyLabel {
            appendText(privacy, role: .privacy, key: "privacy")
        }

        return blocks
    }

    private static func droppingLeadingEditorialCopy(
        _ text: String,
        matching candidates: [String]
    ) -> String {
        var paragraphs = text
            .removingLegacyRenderedPlateReceipts()
            .replacingOccurrences(of: "\r\n", with: "\n")
            .components(separatedBy: "\n\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        while let first = paragraphs.first,
              candidates.contains(where: { equivalent(first, $0) }) {
            paragraphs.removeFirst()
        }
        return paragraphs.joined(separator: "\n\n")
    }

    private static func largestFittingPrefix(
        characters: [Character],
        role: FolioInkRole,
        font: UIFont,
        width: CGFloat,
        height: CGFloat,
        composition: FolioLeafComposition,
        alignment: FolioParagraphAlignment
    ) -> Int {
        guard !characters.isEmpty, height > 0 else { return 0 }
        var low = 1
        var high = characters.count
        var best = 0

        while low <= high {
            let middle = (low + high) / 2
            let candidate = String(characters.prefix(middle))
            if measuredTextHeight(
                candidate,
                role: role,
                font: font,
                width: width,
                composition: composition,
                alignment: alignment
            ) <= height {
                best = middle
                low = middle + 1
            } else {
                high = middle - 1
            }
        }

        guard best > 0, best < characters.count else { return best }
        if let breakIndex = characters[..<best].lastIndex(where: { $0.isWhitespace }),
           breakIndex > 0 {
            return breakIndex + 1
        }
        return best
    }

    /// A line stranded by itself is usually a pagination accident, not an
    /// editorial decision. Retreat to an earlier word boundary when a split
    /// would leave only one line on either side. Deliberately short complete
    /// blocks remain allowed.
    private static func balancedFittingPrefix(
        characters: [Character],
        initialCount: Int,
        role: FolioInkRole,
        font: UIFont,
        width: CGFloat,
        composition: FolioLeafComposition,
        alignment: FolioParagraphAlignment,
        minimumLines: Int
    ) -> Int {
        guard minimumLines > 1,
              initialCount > 0,
              initialCount < characters.count else { return initialCount }

        let fullText = String(characters)
        let fullLines = measuredLineCount(
            fullText,
            role: role,
            font: font,
            width: width,
            composition: composition,
            alignment: alignment
        )
        guard fullLines >= minimumLines * 2 else { return initialCount }

        var boundaries: [Int] = []
        var index = initialCount
        while index > 0 {
            index -= 1
            if characters[index].isWhitespace { boundaries.append(index + 1) }
        }
        for boundary in boundaries {
            let first = String(characters[..<boundary])
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let remainder = String(characters[boundary...])
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !first.isEmpty, !remainder.isEmpty else { continue }
            let firstLines = measuredLineCount(
                first,
                role: role,
                font: font,
                width: width,
                composition: composition,
                alignment: alignment
            )
            let remainingLines = measuredLineCount(
                remainder,
                role: role,
                font: font,
                width: width,
                composition: composition,
                alignment: alignment
            )
            if firstLines >= minimumLines, remainingLines >= minimumLines {
                return boundary
            }
        }
        return initialCount
    }

    private static func titleFontFittingWholeBlock(
        _ text: String,
        baseFont: UIFont,
        width: CGFloat,
        height: CGFloat,
        composition: FolioLeafComposition,
        alignment: FolioParagraphAlignment
    ) -> UIFont {
        guard width > 0, height > 0 else { return baseFont }
        let minimumPointSize = max(20, baseFont.pointSize * 0.64)
        var pointSize = baseFont.pointSize

        while pointSize >= minimumPointSize {
            let candidate = UIFont(
                descriptor: baseFont.fontDescriptor,
                size: pointSize
            )
            if measuredTextHeight(
                text,
                role: .title,
                font: candidate,
                width: width,
                composition: composition,
                alignment: alignment
            ) <= height {
                return candidate
            }
            pointSize -= 1
        }

        return UIFont(
            descriptor: baseFont.fontDescriptor,
            size: minimumPointSize
        )
    }

    /// A sentence tip reads as three things, so it is measured and set as
    /// three: a label in the Book's accent ink, the sentence itself held up in
    /// quotation marks like any other quoted line, and then what the Book has
    /// to say about it in ordinary reading type.
    private static func writingTipLayout(
        _ lesson: InterleafWritingCraft.Lesson,
        metrics: FolioLayoutMetrics,
        composition: FolioLeafComposition,
        width: CGFloat
    ) -> FolioWritingTipLayout {
        let accessible = metrics.contentSizeCategory.isAccessibilityCategory
        func block(
            _ text: String, _ role: FolioInkRole, _ alignment: FolioParagraphAlignment,
            width: CGFloat, pointSize: CGFloat? = nil, gapAfter: CGFloat
        ) -> FolioWritingTipBlock {
            let base = role.uiFont(category: metrics.contentSizeCategory, composition: composition)
            let font = pointSize.map { base.withSize($0) } ?? base
            return FolioWritingTipBlock(
                text: text, role: role, alignment: alignment, pointSize: font.pointSize,
                height: measuredTextHeight(
                    text, role: role, font: font, width: width,
                    composition: composition, alignment: alignment
                ),
                gapAfter: gapAfter
            )
        }
        let signOffWidth: CGFloat = accessible ? width : min(150, width * 0.5)
        let asideWidth = accessible ? width : max(1, width - signOffWidth - 10)
        let reading: [FolioWritingTipBlock] = [
            block(lesson.label, .underlined, .leading, width: width, gapAfter: 14),
            block(lesson.quotedExample, .body, accessible ? .leading : .centered,
                  width: width, pointSize: accessible ? 18 : 20, gapAfter: 14),
            block(lesson.explanation + " " + lesson.why, .body, .leading, width: width, gapAfter: 14)
        ]
        let aside = block(lesson.aside, .handwritten, accessible ? .leading : .trailing,
                          width: asideWidth, gapAfter: 0)
        return FolioWritingTipLayout(
            blocks: reading, aside: aside, signOffWidth: signOffWidth,
            asideWidth: asideWidth, stacksFoot: accessible
        )
    }

    private static func measuredTextHeight(
        _ text: String,
        role: FolioInkRole,
        font: UIFont,
        width: CGFloat,
        composition: FolioLeafComposition,
        alignment: FolioParagraphAlignment
    ) -> CGFloat {
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = composition.lineSpacing(for: role)
        paragraph.alignment = alignment.nsTextAlignment
        let attributed = NSAttributedString(string: text, attributes: [
            .font: font,
            .paragraphStyle: paragraph,
            .kern: composition.tracking(for: role)
        ])
        return ceil(attributed.boundingRect(
            with: CGSize(width: width, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            context: nil
        ).height) + FolioLeafMeasure.textBoxVerticalSafetyInset
    }

    private static func measuredLineCount(
        _ text: String,
        role: FolioInkRole,
        font: UIFont,
        width: CGFloat,
        composition: FolioLeafComposition,
        alignment: FolioParagraphAlignment
    ) -> Int {
        let height = max(
            0,
            measuredTextHeight(
                text,
                role: role,
                font: font,
                width: width,
                composition: composition,
                alignment: alignment
            ) - FolioLeafMeasure.textBoxVerticalSafetyInset
        )
        let lineHeight = max(1, font.lineHeight + composition.lineSpacing(for: role))
        return max(1, Int(ceil(height / lineHeight)))
    }

    private static func mediaHeight(
        for media: FolioMedia,
        composition: FolioLeafComposition,
        metrics: FolioLayoutMetrics
    ) -> CGFloat {
        if case .ephemera = media {
            return min(338, composition.contentHeight(metrics: metrics) * 0.82)
        }
        let proportion: CGFloat
        switch composition.dialect {
        case .illuminatedPlate: proportion = 0.58
        case .archive, .weatherCabinet, .atlas: proportion = 0.46
        default: proportion = 0.42
        }
        return min(
            composition.dialect == .illuminatedPlate ? 230 : 196,
            composition.contentHeight(metrics: metrics) * min(0.78, proportion)
        )
    }

    private static func equivalent(_ lhs: String, _ rhs: String) -> Bool {
        let left = normalized(lhs)
        let right = normalized(rhs)
        guard !left.isEmpty, !right.isEmpty else { return left == right }
        if left == right { return true }

        let leftWords = editorialWords(in: left)
        let rightWords = editorialWords(in: right)
        let shorterCount = min(leftWords.count, rightWords.count)
        let longerCount = max(leftWords.count, rightWords.count)
        guard shorterCount >= 3, longerCount > 0 else { return false }
        let shared = leftWords.intersection(rightWords).count
        return shared >= 3
            && Double(shared) / Double(shorterCount) >= 0.78
            && Double(shared) / Double(longerCount) >= 0.52
    }

    private static func normalized(_ text: String) -> String {
        text.lowercased()
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
    }

    private static func editorialWords(in text: String) -> Set<String> {
        let stopWords: Set<String> = [
            "a", "an", "and", "are", "as", "at", "be", "but", "by",
            "for", "from", "has", "have", "here", "i", "in", "is", "it",
            "its", "me", "my", "of", "on", "or", "that", "the", "this",
            "to", "was", "were", "what", "when", "where", "with", "you",
            "your"
        ]
        return Set(text.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber })
            .map(String.init)
            .filter { $0.count > 1 && !stopWords.contains($0) })
    }

    /// A generation request has no finished prose yet. Other Pages print their
    /// bound body, which the presentation policy shortens for activities.
    private static func revealsReadingBody(_ surface: SurfacePage) -> Bool {
        !surface.pagesRisingNeedsUserInitiatedGeneration
    }

    /// On these compact capture Pages the response panel is the Page, not an
    /// add-on beneath another paragraph explaining how to answer it. Keep the
    /// question as the title and let the labelled writing box do the asking.
    /// Kept readbacks have no response panel, so their archived body remains.
    private static func responseBoxOwnsInstruction(_ surface: SurfacePage) -> Bool {
        let isKeptReadback = surface.payload.metadata["keptPageID"]?.nonEmpty != nil
            || surface.payload.metadata["keptPage"] == "true"
        guard !isKeptReadback else { return false }
        switch surface.type {
        case .mood, .diary, .souvenir, .body, .fuel, .location:
            return true
        case .plainPage:
            // A plain Page is usually an empty box to write in. The Pagewright's
            // introduction is a plain Page that is a letter; hiding its body
            // left "Somebody With Scissors" over nothing at all.
            return surface.renderStyle != .loreLetter
        case .weather:
            // The blank Weather preview is an invitation, so its response
            // furniture owns the instruction. Once the sky and Gemma have
            // written the Page, the forecast is the Page's reading matter.
            // Swallowing it here left only the title followed by the generic
            // "The sky" capture leaf.
            return !surface.pagesRisingHasWrittenProse
        case .aboutYou:
            // Not every About You Page is a one-line ask. The pack questions
            // put their instruction in the body and the response box says it
            // better. The Chapter primers, the naming letters, and the Binding
            // are written letters whose prose *is* the Page; swallowing them
            // left the reader a title, a blank box, and nothing to read.
            return surface.renderStyle != .loreLetter
        default:
            return false
        }
    }

    private static func preferredMedia(for surface: SurfacePage) -> [FolioMedia] {
        if let artifact = FolioEphemeraArtifact(surface: surface) {
            return [.ephemera(artifact)]
        }
        let label = surface.payload.headline.isEmpty ? surface.prompt : surface.payload.headline
        var resolved: [FolioMedia] = []
        var seen = Set<String>()

        /// A Note's sender illustration is evidence of who passed the paper,
        /// not a cover photograph. Keep that one asset whole on the leaf while
        /// leaving reader attachments and every other Page's media policy alone.
        func isNoteSenderArtwork(_ asset: BookPageMediaAsset) -> Bool {
            guard surface.type == .note,
                  surface.payload.metadata["senderID"]?.nonEmpty != nil else {
                return false
            }
            let senderReferences = [
                surface.payload.metadata["assetName"],
                surface.payload.metadata["imageAssetReference"]
            ].compactMap { $0?.nonEmpty }
            return senderReferences.contains(asset.reference)
        }

        func append(_ media: FolioMedia, key: String) {
            guard seen.insert(key).inserted else { return }
            resolved.append(media)
        }

        let typedAssets = surface.mediaAssets.filter { !$0.isPagewrightPDF && $0.metadata["authoredMark"] == nil }
        let isCurrentIllumination = surface.type == .illuminatedPhoto
            || surface.type == .enchantment
        if isCurrentIllumination,
           let finished = typedAssets.first(where: { $0.kind == .renderedImageFile }) {
            append(
                .file(path: finished.reference, label: finished.caption.nonEmpty ?? label),
                key: "file:\(finished.reference)"
            )
            return resolved
        }

        if isCurrentIllumination,
           let sourceAssetName = surface.payload.metadata["sourceAssetName"]?.nonEmpty {
            let fallback = FakePhotoIlluminationAnalyzer.analyze(assetName: sourceAssetName)
            let analysis = PhotoAnalysis.fromSurfaceMetadata(
                surface.payload.metadata,
                fallback: fallback
            )
            let draft = IlluminatedPageComposer.compose(
                analysis: analysis,
                sourceAssetName: sourceAssetName,
                seed: abs(surface.id.stableHash),
                assetLocalIdentifier: surface.payload.metadata["assetLocalIdentifier"],
                purpose: surface.type == .enchantment ? .enchantment : .photograph
            )
            append(
                .illuminated(draft: draft, label: label),
                key: "illuminated:\(sourceAssetName)"
            )
            return resolved
        }

        for asset in typedAssets {
            let mediaLabel = asset.caption.nonEmpty ?? label
            switch asset.kind {
            case .bundledImage:
                let media: FolioMedia = surface.type == .illustration || isNoteSenderArtwork(asset)
                    || asset.metadata["storyPlate"] == "true"
                    ? .fittedAsset(name: asset.reference, label: mediaLabel)
                    : .asset(name: asset.reference, label: mediaLabel)
                append(
                    media,
                    key: "asset:\(asset.reference)"
                )
            case .renderedImageFile:
                // A margin sketch is drawn to its own edges; cropping it to
                // fill a photograph's frame would cut the drawing off.
                append(
                    isNoteSenderArtwork(asset) || asset.metadata["marginSketch"] == "true"
                        || asset.metadata["storyPlate"] == "true"
                        ? .fittedFile(path: asset.reference, label: mediaLabel)
                        : .file(path: asset.reference, label: mediaLabel),
                    key: "file:\(asset.reference)"
                )
            case .photoLibraryAsset:
                append(
                    isNoteSenderArtwork(asset)
                        ? .fittedPhotoLibrary(identifier: asset.reference, label: mediaLabel)
                        : .photoLibrary(identifier: asset.reference, label: mediaLabel),
                    key: "photo:\(asset.reference)"
                )
            case .audioFile:
                break
            }
        }

        // Older/generated surfaces may predate SurfacePage's media projection.
        // Keep these fallbacks at the edge and deduplicate them against the
        // typed assets above.
        if let assetName = surface.payload.metadata["assetName"]?.nonEmpty {
            let media: FolioMedia = surface.type == .illustration || surface.type == .note
                ? .fittedAsset(name: assetName, label: label)
                : .asset(name: assetName, label: label)
            append(media, key: "asset:\(assetName)")
        }
        for key in ["renderedPreviewPath", "proofImagePath"] {
            if let path = surface.payload.metadata[key]?.nonEmpty {
                append(.file(path: path, label: label), key: "file:\(path)")
            }
        }
        return resolved
    }

    private static func ghostExcerpt(from text: String) -> String {
        let words = text.split(whereSeparator: { $0.isWhitespace })
        return words.prefix(12).joined(separator: " ")
    }
}

// MARK: - Leaf rendering

private struct FolioTornBindingEdge: View {
    let tint: Color

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                FolioTornBindingEdgeShape()
                    .fill(BookPalette.page)

                FolioTornBindingEdgeShape()
                    .stroke(tint.opacity(0.38), style: StrokeStyle(lineWidth: 1, lineJoin: .round))

                ForEach(0..<6, id: \.self) { index in
                    Capsule()
                        .fill(tint.opacity(index.isMultiple(of: 2) ? 0.24 : 0.14))
                        .frame(width: CGFloat(5 + index % 3), height: 1)
                        .rotationEffect(.degrees(index.isMultiple(of: 2) ? -18 : 14))
                        .position(
                            x: CGFloat(7 + index % 2 * 3),
                            y: proxy.size.height * CGFloat(index + 1) / 7
                        )
                }
            }
            .shadow(color: .black.opacity(0.18), radius: 3, x: 3, y: 1)
        }
    }
}

private struct FolioTornBindingEdgeShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX + 9, y: rect.minY))

        let teeth = 28
        for index in 1...teeth {
            let fraction = CGFloat(index) / CGFloat(teeth)
            let toothX = rect.minX + (index.isMultiple(of: 2) ? 3 : 11)
            path.addLine(to: CGPoint(x: toothX, y: rect.height * fraction))
        }

        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

/// Prepare the controls with their curl host so they are already printed as
/// the leaf turns. Visibility still gates Page-open actions and presentations.
private struct FolioEndLeafControlSession: View {
    let source: SurfacePage
    let session: FolioControlSession
    let pageIndex: Int
    let isVisible: Bool
    let render: (SurfacePage, FolioPageControlActions) -> AnyView
    let onResolve: () -> Void
    let onUnfold: (SurfacePage) -> Void
    let onRestart: () -> Void

    var body: some View {
        let surface = session.currentSurface ?? source
        VStack(spacing: 6) {
            render(surface, FolioPageControlActions(
                parent: source,
                isVisible: isVisible,
                navigate: { next in
                    DispatchQueue.main.async {
                        session.navigate(to: next)
                        onRestart()
                    }
                },
                resolve: onResolve,
                unfold: onUnfold
            ))
            .id(session.navigationRevision)
            .environment(\.folioControlSession, session)
            .environment(\.folioControlPageIndex, pageIndex)
            .environment(\.folioControlStateScope, String(session.navigationRevision))
            .transition(.identity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct FolioLeafPage: View {
    private enum TrashPhase {
        case resting
        case tearingLoose
        case thrownAway
    }

    let leaf: FolioLeaf
    @ObservedObject var interactionStore: FolioInteractionStore
    let canGoBackward: Bool
    let canGoForward: Bool
    let isBusy: Bool
    let isRetiring: Bool
    let animatesArrival: Bool
    let isSelected: Bool
    let isInkVisible: Bool
    var canRecordPhotoVisibility: Bool = true
    let onOpen: () -> Void
    /// How full the moon is tonight, 0...1. Some Pages are keepsakes and the
    /// moon lights them.
    var moonlight: Double = 0
    /// Controls this Page prints on its own leaf.
    var actions: [FolioLeafAction] = []
    var onAction: (FolioLeafAction.Kind) -> Void = { _ in }
    var endLeafControls: (SurfacePage, FolioPageControlActions) -> AnyView = { _, _ in AnyView(EmptyView()) }
    var onResolveControls: () -> Void = {}
    var onUnfoldControls: (SurfacePage) -> Void = { _ in }
    var onRestartControls: () -> Void = {}
    let onKeep: (String, [BookPageMediaAsset]) -> FolioLeafKeepDisposition
    let onDismiss: () -> Void
    let isRibbonHere: Bool
    let onToggleRibbon: () -> Void
    let onNavigate: (Int) -> Void
    var onOpenInterleafSource: (String) -> Void = { _ in }
    let onInspectArtifact: (FolioInspectableArtifact) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.sizeCategory) private var sizeCategory
    @Environment(\.folioLeafIsVerso) private var isVerso
    @State private var hasArrived = false
    @State private var trashPhase: TrashPhase = .resting
    @State private var controlSubmission = FolioControlSubmission()

    private var visualStyle: PageVisualStyle {
        if leaf.surface.type == .festival {
            return PageVisualStyle.festivalStyle(
                accent: leaf.surface.payload.metadata["accent"] ?? ""
            )
        }
        var style = PageVisualStyle.style(for: leaf.surface.type)
        // Gossip's warm paper needs a darker printing ink. The old copper
        // accent was too close to the parchment, especially in the header.
        if leaf.surface.type == .gossip {
            style.accent = LeafInk.gold
            style.symbolColor = LeafInk.gold
        }
        return style
    }

    private var surfaceLabel: String {
        leaf.surface.payload.metadata["surfaceLabel"]?.trimmingCharacters(in: .whitespacesAndNewlines).nonEmpty
            ?? leaf.surface.type.shortTitle
    }

    private var symbolName: String {
        leaf.surface.payload.metadata["symbol"] ?? leaf.surface.type.symbolName
    }

    private var isGenerationPreview: Bool {
        leaf.surface.pagesRisingNeedsUserInitiatedGeneration
    }

    private var isAlreadyKept: Bool {
        leaf.surface.payload.metadata["keptPageID"]?.nonEmpty != nil
    }

    private var isEphemera: Bool {
        leaf.surface.payload.metadata["pagesRisingEphemera"] == "true"
            || leaf.surface.payload.metadata["externalShare"] == "true"
    }

    private var bookInterjectionPhysicalAct: String? {
        leaf.surface.payload.metadata["bookInterjectionPhysicalAct"]
    }

    private var isShadowWonderVariant: Bool {
        leaf.surface.payload.metadata["variant"] == "shadow-wonder"
    }

    private var arrivalIsVisible: Bool {
        !leaf.isFirstDocumentLeaf || reduceMotion || !animatesArrival || hasArrived
    }

    private var makingArrival: BookMakingMoment? {
        guard leaf.documentLeafIndex == 0, !isGenerationPreview, !isAlreadyKept,
              !leaf.isInterstitial else { return nil }
        if leaf.surface.type == .letter || leaf.surface.type == .note || leaf.surface.renderStyle == .loreLetter {
            return .letter
        }
        if leaf.surface.isStoryPlayablePage || leaf.surface.payload.metadata[MonthlyIssuePageMetadata.authoredStoryScene] == "true" {
            return .vignette
        }
        return nil
    }

    private var responseDraft: FolioResponseDraft {
        interactionStore.draft(for: leaf.documentID)
    }

    private var preparedResponse: String {
        let note = responseDraft.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard leaf.surface.type == .mood,
              let weather = responseDraft.selectedOption?.nonEmpty else {
            return note
        }
        return note.isEmpty ? weather : "\(weather): \(note)"
    }

    private var requiresReaderResponse: Bool {
        guard leaf.interactionKind == .response else { return false }
        // This leaf is the Book's answer to a choice the reader already made.
        // Its response box is a margin, not another toll before Keep.
        if leaf.surface.payload.metadata["storyResultLeaf"] == "true"
            || leaf.surface.isAuthoredNarrativeOnlyPage {
            return false
        }
        return leaf.surface.origin == .userAuthored
            || leaf.surface.isReaderFacingAsk
            || leaf.surface.pageCapabilities.asksReader
    }

    var body: some View {
        let decorationRecipe = leaf.decorationRecipe
        let wornLeafShape = FolioWornLeafShape(seed: decorationRecipe.seed)

        return ZStack {
            FolioLeafPatina(
                recipe: decorationRecipe,
                composition: leaf.composition,
                inkUsedHeight: leaf.inkUsedHeight,
                tint: visualStyle.accent
            )

            // Marginalia is part of the paper, never a veil over the ink.
            // Marks may ghost beneath typeset regions; marks that stand in
            // open paper remain fully opaque.
            FolioLeafMarginaliaMarks(
                leaf: leaf,
                // The Book's margin hand carries its mood most plainly.
                accent: moodLettering.map { $0.inked(visualStyle.accent, lean: $0.handLean) } ?? visualStyle.accent,
                handwrittenNote: leaf.decorativeMarginNote,
                interactionStore: interactionStore,
                isVisible: isInkVisible && canRecordPhotoVisibility,
                onInspectArtifact: onInspectArtifact
            )

            if leaf.isFullLeafArtworkInterstitial {
                // Use the stored leaf dimensions, never the wider curl canvas.
                // Navigation floats over the plate instead of shrinking it.
                ZStack {
                    ForEach(leaf.fragments) { fragment in
                        fragmentView(fragment, width: fragment.placement.width)
                    }
                }
                .frame(width: leaf.pageSize.width, height: leaf.pageSize.height)
                .overlay(alignment: .bottom) {
                    interstitialFooter
                        .padding(.horizontal, FolioLeafMeasure.paperPadding)
                        .padding(.bottom, FolioLeafMeasure.paperVerticalPadding)
                        .background {
                            LinearGradient(
                                colors: [.clear, BookPalette.page.opacity(0.94)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                            .allowsHitTesting(false)
                        }
                }
            } else {
                VStack(spacing: 0) {
                    if !leaf.isInterstitial {
                        leafHeader
                    }
                    inkField
                        .bookPageArrival(moment: makingArrival, identity: leaf.id,
                                         active: isInkVisible && canRecordPhotoVisibility && !isRetiring)
                    if leaf.isInterstitial {
                        interstitialFooter
                    } else {
                        leafFooter
                    }
                }
                // A UIKit label is allowed to report an ideal width larger than
                // its proposal. Without a fixed paper field, one long first-leaf
                // title can therefore widen this entire VStack behind the curl
                // and leave only its middle visible. The physical leaf, not any
                // child, owns the coordinate space.
                .frame(
                    width: FolioLeafMeasure.paperFieldWidth(pageWidth: leaf.pageSize.width),
                    height: FolioLeafMeasure.paperFieldHeight(pageHeight: leaf.pageSize.height),
                    alignment: .top
                )
                .padding(.horizontal, FolioLeafMeasure.paperPadding)
                .padding(.vertical, FolioLeafMeasure.paperVerticalPadding)
            }

            if isRetiring {
                retirementVeil
            }
        }
        // UIPageViewController's transition view is wider than the leaf while
        // curling. Stay the size semantic pagination used; hidden transition
        // paper must never become readable or tappable paper.
        .frame(width: leaf.pageSize.width, height: leaf.pageSize.height)
        .parchmentSurface(
            style: visualStyle,
            paperStock: decorationRecipe.paperStock,
            textureSeed: decorationRecipe.seed,
            isActive: true
        )
        .overlay { moonlitPaper }
        .overlay {
            leafInkLayer
                .bookUIKitInkAbsorption(
                    isActive: responseDraft.isAbsorbingInk,
                    seed: "\(leaf.id)|reader-pencil",
                    startedAt: responseDraft.inkAbsorptionStartedAt
                )
        }
        .clipShape(wornLeafShape)
        .overlay(alignment: isVerso ? .trailing : .leading) {
            if trashPhase == .resting || reduceMotion {
                FolioOpenLeafBinding(tint: visualStyle.accent)
                    .frame(width: 31)
                    .padding(.vertical, 8)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            } else {
                FolioTornBindingEdge(tint: visualStyle.accent)
                    .frame(width: 24)
                    .padding(.vertical, 7)
                    .offset(x: -2)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                    .transition(.opacity)
            }
        }
        .overlay(alignment: .topTrailing) {
            if !leaf.isInterstitial, bookInterjectionPhysicalAct == "dog-ear" {
                BookInterjectionDogEarMark(tint: visualStyle.accent)
                    .frame(width: 52, height: 52)
                    .allowsHitTesting(false)
                    .accessibilityLabel("I dog-eared this Page")
            }
        }
        .overlay(alignment: .trailing) {
            if !leaf.isInterstitial, bookInterjectionPhysicalAct == "smudge" {
                BookInterjectionSmudgeMark(tint: visualStyle.accent)
                    .frame(width: 58, height: 86)
                    .offset(x: 8, y: 20)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .overlay(alignment: .bottomTrailing) {
            // The tail-outer corner, where a printed leaf carries its number.
            if !leaf.isInterstitial {
                Text("\(leaf.documentLeafIndex + 1)/\(leaf.documentLeafCount)")
                    .font(.caption2.monospacedDigit().weight(.bold))
                    .foregroundStyle(BookPalette.ink.opacity(0.42))
                    .padding(.trailing, 16)
                    .padding(.bottom, 9)
                    .accessibilityHidden(true)
            }
        }
        .overlay(alignment: .bottomTrailing) {
            if !leaf.isInterstitial, bookInterjectionPhysicalAct == "left-open" {
                BookInterjectionOpenLeafMark(tint: visualStyle.accent)
                    .frame(width: 72, height: 42)
                    .offset(x: 7, y: 12)
                    .allowsHitTesting(false)
                    .accessibilityLabel("I left an older Page open here")
            }
        }
        .clipShape(wornLeafShape)
        .overlay {
            wornLeafShape
                .stroke(
                    isSelected ? BookPalette.lampGold.opacity(0.88) : visualStyle.accent.opacity(0.26),
                    lineWidth: isSelected ? 2 : 1
                )
                .padding(2)
                .allowsHitTesting(false)
        }
        .shadow(color: .black.opacity(0.26), radius: 10, x: 1, y: 7)
        .environment(\.bookLeafInkArrival, interactionStore.inkArrival(for: leaf))
        .environment(\.bookLeafInkEnabled, leaf.inkEmergenceID != nil)
        .environment(\.folioWordContext, FolioWordContext(
            leafKey: leaf.surface.payload.metadata["keptPageID"]?.nonEmpty ?? leaf.surface.id,
            pageID: leaf.surface.payload.metadata["keptPageID"]?.nonEmpty,
            openPage: onOpenInterleafSource
        ))
        .onPreferenceChange(FolioControlSubmissionKey.self) { controlSubmission = $0 }
        .onPreferenceChange(FolioControlPaginationKey.self) { starts in
            guard leaf.interactionKind == .pageControls, isInkVisible, canRecordPhotoVisibility,
                  !controlSubmission.isBusy, !responseDraft.isAbsorbingInk else { return }
            let session = interactionStore.controlSession(for: leaf.documentID)
            let revision = session.navigationRevision
            DispatchQueue.main.async {
                guard session.navigationRevision == revision,
                      !controlSubmission.isBusy, !responseDraft.isAbsorbingInk else { return }
                interactionStore.updateControlPages(starts, for: leaf.documentID, visiblePage: leaf.controlPageIndex)
            }
        }
        .environment(\.folioPhotoIsVisible, isInkVisible && !isRetiring && canRecordPhotoVisibility)
        .opacity(isRetiring ? 1 : (arrivalIsVisible ? 1 : 0))
        .offset(y: reduceMotion || arrivalIsVisible ? 0 : 18)
        .scaleEffect(reduceMotion || arrivalIsVisible ? 1 : 0.985, anchor: .bottom)
        .rotationEffect(.degrees(trashRotation), anchor: .leading)
        .offset(x: trashOffset.width, y: trashOffset.height)
        .scaleEffect(trashScale, anchor: .leading)
        .opacity(trashOpacity)
        .allowsHitTesting(!isRetiring && trashPhase == .resting && !responseDraft.isAbsorbingInk)
        .contextMenu {
            if !leaf.isInterstitial {
                Button(action: onToggleRibbon) {
                    Label(
                        isRibbonHere ? "Take the bookmark out" : "Bookmark this Page",
                        systemImage: isRibbonHere ? "bookmark.slash" : "bookmark"
                    )
                }
            }
            if !leaf.isInterstitial, leaf.isLastDocumentLeaf {
                if isGenerationPreview {
                    Button(action: onOpen) {
                        Label("Let Me Write", systemImage: "pencil.and.scribble")
                    }
                } else if !isAlreadyKept {
                    Button(action: keepWithSinkingInk) {
                        if leaf.surface.type == .askTheBook {
                            Label("Let's chat", systemImage: "text.bubble.fill")
                        } else {
                            Label("Keep", systemImage: "bookmark.fill")
                        }
                    }
                    .disabled(keepIsDisabled)
                }
                Button(role: isEphemera ? nil : .destructive, action: trashLeaf) {
                    Label(
                        isEphemera ? "Tuck deeper" : "Rip It Out",
                        systemImage: isEphemera ? "rectangle.portrait.and.arrow.forward" : "scissors"
                    )
                }
            }
        }
        .accessibilityValue(
            leaf.isInterstitial
                ? "A visual leaf between Pages"
                : "\(surfaceLabel), leaf \(leaf.documentLeafIndex + 1) of \(leaf.documentLeafCount)"
        )
        .accessibilityHint(reduceMotion ? "Use the previous and next leaf buttons." : "Curl an edge, or use the previous and next leaf buttons.")
        .accessibilityAction(named: Text("Previous leaf")) {
            if canGoBackward { onNavigate(-1) }
        }
        .accessibilityAction(named: Text("Next leaf")) {
            if canGoForward { onNavigate(1) }
        }
        .onAppear(perform: synchronizeArrival)
        .onAppear { interactionStore.restoreInk(for: leaf.documentID) }
        .onChange(of: animatesArrival) { _, _ in synchronizeArrival() }
        .onChange(of: reduceMotion) { _, _ in synchronizeArrival() }
        .task(id: isInkVisible) {
            if isInkVisible {
                await BookLeafInkClock.waitForHold()
                guard !Task.isCancelled else { return }
                interactionStore.revealInk(on: leaf)
            } else {
                interactionStore.settleInk(on: leaf)
            }
        }
        .onDisappear {
            interactionStore.settleInk(on: leaf)
            // A specialized Keep can open the established sheet with these
            // same words. Returning to an unretired leaf must permit editing.
            interactionStore.restoreInk(for: leaf.documentID)
        }
    }

    private var leafHeader: some View {
        // The flags take their own room beside the header instead of being
        // drawn over it. Overlaid at either edge, "NEW PAGE" landed across some
        // title device's label (a long centred one like the Wonder Compass's,
        // or `specimenLabel` / `letterhead` starting at the leading edge). Laid
        // out alongside, the header just narrows while a flag is showing.
        HStack(spacing: 0) {
            FolioComposedLeafHeader(
                label: surfaceLabel,
                symbolName: symbolName,
                composition: leaf.composition,
                accent: visualStyle.accent,
                leafNumber: leaf.documentLeafIndex + 1
            )
            .frame(maxWidth: .infinity)
            .layoutPriority(0)

            HStack(spacing: 5) {
                if showsNewFlag {
                    Text(animatesArrival ? "NEW" : "NEW PAGE")
                        .font(.system(size: 7.5, weight: .black))
                        .tracking(0.7)
                        .foregroundStyle(visualStyle.accent)
                        .padding(.vertical, 3)
                        .padding(.horizontal, 5)
                        .background(BookPalette.page.opacity(0.72), in: Capsule())
                        .overlay { Capsule().stroke(visualStyle.accent.opacity(0.28), lineWidth: 1) }
                }

                if isShadowWonderVariant {
                    Image(systemName: "theatermasks.fill")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(BookPalette.violet)
                        .accessibilityLabel("Shadow Wonder variant")
                }
            }
            .fixedSize()
            .padding(.leading, showsNewFlag || isShadowWonderVariant ? 6 : 0)
            .layoutPriority(1)
        }
        .frame(height: leaf.composition.headerHeight)
        .padding(.bottom, 7)
    }

    private var showsNewFlag: Bool {
        leaf.isFirstDocumentLeaf && (animatesArrival || leaf.globalLeafIndex > 0)
    }

    @ViewBuilder
    private var inkField: some View {
        if leaf.interactionKind == .pageControls {
            FolioEndLeafControlSession(
                source: leaf.surface,
                session: interactionStore.controlSession(for: leaf.documentID),
                pageIndex: leaf.controlPageIndex,
                isVisible: isInkVisible && canRecordPhotoVisibility && !isRetiring,
                render: endLeafControls,
                onResolve: onResolveControls,
                onUnfold: onUnfoldControls,
                onRestart: onRestartControls
            )
        } else if let kind = leaf.interactionKind,
           let placement = leaf.interactionPlacement {
            GeometryReader { _ in
                ZStack(alignment: .topLeading) {
                    printedInkField
                    interactionPanel(kind, compact: true)
                        .frame(width: placement.width, height: placement.height)
                        .position(x: placement.midX, y: placement.midY)
                }
            }
        } else if let kind = leaf.interactionKind {
            interactionPanel(kind, compact: false)
        } else {
            printedInkField
        }
    }

    @ViewBuilder
    private func interactionPanel(
        _ kind: FolioInteractionLeafKind,
        compact: Bool
    ) -> some View {
        switch kind {
        case .pageControls:
            EmptyView() // The complete control session owns the ink field.
        case .response:
            FolioResponseLeafPanel(
                surface: leaf.surface,
                accent: visualStyle.accent,
                draft: interactionStore.binding(for: leaf.documentID),
                compact: compact
            )
        case .generationRequest:
            FolioGenerationRequestLeaf(
                surface: leaf.surface,
                accent: visualStyle.accent,
                isBusy: isBusy,
                compact: compact
            )
        case .conversation:
            FolioConversationLeafPanel(
                surface: leaf.surface,
                accent: visualStyle.accent,
                compact: compact,
                onSay: { line in _ = onKeep(line, []) }
            )
        case .storyChoices:
            FolioStoryChoicesLeafPanel(
                actions: actions.filter { $0.kind.isStoryChoice },
                accent: visualStyle.accent,
                onAction: onAction
            )
        }
    }

    private var printedInkField: some View {
        GeometryReader { fieldProxy in
            // UIPageViewController may offer its hosted SwiftUI tree the full
            // transition canvas even though only the narrower paper rectangle
            // is visible. `maxWidth: .infinity` then typesets against invisible
            // paper and the curl clips both ends of every line. Resolve the ink
            // measure from the leaf we can actually see and give the stack that
            // exact width. This is the safety contract for every Page type.
            // Never use `fieldProxy.size.width` for typesetting. During a curl
            // UIPageViewController can briefly propose its wider transition
            // canvas here, especially to the first controller in a document.
            // Pagination already stored the real paper size on the leaf.
            let paperFieldWidth = FolioLeafMeasure.paperFieldWidth(
                pageWidth: leaf.pageSize.width
            )
            ZStack(alignment: .topLeading) {
                FolioDynamicRuling(
                    style: leaf.composition.rulingStyle,
                    tint: visualStyle.accent,
                    seed: leaf.composition.seed
                )
                .allowsHitTesting(false)
                .accessibilityHidden(true)

                if let ghostText = leaf.ghostText {
                    Text(ghostText)
                        .font(.system(size: 20, design: .serif))
                        .foregroundStyle(BookPalette.ink.opacity(leaf.composition.ghostOpacity))
                        .lineSpacing(7)
                        .frame(width: max(1, paperFieldWidth - 48), alignment: .leading)
                        .scaleEffect(x: -1, y: 1)
                        .rotationEffect(.degrees(2))
                        .offset(x: 24, y: 52)
                        .blur(radius: 0.35)
                        .bookInkEmergence(seed: "\(leaf.id)|ghost")
                        .clipped()
                        .accessibilityHidden(true)
                }

                LinearGradient(
                    colors: [
                        visualStyle.accent.opacity(0.00),
                        visualStyle.accent.opacity(0.025),
                        BookPalette.ink.opacity(0.045)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .blendMode(.multiply)
                .allowsHitTesting(false)
                .accessibilityHidden(true)

                FolioRegionFurniture(
                    regions: leaf.inkRegions,
                    pattern: leaf.composition.regionPattern,
                    tint: visualStyle.accent,
                    seed: leaf.composition.seed
                )
                .allowsHitTesting(false)
                .accessibilityHidden(true)

                ForEach(leaf.fragments) { fragment in
                    fragmentView(fragment, width: fragment.placement.width)
                        .frame(
                            width: fragment.placement.width,
                            height: fragment.placement.height,
                            alignment: fragment.alignment.frameAlignment
                        )
                        .position(
                            x: fragment.placement.midX,
                            y: fragment.placement.midY
                        )
                }
            }
            .frame(width: paperFieldWidth, height: fieldProxy.size.height, alignment: .topLeading)
            .clipped()
            .overlay(alignment: .bottomLeading) {
                FolioInkBleed(tint: visualStyle.accent, seed: leaf.id)
                    .frame(height: 20)
                    .padding(.horizontal, 28)
                    .opacity(leaf.composition.inkBleedOpacity)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }

    @ViewBuilder
    private func fragmentView(_ fragment: FolioFragment, width: CGFloat) -> some View {
        switch fragment.content {
        case .text(let text):
            if fragment.role == .body,
               case .quotation(let quotation)? = leaf.interstitialKind,
               !quotation.sources.isEmpty {
                interleafSourceText(text, fragment: fragment, width: width, quotation: quotation)
            } else if fragment.role == .title {
                FolioComposedTitleText(
                    text: text,
                    pointSize: fragment.pointSize,
                    composition: leaf.composition,
                    accent: visualStyle.accent,
                    width: width,
                    measuredHeight: fragment.measuredHeight,
                    alignment: fragment.alignment
                )
                .accessibilityLabel(text)
            } else if fragment.role == .privacy {
                HStack(alignment: .top, spacing: 5) {
                    Image(systemName: "lock.shield")
                        .font(.system(size: max(10, fragment.pointSize * 0.84), weight: .semibold))
                        .foregroundStyle(color(for: fragment.role))
                    FolioWrappedText(
                        text: text,
                        role: fragment.role,
                        pointSize: fragment.pointSize,
                        composition: leaf.composition,
                        color: color(for: fragment.role),
                        width: max(1, width - 22),
                        measuredHeight: fragment.measuredHeight,
                        alignment: .leading
                    )
                    .frame(
                        width: max(1, width - 22),
                        height: fragment.measuredHeight,
                        alignment: .leading
                    )
                }
                    .frame(width: width, alignment: .leading)
                    .accessibilityLabel(accessibilityLabel(for: text, role: fragment.role))
            } else {
                FolioWrappedText(
                    text: text,
                    role: fragment.role,
                    pointSize: fragment.pointSize,
                    composition: leaf.composition,
                    color: color(for: fragment.role),
                    width: width,
                    measuredHeight: fragment.measuredHeight,
                    alignment: fragment.alignment,
                    accent: visualStyle.accent,
                    // Only the fragment that opens the block may spend the
                    // accent, so a Page split across several fragments cannot
                    // colour a word in each of them.
                    isOpeningFragment: fragment.textRange.lowerBound == 0
                )
                    .frame(
                        width: width,
                        height: fragment.measuredHeight,
                        alignment: fragment.alignment.frameAlignment
                    )
                    .accessibilityLabel(accessibilityLabel(for: text, role: fragment.role))
                    .accessibilityHidden(fragment.role == .handwritten)
                    .overlay {
                        if fragment.role == .handwritten {
                            inspectionButton(
                                for: .handwriting(text, accent: visualStyle.accent)
                            )
                        }
                    }
            }
        case .image(let media):
            FolioMediaView(
                media: media,
                accent: visualStyle.accent,
                fillsArtworkLeaf: leaf.isFullLeafArtworkInterstitial
            )
                // The paginator owns this rectangle. In particular, a tall
                // Illustration plate may fit inside it but may never paint
                // through the neighboring prose fragment.
                .frame(width: width, height: fragment.measuredHeight)
                .clipped()
                .bookInkEmergence(seed: "\(leaf.id)|\(fragment.id)", style: .picture, isEnabled: !media.hasSeparatePigment)
                .accessibilityHidden(true)
                .overlay {
                    inspectionButton(
                        for: .media(media, accent: visualStyle.accent)
                    )
                }
        }
    }

    private func inspectionButton(
        for artifact: FolioInspectableArtifact
    ) -> some View {
        Button {
            BookFeedback.pressTick()
            onInspectArtifact(artifact)
        } label: {
            Color.clear
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Open \(artifact.label) full screen")
        .accessibilityHint("Shows this piece of the leaf at a larger size")
    }

    /// The Book's mood, shown only in its ink (see `BookMoodLettering`).
    private var moodLettering: BookMoodLettering? { BookMoodInk.shared.lettering }

    private func color(for role: FolioInkRole) -> Color {
        let plain = plainColor(for: role)
        guard let mood = moodLettering else { return plain }
        switch role {
        case .body, .deck, .provenance: return mood.inked(plain, lean: mood.printLean)
        case .handwritten, .underlined: return mood.inked(plain, lean: mood.handLean)
        // Titles keep the Page's own colours, and the reader's hand is theirs.
        case .title, .privacy, .readerHand, .readerUnderlined: return plain
        }
    }

    private func plainColor(for role: FolioInkRole) -> Color {
        switch role {
        case .title:
            return leaf.composition.titleUsesAccent ? visualStyle.accent : BookPalette.ink
        case .deck: return BookPalette.ink.opacity(0.84)
        case .body: return BookPalette.ink.opacity(0.94)
        case .handwritten, .underlined: return visualStyle.accent.opacity(0.92)
        case .readerHand, .readerUnderlined: return BookHand.readerInkColor
        case .provenance: return BookPalette.ink.opacity(0.68)
        case .privacy: return visualStyle.accent
        }
    }

    private func accessibilityLabel(for text: String, role: FolioInkRole) -> String {
        switch role {
        case .handwritten: return "Written in the margin: \(text)"
        case .underlined: return "I underlined: \(text)"
        case .readerUnderlined: return "You wrote, and I underlined: \(text)"
        case .privacy: return "Privacy: \(text)"
        default: return text
        }
    }

    private var leafFooter: some View {
        // Two 46pt actions and a 44pt turn strip fit the existing 146pt footer.
        VStack(spacing: 5) {
            if leaf.isLastDocumentLeaf {
                leafOpenAction
                finalLeafActions
            }
            navigationStrip
        }
        .foregroundStyle(visualStyle.accent)
        .frame(
            height: sizeCategory.isFolioAccessibilityCategory ? 170 : 146,
            alignment: .bottom
        )
        .padding(.top, 7)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(visualStyle.accent.opacity(0.22))
                .frame(height: 1)
        }
    }

    /// The quotation itself is the source handle. Its measured ink remains
    /// unchanged; the center text rectangle owns the tap, leaving page edges
    /// available to the curl gesture.
    @ViewBuilder
    private func interleafSourceText(
        _ text: String, fragment: FolioFragment, width: CGFloat,
        quotation: InterleafCuration.Text
    ) -> some View {
        if quotation.sources.count == 1, let source = quotation.sources.first {
            Button { onOpenInterleafSource(source.pageID) } label: {
                interleafSourceInk(text, fragment: fragment, width: width)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(text)
            .accessibilityHint("Opens the original kept Page")
        } else {
            Menu {
                ForEach(quotation.sources, id: \.pageID) { source in
                    Button {
                        onOpenInterleafSource(source.pageID)
                    } label: {
                        Text(source.title)
                        Text(source.date.formatted(date: .abbreviated, time: .shortened))
                    }
                }
            } label: {
                interleafSourceInk(text, fragment: fragment, width: width)
            }
            .buttonStyle(.plain)
            .menuIndicator(.hidden)
            .accessibilityLabel(text)
            .accessibilityHint("Choose a kept Page behind this finding")
        }
    }

    private func interleafSourceInk(_ text: String, fragment: FolioFragment, width: CGFloat) -> some View {
        FolioWrappedText(
            text: text, role: fragment.role, pointSize: fragment.pointSize,
            composition: leaf.composition, color: color(for: fragment.role),
            width: width, measuredHeight: fragment.measuredHeight,
            alignment: fragment.alignment, accent: visualStyle.accent,
            isOpeningFragment: fragment.textRange.lowerBound == 0
        )
        .frame(width: width, height: fragment.measuredHeight, alignment: fragment.alignment.frameAlignment)
        .contentShape(Rectangle())
        .accessibilityHidden(true)
    }

    /// Loose leaves keep only their ordinary turning strip below the ink.
    private var interstitialFooter: some View {
        navigationStrip
            .foregroundStyle(visualStyle.accent)
            .frame(height: FolioLeafMeasure.interstitialFooterHeight, alignment: .bottom)
            .padding(.top, FolioLeafMeasure.interstitialFooterTopPadding)
    }

    /// The way into the Page itself.
    ///
    /// A leaf can set prose and take a written answer. It cannot show the
    /// waking button, a photograph picker, a spell being cast, a dice roll, or
    /// any of the controls a Page builds for itself in `CapturePageSheet` — and
    /// `onOpen` was reachable only from a generation preview, so for every other
    /// Page those controls had no door at all. The welcome Page says "I put the
    /// waking button inside" and there was no inside to get to.
    ///
    /// The first attempt at this asked the capability contract which Pages had
    /// something worth opening. That was too clever and it missed the very case
    /// that started this: the welcome Page does not need the brain to open, it
    /// *offers to install it*, which no contract field describes. The shelf card
    /// this Book replaced simply offered a door on everything, so that is what
    /// a leaf owes too. This is restored parity, not new policy.
    private var openInvitation: String? {
        guard leaf.isLastDocumentLeaf, !isGenerationPreview else { return nil }

        // A Page with a verb of its own says it. "Unfold the Page" is the plain
        // verb; "Choose a photo and cast" is the Book asking for something.
        let invitation = leaf.surface.leafInvitation?.title ?? "Unfold the Page"

        // Whatever the wording, the Belief cost is disclosed the same way it was
        // on the shelf card this Book replaced.
        guard BeliefEconomyPolicy.generationKind(for: leaf.surface) != nil else {
            return invitation
        }
        return "\(invitation): borrows some Belief"
    }

    private var openInvitationSymbol: String {
        leaf.surface.leafInvitation?.symbol ?? "hand.tap"
    }

    /// On an iPad the Pencil writes on the paper itself; a finger still turns
    /// the leaf and presses what is printed on it. Nothing here on a phone.
    @ViewBuilder
    private var leafInkLayer: some View {
        if UIDevice.current.userInterfaceIdiom == .pad,
           leaf.interactionKind != .pageControls,
           !leaf.isInterstitial,
           !leaf.isEnding,
           trashPhase == .resting {
            let draft = interactionStore.binding(for: leaf.documentID)
            let leafIndex = leaf.documentLeafIndex
            FolioLeafInkCanvas(
                drawing: Binding(
                    get: { draft.wrappedValue.leafInk[leafIndex] },
                    set: { data in
                        var next = draft.wrappedValue
                        next.leafInk[leafIndex] = data
                        draft.wrappedValue = next
                    }
                ),
                ink: UIColor(BookPalette.ink)
            )
            .accessibilityHidden(true)
        }
    }

    /// A souvenir is a scrap of a day the reader decided to keep, and the moon
    /// lights keepsakes.
    ///
    /// Not an action and not chrome: this is the leaf's material answering the
    /// world, the same family as the deckle edge and the foxing. It is painted
    /// into the paper *under* the ink, because moonlight falls on a page rather
    /// than over the writing.
    ///
    /// Proportional to how full the moon actually is, with no floor — a gibbous
    /// night is faintly lit and only a full one properly glows. A threshold
    /// would have made this a light switch, and the reader would never catch the
    /// Book getting brighter as the month turned.
    @ViewBuilder
    private var moonlitPaper: some View {
        let lit = !leaf.isInterstitial && leaf.surface.type.isLitByTheMoon
            ? min(1, max(0, moonlight))
            : 0
        if lit > 0.02 {
            // Cool against warm parchment, and kept low: this has to be felt at
            // a glance and never fought when the reader is actually reading.
            RadialGradient(
                colors: [
                    Color(red: 0.86, green: 0.91, blue: 1.0).opacity(0.30 * lit),
                    Color(red: 0.80, green: 0.86, blue: 1.0).opacity(0.12 * lit),
                    .clear
                ],
                center: .init(x: 0.5, y: 0.34),
                startRadius: 0,
                endRadius: max(leaf.pageSize.width, leaf.pageSize.height) * 0.72
            )
            .blendMode(.screen)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    private func unfoldPage() {
        let draft = responseDraft
        let media = draft.extraMedia + FolioLeafInk.keptMedia(draft.leafInk, sourceID: leaf.surface.sourceID)
        onUnfoldControls(leaf.surface.unfoldingFromLeaf(draft: preparedResponse, media: media))
    }

    /// A first-week lesson's button is its next step: the Pixie lands on it.
    private var isGuidedLessonButton: Bool {
        (leaf.surface.payload.metadata["lessonButton"] != nil || FirstRunPageSequence.isInscriptionGuidance(leaf.surface))
            && !isBusy && !controlSubmission.isBusy
    }

    @ViewBuilder
    private var leafOpenAction: some View {
        if let invitation = openInvitation {
            Button {
                if isGuidedLessonButton { PixieGuidePerch.shared.pressed() }
                unfoldPage()
            } label: {
                Label(invitation, systemImage: openInvitationSymbol)
                    .lineLimit(2)
                    .minimumScaleFactor(0.76)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 46)
            }
            .buttonStyle(.plain)
            .font(.callout.weight(.black))
            .foregroundStyle(BookPalette.page)
            .background(visualStyle.accent, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .disabled(isBusy || controlSubmission.isBusy)
            .opacity(isBusy || controlSubmission.isBusy ? 0.5 : 1)
            .pixieGuideTarget(isGuidedLessonButton, priority: 2, activate: unfoldPage)
            .accessibilityHint("Unfolds the Page, where this one's own controls are")
        }
    }

    @ViewBuilder
    private var finalLeafActions: some View {
        if isEphemera {
            Button(action: trashLeaf) {
                Label("Tuck deeper", systemImage: "rectangle.portrait.and.arrow.forward")
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: 46)
            }
            .buttonStyle(.plain)
            .font(.callout.weight(.bold))
            .foregroundStyle(visualStyle.accent)
            .background(
                BookPalette.page.opacity(0.34),
                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(visualStyle.accent.opacity(0.48), lineWidth: 1)
            }
            .accessibilityHint("Removes this visiting scrap from today's binding. Its kept original stays in the Stacks.")
        } else {
            HStack(spacing: 9) {
                Button(role: .destructive, action: trashLeaf) {
                    Label("Rip It Out", systemImage: "scissors")
                        .lineLimit(1)
                        .minimumScaleFactor(0.78)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 46)
                }
                .buttonStyle(.plain)
                .font(.callout.weight(.bold))
                .foregroundStyle(visualStyle.accent)
                .background(
                    BookPalette.page.opacity(0.34),
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                )
                .overlay {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(visualStyle.accent.opacity(0.48), lineWidth: 1)
                }
                .accessibilityHint(leaf.surface.payload.metadata[MonthlyIssuePageMetadata.authoredStoryScene] == "true"
                    ? "Lets this monthly scene go. It won't be offered again in this story."
                    : "Rips this Page from the Book. The Book can call it back.")

                if isGenerationPreview {
                    Button(action: onOpen) {
                        Label(
                            isBusy ? "I'm writing…" : "Let me write",
                            systemImage: isBusy ? "circle.dotted" : "pencil.and.scribble"
                        )
                        .symbolEffect(
                            .pulse,
                            options: .speed(0.58),
                            isActive: isBusy && !reduceMotion
                        )
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 46)
                    }
                    .buttonStyle(.plain)
                    .font(.callout.weight(.black))
                    .foregroundStyle(BookPalette.page)
                    .background(visualStyle.accent, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .disabled(isBusy)
                } else {
                    Button(action: keepWithSinkingInk) {
                        Label(isAlreadyKept ? "Kept" : "Keep", systemImage: "bookmark.fill")
                            .frame(maxWidth: .infinity)
                            .frame(minHeight: 46)
                    }
                    .buttonStyle(.plain)
                    .font(.callout.weight(.black))
                    .foregroundStyle(BookPalette.page)
                    .background(visualStyle.accent, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .disabled(keepIsDisabled)
                    .opacity(keepIsDisabled ? 0.48 : 1)
                }
            }
            .accessibilityElement(children: .contain)
            .disabled(controlSubmission.isBusy)
        }
    }

    private var navigationStrip: some View {
        HStack(spacing: 18) {
            Spacer(minLength: 0)

            Button { onNavigate(-1) } label: {
                Image(systemName: "chevron.left")
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.bookPress())
            .foregroundStyle(LeafInk.gold)
            .disabled(!canGoBackward)
            .opacity(canGoBackward ? 1 : 0.24)
            .accessibilityLabel("Previous leaf")

            // The ribbon used to have its only door here: an unlabelled glyph
            // between the chevrons, on a feature whose whole point is a piece
            // of cloth you can see. The cloth is the control now. This kept the
            // leaf's turning strip about turning.

            Button { onNavigate(1) } label: {
                Image(systemName: "chevron.right")
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.bookPress())
            .foregroundStyle(LeafInk.gold)
            .disabled(!canGoForward)
            .opacity(canGoForward ? 1 : 0.24)
            .accessibilityLabel("Next leaf")

            Spacer(minLength: 0)
        }
        .frame(height: 44)
    }

    private func keepWithSinkingInk() {
        if leaf.interactionKind == .pageControls {
            guard !keepIsDisabled else { return }
            controlSubmission.keep?()
            return
        }
        guard !isBusy, !isAlreadyKept, !responseDraft.isRecordingVoice,
              !responseDraft.isAbsorbingInk else { return }
        let input = preparedResponse
        let draft = responseDraft
        let media = draft.extraMedia + FolioLeafInk.keptMedia(draft.leafInk, sourceID: leaf.surface.sourceID)
        guard !requiresReaderResponse || !input.isEmpty || !media.isEmpty else { return }
        let hasReaderInk = !input.isEmpty || !draft.leafInk.isEmpty
        guard hasReaderInk,
              leaf.interactionKind == .response || !draft.leafInk.isEmpty else {
            _ = onKeep(input, media)
            return
        }
        guard interactionStore.beginAbsorption(for: leaf.documentID) else { return }
        // The explicit Keep owns this operation, even if a curl removes its
        // view during the animation. Drafts are not erased or rewritten.
        let keep = onKeep
        let store = interactionStore
        let documentID = leaf.documentID
        let duration = reduceMotion || voiceOver ? 0 : BookInkTiming.absorptionDuration
        Task { @MainActor in
            if duration > 0 { try? await Task.sleep(for: .seconds(duration)) }
            let disposition = keep(input, media)
            store.finishInkKeep(for: documentID)
            if disposition != .saving { store.restoreInk(for: documentID) }
        }
    }

    private var keepIsDisabled: Bool {
        if leaf.surface.leafRequiresUnfoldingToKeep { return true }
        if leaf.interactionKind == .pageControls {
            return isAlreadyKept || isBusy || controlSubmission.isBusy || !controlSubmission.canKeep
        }
        return isAlreadyKept || isBusy || responseDraft.isRecordingVoice
            || (requiresReaderResponse && preparedResponse.isEmpty && responseDraft.extraMedia.isEmpty && responseDraft.leafInk.isEmpty)
    }

    private var trashRotation: Double {
        guard !reduceMotion else { return 0 }
        switch trashPhase {
        case .resting: return 0
        case .tearingLoose: return isEphemera ? -0.8 : 2.2
        case .thrownAway: return isEphemera ? -2.4 : 17
        }
    }

    private var trashOffset: CGSize {
        guard !reduceMotion else { return .zero }
        switch trashPhase {
        case .resting:
            return .zero
        case .tearingLoose:
            return isEphemera
                ? CGSize(width: -10, height: 7)
                : CGSize(width: 24, height: 3)
        case .thrownAway:
            return isEphemera
                ? CGSize(width: -42, height: leaf.pageSize.height * 0.18)
                : CGSize(width: leaf.pageSize.width * 0.92, height: 118)
        }
    }

    private var trashScale: CGFloat {
        guard !reduceMotion else { return 1 }
        switch trashPhase {
        case .resting: return 1
        case .tearingLoose: return isEphemera ? 0.97 : 0.985
        case .thrownAway: return isEphemera ? 0.82 : 0.76
        }
    }

    private var trashOpacity: Double {
        switch trashPhase {
        case .resting, .tearingLoose: return 1
        case .thrownAway: return 0
        }
    }

    @MainActor
    private func trashLeaf() {
        guard trashPhase == .resting, !isRetiring,
              !responseDraft.isAbsorbingInk else { return }
        BookFeedback.play(.tap)

        if reduceMotion {
            withAnimation(.easeOut(duration: 0.16)) {
                trashPhase = .thrownAway
            }
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(0.18))
                guard trashPhase == .thrownAway else { return }
                onDismiss()
            }
            return
        }

        withAnimation(.snappy(duration: 0.22, extraBounce: 0.08)) {
            trashPhase = .tearingLoose
        }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.22))
            guard trashPhase == .tearingLoose else { return }
            withAnimation(.easeIn(duration: 0.46)) {
                trashPhase = .thrownAway
            }
            try? await Task.sleep(for: .seconds(0.42))
            guard trashPhase == .thrownAway else { return }
            onDismiss()
        }
    }

    private var retirementVeil: some View {
        ZStack {
            Rectangle()
                .fill(BookPalette.paper.opacity(0.90))
                .blendMode(.normal)
            VStack(spacing: 9) {
                Image(systemName: "bookmark.fill")
                    .font(.title2)
                Text(isEphemera ? "Letting the scrap slip deeper…" : "Tucking this Page away…")
                    .font(.system(.callout, design: .serif, weight: .semibold))
            }
            .foregroundStyle(visualStyle.accent)
        }
        .transition(.opacity)
        .accessibilityElement(children: .combine)
    }

    private func synchronizeArrival() {
        guard leaf.isFirstDocumentLeaf, animatesArrival, !reduceMotion else {
            hasArrived = true
            return
        }
        hasArrived = false
        DispatchQueue.main.async {
            withAnimation(BookMotion.deal(reduceMotion: false)) {
                hasArrived = true
            }
        }
    }
}

private struct FolioComposedLeafHeader: View {
    let label: String
    let symbolName: String
    let composition: FolioLeafComposition
    let accent: Color
    let leafNumber: Int

    var body: some View {
        Group {
            switch composition.titleDevice {
            case .heraldic:
                VStack(spacing: 3) {
                    ZStack {
                        FolioHeaderRays(seed: composition.seed, tint: accent)
                            .frame(width: 48, height: 23)
                        Image(systemName: symbolName)
                            .font(.system(size: 13, weight: .semibold))
                    }
                    HStack(spacing: 7) {
                        rule
                        Image(systemName: "sparkle")
                            .font(.system(size: 7, weight: .bold))
                        headerLabel
                        Image(systemName: "sparkle")
                            .font(.system(size: 7, weight: .bold))
                        rule
                    }
                }
            case .specimenLabel:
                HStack(spacing: 7) {
                    Image(systemName: symbolName)
                        .font(.system(size: 11, weight: .bold))
                    headerLabel
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(accent.opacity(0.075), in: RoundedRectangle(cornerRadius: 3, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .stroke(accent.opacity(0.36), style: StrokeStyle(lineWidth: 0.8, dash: [3, 2]))
                }
                .frame(maxWidth: .infinity, alignment: composition.textFlow == .offset ? .leading : .center)
                .padding(.horizontal, 24)
            case .letterhead:
                VStack(spacing: 5) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        headerLabel
                        Spacer(minLength: 8)
                        Image(systemName: symbolName)
                            .font(.system(size: 13, weight: .regular))
                            .padding(5)
                            .overlay(Circle().stroke(accent.opacity(0.38), lineWidth: 0.8))
                    }
                    HStack(spacing: 3) {
                        Rectangle().frame(height: 1)
                        Rectangle().frame(width: 18, height: 2)
                    }
                    .opacity(0.30)
                }
            case .cabinetPlate:
                HStack(spacing: 8) {
                    Image(systemName: symbolName)
                        .font(.system(size: 11, weight: .semibold))
                    headerLabel
                    Text(String(format: "%02d", leafNumber))
                        .font(.system(size: 8, weight: .medium, design: .monospaced))
                        .opacity(0.56)
                }
                .padding(.horizontal, 13)
                .padding(.vertical, 7)
                .overlay {
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .stroke(accent.opacity(0.42), lineWidth: 1)
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .stroke(accent.opacity(0.14), lineWidth: 1)
                        .padding(3)
                }
            case .constellation:
                ZStack {
                    FolioHeaderConstellation(seed: composition.seed, tint: accent)
                    HStack(spacing: 8) {
                        Image(systemName: symbolName)
                            .font(.system(size: 13, weight: .semibold))
                            .padding(6)
                            .background(BookPalette.page.opacity(0.58), in: Circle())
                        headerLabel
                    }
                }
            case .illuminatedInitial:
                HStack(spacing: 9) {
                    Image(systemName: symbolName)
                        .font(.system(size: 14, weight: .semibold))
                        .frame(width: 30, height: 30)
                        .background(accent.opacity(0.10), in: Circle())
                        .overlay(Circle().stroke(accent.opacity(0.34), lineWidth: 1))
                    headerLabel
                    rule
                }
            case .quietRule:
                HStack(spacing: 9) {
                    rule
                    headerLabel
                    rule
                }
            case .chapterMark:
                VStack(spacing: 3) {
                    headerLabel
                    HStack(spacing: 5) {
                        Rectangle().frame(width: 44, height: 0.7)
                        Image(systemName: symbolName)
                            .font(.system(size: 8, weight: .semibold))
                        Rectangle().frame(width: 44, height: 0.7)
                    }
                    .opacity(0.36)
                }
            case .continuation:
                HStack(spacing: 7) {
                    Image(systemName: symbolName)
                        .font(.system(size: 9, weight: .semibold))
                    Text(label.uppercased())
                        .lineLimit(1)
                    // The tail-outer folio number already carries this leaf's
                    // position, and carries it as "3/3" — both halves. Printing
                    // "LEAF 3" here as well gave one leaf three position labels
                    // in three corners. This device's real news is that the Page
                    // is still going, so say that instead.
                    Text("• CONTINUED")
                        .opacity(0.58)
                    rule
                }
                .font(.system(size: 8.5, weight: .bold, design: .serif))
                .tracking(0.8)
            }
        }
        .foregroundStyle(accent.opacity(0.90))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label), leaf \(leafNumber)")
    }

    private var headerLabel: some View {
        Text(label.uppercased())
            .font(.system(size: 10, weight: .black, design: composition.typeface == .archival ? .monospaced : .serif))
            .tracking(composition.typeface == .archival ? 1.2 : 1.5)
            .lineLimit(1)
            .minimumScaleFactor(0.68)
    }

    private var rule: some View {
        Rectangle()
            .fill(accent.opacity(0.34))
            .frame(maxWidth: .infinity)
            .frame(height: 0.8)
    }
}

private struct FolioHeaderRays: View {
    let seed: Int
    let tint: Color

    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height * 0.72)
            for index in 0..<7 {
                let angle = CGFloat(-0.86 + Double(index) * 0.286) + (unit(index) - 0.5) * 0.04
                let inner: CGFloat = 10
                let outer: CGFloat = 17 + unit(index + 20) * 4
                var ray = Path()
                let cosine = CGFloat(cos(Double(angle)))
                let sine = CGFloat(sin(Double(angle)))
                ray.move(to: CGPoint(x: center.x + cosine * inner, y: center.y + sine * inner))
                ray.addLine(to: CGPoint(x: center.x + cosine * outer, y: center.y + sine * outer))
                context.stroke(ray, with: .color(tint.opacity(0.62)), lineWidth: 0.8)
            }
        }
        .accessibilityHidden(true)
    }

    private func unit(_ salt: Int) -> CGFloat {
        let raw = UInt(bitPattern: (seed &+ salt &* 2_977).stableScramble) % 10_000
        return CGFloat(raw) / 9_999
    }
}

private struct FolioHeaderConstellation: View {
    let seed: Int
    let tint: Color

    var body: some View {
        Canvas { context, size in
            var points: [CGPoint] = []
            for index in 0..<6 {
                points.append(CGPoint(
                    x: 12 + unit(index) * max(1, size.width - 24),
                    y: 5 + unit(index + 20) * max(1, size.height - 10)
                ))
            }
            var thread = Path()
            if let first = points.first { thread.move(to: first) }
            points.dropFirst().forEach { thread.addLine(to: $0) }
            context.stroke(thread, with: .color(tint.opacity(0.12)), lineWidth: 0.7)
            for (index, point) in points.enumerated() {
                let radius: CGFloat = index.isMultiple(of: 3) ? 1.6 : 1
                context.fill(
                    Path(ellipseIn: CGRect(x: point.x - radius, y: point.y - radius, width: radius * 2, height: radius * 2)),
                    with: .color(tint.opacity(0.40))
                )
            }
        }
        .accessibilityHidden(true)
    }

    private func unit(_ salt: Int) -> CGFloat {
        let raw = UInt(bitPattern: (seed &+ salt &* 3_571).stableScramble) % 10_000
        return CGFloat(raw) / 9_999
    }
}

private struct FolioComposedTitleText: View {
    let text: String
    let pointSize: CGFloat
    let composition: FolioLeafComposition
    let accent: Color
    let width: CGFloat
    let measuredHeight: CGFloat
    let alignment: FolioParagraphAlignment

    var body: some View {
        FolioWrappedText(
            text: text,
            role: .title,
            pointSize: pointSize,
            composition: composition,
            color: composition.titleUsesAccent ? accent : BookPalette.ink,
            width: width,
            measuredHeight: measuredHeight,
            alignment: alignment
        )
            .frame(
                width: width,
                height: measuredHeight,
                alignment: alignment.frameAlignment
            )
            .overlay(alignment: composition.titleDevice == .letterhead ? .bottomLeading : .bottom) {
                if composition.titleDevice == .letterhead {
                    Rectangle()
                        .fill(accent.opacity(0.30))
                        .frame(width: 86, height: 0.8)
                        .offset(y: 5)
                }
            }
    }
}

/// UILabel's default horizontal compression resistance lets a long literary
/// line keep its single-line intrinsic width even when SwiftUI proposes the
/// narrower paper measure. This subclass makes the folio width intrinsic: the
/// label may grow downward, never sideways behind the fore-edge.
final class FolioWrappingLabel: UILabel {
    var revealsInk = false
    var inkArrival: Date?
    var inkSeed = ""
    private var inkSignature = ""
    private let pigment = BookLabelPigment()
    private var drawsLiveInk = true

    override func drawText(in rect: CGRect) {
        if drawsLiveInk { super.drawText(in: rect) }
    }

    private func drawUnfiltered(in rect: CGRect) { super.drawText(in: rect) }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        pigment.remove()
        inkSignature = ""
        if window == nil { LooseWordPerch.shared.withdraw(from: self) }
        setNeedsLayout()
    }

    // MARK: The reader's words, touchable

    /// Set on labels that carry the reader's own hand. Nil leaves the label
    /// as it always was: ink, not a control.
    var wordContext: FolioWordContext? {
        didSet {
            let touchable = wordContext != nil
            guard touchable != isUserInteractionEnabled || (touchable && wordTap.view == nil) else { return }
            isUserInteractionEnabled = touchable
            if touchable, wordTap.view == nil { addGestureRecognizer(wordTap) }
            wordTap.isEnabled = touchable
        }
    }
    /// Today's loose word in this block, if it has one.
    var loose: LooseWords.Pick?
    var looseIsCaught = false
    /// The loose word's ink, so a chase can lift it off the line and put it back.
    var looseInk: UIColor = .black

    private lazy var wordTap = UITapGestureRecognizer(target: self, action: #selector(tappedWord(_:)))
    private var chasing = false
    private var wordRanges: [NSRange] = []
    private var wordRangesSource = ""
    private var perchSignature = ""

    private struct TouchedWord {
        let range: NSRange
        let rect: CGRect
        let word: String
    }

    /// Only a real word of theirs starts a tap. Anywhere else the touch belongs
    /// to the leaf and the pager, exactly as before.
    override func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
        guard recognizer === wordTap else { return super.gestureRecognizerShouldBegin(recognizer) }
        return wordContext != nil && !chasing && touchedWord(at: recognizer.location(in: self)) != nil
    }

    /// A TextKit copy of the label's own layout. UILabel centres its text in
    /// any spare height, so the offset is returned with it. The storage is
    /// returned too: it owns the layout manager.
    private func textLayout() -> (NSTextStorage, NSLayoutManager, NSTextContainer, CGFloat)? {
        guard let text = attributedText, text.length > 0, bounds.width > 1 else { return nil }
        let storage = NSTextStorage(attributedString: text)
        let manager = NSLayoutManager()
        let container = NSTextContainer(size: CGSize(width: bounds.width, height: .greatestFiniteMagnitude))
        container.lineFragmentPadding = 0
        container.lineBreakMode = lineBreakMode
        manager.addTextContainer(container)
        storage.addLayoutManager(manager)
        manager.ensureLayout(for: container)
        let used = manager.usedRect(for: container)
        return (storage, manager, container, max(0, (bounds.height - used.height) / 2))
    }

    private func rect(for range: NSRange) -> CGRect? {
        guard let (storage, manager, container, dy) = textLayout(), NSMaxRange(range) <= storage.length else { return nil }
        let glyphs = manager.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
        return manager.boundingRect(forGlyphRange: glyphs, in: container).offsetBy(dx: 0, dy: dy)
    }

    private func touchedWord(at point: CGPoint) -> TouchedWord? {
        guard let (storage, manager, container, dy) = textLayout() else { return nil }
        let local = CGPoint(x: point.x, y: point.y - dy)
        guard manager.usedRect(for: container).insetBy(dx: -8, dy: -8).contains(local) else { return nil }
        let string = storage.string as NSString
        if wordRangesSource != storage.string {
            wordRangesSource = storage.string
            var ranges: [NSRange] = []
            string.enumerateSubstrings(in: NSRange(location: 0, length: string.length), options: [.byWords, .substringNotRequired]) { _, range, _, _ in
                ranges.append(range)
            }
            wordRanges = ranges
        }
        let glyph = manager.glyphIndex(for: local, in: container)
        let character = manager.characterIndexForGlyph(at: glyph)
        guard let range = wordRanges.first(where: { NSLocationInRange(character, $0) }) else { return nil }
        let glyphs = manager.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
        let box = manager.boundingRect(forGlyphRange: glyphs, in: container).offsetBy(dx: 0, dy: dy)
        guard box.insetBy(dx: -8, dy: -6).contains(point) else { return nil }
        let word = string.substring(with: range)
        guard WordsOfYours.key(word) != nil else { return nil }
        return TouchedWord(range: range, rect: box, word: word)
    }

    @objc private func tappedWord(_ recognizer: UITapGestureRecognizer) {
        guard let context = wordContext, !chasing, let hit = touchedWord(at: recognizer.location(in: self)) else { return }
        if let loose, !looseIsCaught, NSIntersectionRange(loose.range, hit.range).length > 0 {
            startChase(hit, context: context)
            return
        }
        BookFeedback.play(.select)
        WordCardPresenter.present(word: hit.word, from: self, rect: hit.rect, context: context, justCaught: false)
    }

    private func setInk(of range: NSRange, _ ink: UIColor) {
        guard let current = attributedText, NSMaxRange(range) <= current.length else { return }
        let inked = NSMutableAttributedString(attributedString: current)
        inked.addAttribute(.foregroundColor, value: ink, range: range)
        attributedText = inked
    }

    private func startChase(_ hit: TouchedWord, context: FolioWordContext) {
        let dayID = BookDay.id(for: Date())
        guard let window, !UIAccessibility.isReduceMotionEnabled, !UIAccessibility.isVoiceOverRunning,
              let current = attributedText else {
            caught(hit, context: context, dayID: dayID)
            return
        }
        chasing = true
        LooseWordPerch.shared.withdraw(from: self)
        let runner = UILabel()
        runner.attributedText = current.attributedSubstring(from: hit.range)
        runner.sizeToFit()
        let home = convert(hit.rect, to: window)
        let start = CGRect(x: home.midX - runner.bounds.width / 2, y: home.midY - runner.bounds.height / 2,
                           width: runner.bounds.width, height: runner.bounds.height)
        let arena = nearestViewController?.view.map { $0.convert($0.bounds, to: window) } ?? window.bounds
        let glint = current.attribute(.foregroundColor, at: hit.range.location, effectiveRange: nil) as? UIColor ?? looseInk
        setInk(of: hit.range, .clear)
        let chase = LooseWordChaseView(bounds: window.bounds, word: runner, home: start)
        window.addSubview(chase)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        chase.run(across: arena, seed: "\(dayID)|\(context.leafKey)|\(hit.word)".stableHash, caught: { [weak self] _ in
            self?.caught(hit, context: context, dayID: dayID)
        }, escaped: { [weak self] in
            guard let self else { return }
            self.chasing = false
            self.setInk(of: hit.range, glint)
            self.perchSignature = ""
            self.setNeedsLayout()
        })
    }

    private func caught(_ hit: TouchedWord, context: FolioWordContext, dayID: String) {
        chasing = false
        looseIsCaught = true
        CaughtWords.shared.record(hit.word, leafKey: context.leafKey, dayID: dayID)
        LooseWordPerch.shared.withdraw(from: self)
        // It's pressed into the dictionary now; the line keeps only its print.
        setInk(of: hit.range, looseInk.withAlphaComponent(0.32))
        WordCardPresenter.present(word: hit.word, from: self, rect: hit.rect, context: context, justCaught: true)
    }

    /// Tell the Pixie where today's loose word sits, so she can land on it.
    private func offerLoosePerch() {
        guard let loose, !looseIsCaught, !chasing, wordContext != nil, let window else {
            perchSignature = ""
            LooseWordPerch.shared.withdraw(from: self)
            return
        }
        let origin = convert(CGPoint.zero, to: window)
        let signature = "\(loose.range)|\(bounds.size)|\(origin)"
        guard signature != perchSignature, let rect = rect(for: loose.range) else { return }
        perchSignature = signature
        LooseWordPerch.shared.offer(convert(rect, to: window), from: self)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        offerLoosePerch()
        guard revealsInk else {
            pigment.remove()
            drawsLiveInk = true
            layer.mask = nil
            inkSignature = ""
            setNeedsDisplay()
            return
        }
        let signature = "\(inkSeed)|\(inkArrival?.timeIntervalSince1970 ?? 0)|\(bounds.size)|\(attributedText?.hash ?? 0)"
        guard signature != inkSignature else { return }
        inkSignature = signature
        pigment.remove()
        layer.mask = nil
        guard let inkArrival else {
            drawsLiveInk = false // Prepared neighbour: blank ink, present paper.
            setNeedsDisplay()
            return
        }
        drawsLiveInk = true
        if window != nil {
            let installed = pigment.install(on: self, arrival: inkArrival, seed: inkSeed,
                                            draw: { [weak self] rect in self?.drawUnfiltered(in: rect) },
                                            finish: { [weak self] in
                guard let self, self.inkSignature == signature else { return }
                self.drawsLiveInk = true
                self.setNeedsDisplay()
            })
            drawsLiveInk = !installed
        }
        setNeedsDisplay()
    }

    var folioWidth: CGFloat = 1 {
        didSet {
            guard abs(folioWidth - oldValue) > 0.25 else { return }
            preferredMaxLayoutWidth = folioWidth
            invalidateIntrinsicContentSize()
        }
    }

    override var intrinsicContentSize: CGSize {
        measuredSize()
    }

    override func sizeThatFits(_ size: CGSize) -> CGSize {
        measuredSize()
    }

    private func measuredSize() -> CGSize {
        let width = max(1, folioWidth)
        let measured = super.sizeThatFits(
            CGSize(width: width, height: .greatestFiniteMagnitude)
        )
        return CGSize(width: width, height: ceil(measured.height))
    }
}

/// A paper-sized TextKit line box. `UIPageViewController` briefly makes its
/// transition canvas wider than the visible Book; SwiftUI Text can preserve
/// that ideal width and then be clipped when the curl settles. UILabel wraps
/// directly inside the stored folio measure, which is also what semantic
/// pagination used, so a glyph cannot fall behind either edge.
private struct FolioWrappedText: UIViewRepresentable {
    @Environment(\.bookLeafInkArrival) private var inkArrival
    @Environment(\.bookLeafInkEnabled) private var inkEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.folioWordContext) private var wordContext
    let text: String
    let role: FolioInkRole
    let pointSize: CGFloat
    let composition: FolioLeafComposition
    let color: Color
    let width: CGFloat
    let measuredHeight: CGFloat
    let alignment: FolioParagraphAlignment
    var accent: Color = BookPalette.lampGold
    var isOpeningFragment: Bool = false

    /// Retain only this label's last typography inputs. Arrival and width are
    /// handled separately, so revealing existing ink need not typeset it again.
    struct TextConfiguration: Equatable {
        let text: String
        let role: FolioInkRole
        let pointSize: CGFloat
        let composition: FolioLeafComposition
        let color: Color
        let alignment: FolioParagraphAlignment
        let accent: Color
        let isOpeningFragment: Bool
        let loose: LooseWords.Pick?
        let looseCaught: Bool
        let colorScheme: ColorScheme
        let contrast: ColorSchemeContrast
        let legibilityWeight: LegibilityWeight?
    }

    final class Coordinator {
        var configuration: TextConfiguration?
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    /// The word that gets the accent ink, or nil when this block should stay in
    /// one colour.
    ///
    /// The landing word of the opening sentence, because that is the one the
    /// sentence was built to arrive at — "something ordinary pretending to be
    /// *treasure*". Deterministic, so a leaf does not recolour itself between
    /// draws, and deliberately fussy about what it will accent: an article or a
    /// preposition in colour reads as a rendering fault rather than emphasis.
    private var accentRange: NSRange? {
        guard isOpeningFragment,
              role == .body,
              composition.accentsOpeningPhrase else { return nil }

        // The first sentence only. A short Page is usually one or two.
        let terminators = CharacterSet(charactersIn: ".!?")
        let firstSentenceEnd = text.rangeOfCharacter(from: terminators)
        let sentence = firstSentenceEnd.map { String(text[text.startIndex..<$0.lowerBound]) } ?? text

        let words = sentence
            .split(whereSeparator: { $0.isWhitespace })
            .map { $0.trimmingCharacters(in: .punctuationCharacters) }
        guard let landing = words.last(where: { word in
            word.count >= 5
                && word.allSatisfy(\.isLetter)
                && !Self.tooOrdinaryToAccent.contains(word.lowercased())
        }) else { return nil }

        // Match the last occurrence inside the first sentence, so a word that
        // also appears early is coloured where it lands, not where it started.
        guard let found = sentence.range(of: landing, options: .backwards) else { return nil }
        return NSRange(found, in: text)
    }

    /// Words that carry no weight even when they end a sentence.
    private static let tooOrdinaryToAccent: Set<String> = [
        "there", "these", "those", "their", "about", "which", "would", "could",
        "should", "again", "still", "where", "while", "after", "before", "being",
        "other", "another", "anything", "something", "everything", "nothing"
    ]

    func makeUIView(context: Context) -> FolioWrappingLabel {
        let label = FolioWrappingLabel()
        label.numberOfLines = 0
        label.lineBreakMode = .byWordWrapping
        label.backgroundColor = .clear
        label.adjustsFontForContentSizeCategory = false
        label.isAccessibilityElement = false
        label.setContentCompressionResistancePriority(.required, for: .vertical)
        label.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        label.setContentHuggingPriority(.defaultLow, for: .horizontal)
        return label
    }

    func updateUIView(_ label: FolioWrappingLabel, context: Context) {
        // Only the reader's own hand is touchable, and only on a leaf that
        // said where it is.
        let words = role.isReaders ? wordContext : nil
        let dayID = words == nil ? "" : BookDay.id(for: Date())
        var loose = words.flatMap { LooseWords.pick(in: text, leafKey: $0.leafKey, dayID: dayID) }
        #if DEBUG
        // `--smoke-loose-word`: let one loose today wherever there's a word to loose.
        if loose == nil, let words, ProcessInfo.processInfo.arguments.contains("--smoke-loose-word") {
            loose = (0..<80).lazy.compactMap { LooseWords.pick(in: text, leafKey: words.leafKey, dayID: "smoke-\($0)") }.first
        }
        #endif
        let looseCaught = words.map { loose != nil && CaughtWords.shared.isCaught(on: $0.leafKey, dayID: dayID) } ?? false
        label.wordContext = words
        let configuration = TextConfiguration(
            text: text, role: role, pointSize: pointSize, composition: composition,
            color: color, alignment: alignment, accent: accent, isOpeningFragment: isOpeningFragment,
            loose: loose, looseCaught: looseCaught,
            colorScheme: context.environment.colorScheme,
            contrast: context.environment.colorSchemeContrast,
            legibilityWeight: context.environment.legibilityWeight
        )
        let textChanged = context.coordinator.configuration != configuration
        if textChanged {
            let paragraph = NSMutableParagraphStyle()
            paragraph.lineSpacing = composition.lineSpacing(for: role)
            paragraph.alignment = alignment.nsTextAlignment
            paragraph.lineBreakMode = .byWordWrapping

            var attributes: [NSAttributedString.Key: Any] = [
                .font: role.uiFont(pointSize: pointSize, composition: composition),
                .foregroundColor: UIColor(color),
                .paragraphStyle: paragraph,
                .kern: composition.tracking(for: role)
            ]
            if role == .underlined {
                attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue
                attributes[.underlineColor] = UIColor(color)
            } else if role == .readerUnderlined {
                // Their words, the Book's pen: the rule is in the Book's accent.
                attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue
                attributes[.underlineColor] = UIColor(accent)
            }

            let inked = NSMutableAttributedString(string: text, attributes: attributes)
            if let accentRange, accentRange.location != NSNotFound,
               accentRange.location + accentRange.length <= inked.length {
                inked.addAttribute(.foregroundColor, value: UIColor(accent), range: accentRange)
            }
            // Today's loose word glints gold among the reader's ink; once it's
            // been caught only a faint print of it stays on the line.
            label.looseInk = UIColor(color)
            if let loose, NSMaxRange(loose.range) <= inked.length {
                let ink = looseCaught ? UIColor(color).withAlphaComponent(0.32) : UIColor(BookPalette.gold)
                inked.addAttribute(.foregroundColor, value: ink, range: loose.range)
            }
            label.loose = loose
            label.looseIsCaught = looseCaught
            label.attributedText = inked
            label.inkSeed = "\(composition.seed)|\(text)"
            context.coordinator.configuration = configuration
        }

        let widthChanged = label.folioWidth != width || label.preferredMaxLayoutWidth != width
        if widthChanged {
            label.folioWidth = width
            label.preferredMaxLayoutWidth = width
        }
        let revealsInk = inkEnabled && !reduceMotion && !voiceOver
        let phaseChanged = label.revealsInk != revealsInk || label.inkArrival != inkArrival
        if phaseChanged {
            label.revealsInk = revealsInk
            label.inkArrival = inkArrival
        }
        if textChanged || widthChanged { label.invalidateIntrinsicContentSize() }
        if textChanged || widthChanged || phaseChanged { label.setNeedsLayout() }
    }

    func sizeThatFits(
        _ proposal: ProposedViewSize,
        uiView: FolioWrappingLabel,
        context: Context
    ) -> CGSize? {
        CGSize(width: width, height: max(1, measuredHeight))
    }
}

/// A compact answer field on fixed paper. Additional input tools live in the
/// unfolded Page; the leaf never mounts their drawers or scrolling panels.
private struct FolioResponseLeafPanel: View {
    let surface: SurfacePage
    let accent: Color
    @Binding var draft: FolioResponseDraft
    var compact = false

    var body: some View {
        LivingTextEditor(
            title: "Your answer",
            placeholder: surface.payload.metadata["placeholder"]?.nonEmpty ?? surface.type.marginAsk.placeholder,
            text: $draft.text,
            minHeight: compact ? 80 : 104,
            isOnLeaf: true,
            isAbsorbingInk: draft.isAbsorbingInk,
            inkAbsorptionStartedAt: draft.inkAbsorptionStartedAt,
            offersSentenceBuilder: false
        )
        .padding(.horizontal, compact ? 9 : 12)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .clipped()
        .disabled(draft.isAbsorbingInk)
        .accessibilityElement(children: .contain)
    }
}

/// A Story Page's fork is printed as a leaf of its own. These used to be
/// underlined sentences in the prose compositor: they looked tappable and did
/// nothing. The choices now occupy the same measured paper as response fields,
/// while `ContentView` still owns what choosing one actually changes.
private struct FolioStoryChoicesLeafPanel: View {
    let actions: [FolioLeafAction]
    let accent: Color
    let onAction: (FolioLeafAction.Kind) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Choose how the page turns")
                    .font(.system(size: 21, weight: .semibold, design: .serif))
                    .foregroundStyle(BookPalette.ink)
                Text("Touch one. The other two will sulk and shut.")
                    .font(.system(size: 13, design: .serif))
                    .foregroundStyle(BookPalette.ink.opacity(0.62))
            }

            ForEach(actions) { action in
                Button { onAction(action.kind) } label: {
                    HStack(alignment: .top, spacing: 11) {
                        Image(systemName: action.systemImage)
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundStyle(accent)
                            .frame(width: 24, height: 24)

                        VStack(alignment: .leading, spacing: 3) {
                            Text(action.title)
                                .font(.system(size: 15, weight: .bold, design: .serif))
                                .foregroundStyle(BookPalette.ink)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                            if let detail = action.detail?.nonEmpty {
                                Text(detail)
                                    .font(.system(size: 12.5, design: .serif))
                                    .foregroundStyle(BookPalette.ink.opacity(0.65))
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        Spacer(minLength: 4)
                        Image(systemName: action.isBusy ? "checkmark.seal.fill" : "chevron.right")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(accent.opacity(action.isBusy ? 0.86 : 0.58))
                            .padding(.top, 4)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(BookPalette.page.opacity(0.34))
                    .overlay(alignment: .bottom) {
                        Rectangle()
                            .fill(accent.opacity(action.isBusy ? 0.25 : 0.42))
                            .frame(height: 1)
                    }
                }
                .buttonStyle(.bookPress())
                .disabled(action.isBusy)
                .bookChoiceThread(selected: action.isBusy, identity: action.id)
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 20)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityElement(children: .contain)
    }
}

/// Generation previews finish with a deliberate request leaf. The large
/// action remains in the leaf footer; this field tells the truth about what
/// will happen before the reader wakes Gemma.
private struct FolioGenerationRequestLeaf: View {
    let surface: SurfacePage
    let accent: Color
    let isBusy: Bool
    var compact = false

    var body: some View {
        VStack(spacing: compact ? 8 : 18) {
            Spacer(minLength: compact ? 4 : 20)

            Image(systemName: isBusy ? "scribble.variable" : "pencil.and.scribble")
                .font(.system(size: compact ? 25 : 42, weight: .regular))
                .foregroundStyle(accent.opacity(0.82))
                .symbolEffect(.pulse, isActive: isBusy)

            Text(isBusy ? "The ink is moving." : "This Page wants another leaf.")
                .font(.system(size: compact ? 17 : 24, weight: .semibold, design: .serif))
                .multilineTextAlignment(.center)
                .foregroundStyle(BookPalette.ink)
                // Wraps rather than truncates: the body below is fixed-size too,
                // so without this the title was the one squeezed to "anot…".
                .fixedSize(horizontal: false, vertical: true)

            Text(isBusy
                ? "Gemma is writing privately on this device. The new leaf will slip in behind this one."
                : "Ask me to write it. When the ink dries, I’ll put the result directly behind the Page that called it.")
                .font(.system(size: compact ? 13 : 16, design: .serif))
                .lineSpacing(compact ? 2 : 4)
                .multilineTextAlignment(.center)
                .foregroundStyle(BookPalette.ink.opacity(0.70))
                .fixedSize(horizontal: false, vertical: true)

            if let privacy = surface.payload.metadata["privacy"]?.readerFacingPrivacyLabel {
                Label(privacy, systemImage: "lock.shield")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(accent)
            }

            Spacer(minLength: compact ? 4 : 20)
        }
        .padding(.horizontal, compact ? 12 : 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

/// The chat leaf: an invitation with three things to say. Tapping one opens
/// the conversation and sends it, so the leaf and the chat are one gesture
/// rather than a box here and a different box there.
private struct FolioConversationLeafPanel: View {
    let surface: SurfacePage
    let accent: Color
    var compact = false
    let onSay: (String) -> Void

    private var starters: [String] {
        let provided = surface.payload.metadata["bookInitiativeSuggestedPrompts"]?
            .components(separatedBy: "||")
            .compactMap(\.nonEmpty) ?? []
        return LetsChatSuggestions.starters(
            initiativePrompts: provided,
            seed: surface.id.stableHash
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 7 : 12) {
            Text("Talk to me.")
                .font(.system(size: compact ? 17 : 24, weight: .semibold, design: .serif))
                .foregroundStyle(BookPalette.ink)
                .fixedSize(horizontal: false, vertical: true)
            if !compact {
                Text("About anything. Tell me about your day, argue with me, or ask what I remember.")
                    .font(.system(size: 15, design: .serif))
                    .lineSpacing(3)
                    .foregroundStyle(BookPalette.ink.opacity(0.7))
                    .fixedSize(horizontal: false, vertical: true)
            }
            VStack(spacing: compact ? 5 : 8) {
                ForEach(starters.prefix(compact ? 2 : 3), id: \.self) { line in
                    Button { onSay(line) } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "text.bubble")
                                .font(.system(size: 12, weight: .semibold))
                            // A starter is a whole sentence; it wraps rather than ending in "…".
                            Text(line)
                                .font(.system(size: compact ? 12 : 14, weight: .semibold))
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, compact ? 6 : 9)
                        .foregroundStyle(accent)
                        .background(
                            BookPalette.page.opacity(0.4),
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                        )
                        .overlay {
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(accent.opacity(0.38), lineWidth: 1)
                        }
                    }
                    .buttonStyle(.bookPress())
                    .accessibilityHint("Opens the chat and says this")
                }
            }
        }
        .padding(.horizontal, compact ? 12 : 22)
        .padding(.vertical, compact ? 8 : 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

/// Quiet furniture that lets independent text fields feel typeset rather than
/// scattered. It never encloses every box; a rule, filing corner, or tiny
/// registration mark is enough to make the whitespace intentional.
private struct FolioRegionFurniture: View {
    let regions: [FolioTextRegion]
    let pattern: LeafRegionPatternID
    let tint: Color
    let seed: Int

    var body: some View {
        Canvas { context, _ in
            switch pattern {
            case .continuous:
                break

            case .heroPlate:
                if let filing = regions.first(where: { $0.kind == .provenance }) {
                    quietRule(in: &context, y: filing.frame.minY - 5, frame: filing.frame)
                    diamond(in: &context, at: CGPoint(x: filing.frame.midX, y: filing.frame.minY - 5))
                }

            case .staggeredField:
                if let lower = regions.first(where: { $0.kind == .secondary }) {
                    let direction: CGFloat = unit(17) < 0.5 ? 1 : -1
                    let startX = direction > 0 ? lower.frame.minX : lower.frame.maxX - 62
                    var rule = Path()
                    rule.move(to: CGPoint(x: startX, y: lower.frame.minY - 7))
                    rule.addLine(to: CGPoint(x: startX + 62, y: lower.frame.minY - 7))
                    context.stroke(rule, with: .color(tint.opacity(0.16)), lineWidth: 0.8)
                }

            case .sectionedCabinet:
                for region in regions where region.kind != .provenance {
                    let bracket = CGRect(
                        x: region.frame.minX - 4,
                        y: region.frame.minY - 4,
                        width: region.frame.width + 8,
                        height: region.frame.height + 8
                    )
                    context.stroke(
                        Path(roundedRect: bracket, cornerRadius: 2),
                        with: .color(tint.opacity(0.055)),
                        style: StrokeStyle(lineWidth: 0.7, dash: [4, 5])
                    )
                }

            case .letterWithPostscript:
                if let postscript = regions.first(where: { $0.kind == .secondary }) {
                    var rule = Path()
                    rule.move(to: CGPoint(x: postscript.frame.minX, y: postscript.frame.minY - 6))
                    rule.addLine(to: CGPoint(
                        x: postscript.frame.minX + postscript.frame.width * 0.72,
                        y: postscript.frame.minY - 6
                    ))
                    context.stroke(rule, with: .color(tint.opacity(0.13)), lineWidth: 0.75)
                }
            }
        }
    }

    private func quietRule(in context: inout GraphicsContext, y: CGFloat, frame: CGRect) {
        var rule = Path()
        rule.move(to: CGPoint(x: frame.minX, y: y))
        rule.addLine(to: CGPoint(x: frame.maxX, y: y))
        context.stroke(rule, with: .color(tint.opacity(0.13)), lineWidth: 0.7)
    }

    private func diamond(in context: inout GraphicsContext, at point: CGPoint) {
        let rect = CGRect(x: point.x - 2.5, y: point.y - 2.5, width: 5, height: 5)
        var mark = Path()
        mark.move(to: CGPoint(x: rect.midX, y: rect.minY))
        mark.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        mark.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        mark.addLine(to: CGPoint(x: rect.minX, y: rect.midY))
        mark.closeSubpath()
        context.stroke(mark, with: .color(tint.opacity(0.20)), lineWidth: 0.7)
    }

    private func unit(_ salt: Int) -> CGFloat {
        let raw = UInt(bitPattern: (seed &+ salt &* 3_919).stableScramble) % 10_000
        return CGFloat(raw) / 9_999
    }
}

private struct FolioDynamicRuling: View {
    let style: FolioRulingStyle
    let tint: Color
    let seed: Int

    var body: some View {
        Canvas { context, size in
            switch style {
            case .none:
                break
            case .field:
                stride(from: CGFloat(31), through: size.height, by: 27).forEach { y in
                    var line = Path()
                    line.move(to: CGPoint(x: 11, y: y))
                    line.addLine(to: CGPoint(x: size.width - 8, y: y + (unit(Int(y)) - 0.5) * 1.2))
                    context.stroke(line, with: .color(tint.opacity(0.065)), lineWidth: 0.65)
                }
                var margin = Path()
                margin.move(to: CGPoint(x: 43, y: 8))
                margin.addLine(to: CGPoint(x: 43, y: size.height - 8))
                context.stroke(margin, with: .color(BookPalette.rubricRed.opacity(0.07)), lineWidth: 0.8)
            case .ledger:
                stride(from: CGFloat(34), through: size.height, by: 31).forEach { y in
                    var line = Path()
                    line.move(to: CGPoint(x: 8, y: y))
                    line.addLine(to: CGPoint(x: size.width - 8, y: y))
                    context.stroke(line, with: .color(tint.opacity(0.055)), lineWidth: 0.6)
                }
                for fraction in [0.24, 0.78] {
                    var column = Path()
                    column.move(to: CGPoint(x: size.width * fraction, y: 8))
                    column.addLine(to: CGPoint(x: size.width * fraction, y: size.height - 8))
                    context.stroke(column, with: .color(tint.opacity(0.035)), lineWidth: 0.55)
                }
            case .correspondence:
                stride(from: CGFloat(46), through: size.height, by: 29).forEach { y in
                    var line = Path()
                    line.move(to: CGPoint(x: 18, y: y))
                    line.addLine(to: CGPoint(x: size.width - 14, y: y))
                    context.stroke(line, with: .color(tint.opacity(0.045)), lineWidth: 0.55)
                }
            case .constellation:
                var points: [CGPoint] = []
                for index in 0..<8 {
                    points.append(CGPoint(x: unit(index) * size.width, y: unit(index + 30) * size.height))
                }
                for (index, point) in points.enumerated() {
                    let radius: CGFloat = index.isMultiple(of: 4) ? 1.6 : 0.8
                    context.fill(Path(ellipseIn: CGRect(x: point.x, y: point.y, width: radius * 2, height: radius * 2)), with: .color(tint.opacity(0.10)))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func unit(_ salt: Int) -> CGFloat {
        let raw = UInt(bitPattern: (seed &+ salt &* 6_151).stableScramble) % 10_000
        return CGFloat(raw) / 9_999
    }
}

/// What the reader reaches after the last leaf of ink. The Book is not
/// pretending to be endless — it says plainly that it has come to the end of
/// what it set out, and offers somewhere deeper rather than a wall.
private struct FolioWornLeafShape: Shape {
    let seed: Int

    func path(in rect: CGRect) -> Path {
        let left = rect.minX + 0.8
        let right = rect.maxX - 0.8
        let top = rect.minY + 0.8
        let bottom = rect.maxY - 0.8
        let corner: CGFloat = 12
        var path = Path()

        path.move(to: CGPoint(x: left + corner + jitter(0, scale: 2.4), y: top + jitter(1, scale: 1.7)))
        path.addLine(to: CGPoint(x: rect.midX * 0.62, y: top + jitter(2, scale: 2.0)))
        path.addLine(to: CGPoint(x: rect.midX * 1.42, y: top + jitter(3, scale: 1.8)))
        path.addLine(to: CGPoint(x: right - corner, y: top + jitter(4, scale: 1.5)))
        path.addQuadCurve(
            to: CGPoint(x: right - jitter(5, scale: 1.8), y: top + corner),
            control: CGPoint(x: right, y: top)
        )
        path.addLine(to: CGPoint(x: right - jitter(6, scale: 2.2), y: rect.midY * 0.72))
        path.addLine(to: CGPoint(x: right - jitter(7, scale: 1.7), y: rect.midY * 1.34))
        path.addLine(to: CGPoint(x: right - jitter(8, scale: 2.1), y: bottom - corner))
        path.addQuadCurve(
            to: CGPoint(x: right - corner, y: bottom - jitter(9, scale: 1.8)),
            control: CGPoint(x: right, y: bottom)
        )
        path.addLine(to: CGPoint(x: rect.midX * 1.38, y: bottom - jitter(10, scale: 1.8)))
        path.addLine(to: CGPoint(x: rect.midX * 0.58, y: bottom - jitter(11, scale: 2.2)))
        path.addLine(to: CGPoint(x: left + corner, y: bottom - jitter(12, scale: 1.5)))
        path.addQuadCurve(
            to: CGPoint(x: left + jitter(13, scale: 1.5), y: bottom - corner),
            control: CGPoint(x: left, y: bottom)
        )
        path.addLine(to: CGPoint(x: left + jitter(14, scale: 1.5), y: rect.midY * 1.30))
        path.addLine(to: CGPoint(x: left + jitter(15, scale: 1.3), y: rect.midY * 0.68))
        path.addLine(to: CGPoint(x: left + jitter(16, scale: 1.8), y: top + corner))
        path.addQuadCurve(
            to: CGPoint(x: left + corner, y: top + jitter(17, scale: 1.4)),
            control: CGPoint(x: left, y: top)
        )
        path.closeSubpath()
        return path
    }

    private func jitter(_ salt: Int, scale: CGFloat) -> CGFloat {
        let raw = UInt(bitPattern: (seed &+ salt &* 3_571).stableScramble) % 10_000
        return CGFloat(raw) / 9_999 * scale
    }
}

private struct FolioLeafPatina: View {
    private enum MaterialAccident: Int, Hashable {
        case waterRing
        case inkSpatter
        case softCrease
    }

    let recipe: LeafDecorationRecipe
    let composition: FolioLeafComposition
    let inkUsedHeight: CGFloat
    let tint: Color

    var body: some View {
        Canvas { context, size in
            let wear = recipe.wearLevel

            let headEdge = Path(CGRect(x: 0, y: 0, width: size.width, height: 8 + unit(1) * 7))
            context.fill(headEdge, with: .color(BookPalette.parchmentEdge.opacity(wear * 0.13)))

            let foreEdge = Path(CGRect(x: size.width - 9 - unit(2) * 7, y: 0, width: 16, height: size.height))
            context.fill(foreEdge, with: .color(BookPalette.parchmentEdge.opacity(wear * 0.16)))

            if recipe.hasFoxing {
                for index in 0..<13 {
                    let radius = 0.8 + unit(20 + index) * 2.6
                    let edgeBias = index.isMultiple(of: 3)
                    let x = edgeBias
                        ? (unit(50 + index) < 0.5 ? unit(70 + index) * 26 : size.width - unit(70 + index) * 28)
                        : unit(70 + index) * size.width
                    let y = unit(100 + index) * size.height
                    let spot = Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2))
                    context.fill(spot, with: .color(Color.brown.opacity(0.035 + Double(unit(130 + index)) * 0.055)))
                }
            }

            if selectedAccidents.contains(.waterRing) {
                let diameter = min(size.width, size.height) * (0.20 + unit(170) * 0.09)
                let contentBottom = min(
                    size.height * 0.72,
                    35 + composition.headerHeight + composition.topInset + inkUsedHeight
                )
                let hasLowerRoom = size.height - contentBottom > diameter * 0.72 + 112
                let origin = CGPoint(
                    x: hasLowerRoom
                        ? size.width * (0.56 + unit(171) * 0.17)
                        : size.width - diameter * 0.27,
                    y: hasLowerRoom
                        ? min(size.height - 125, contentBottom + diameter * 0.38)
                        : size.height * (0.42 + unit(172) * 0.18)
                )
                let ringRect = CGRect(
                    x: origin.x - diameter / 2,
                    y: origin.y - diameter / 2,
                    width: diameter,
                    height: diameter * 0.84
                )
                context.stroke(
                    Path(ellipseIn: ringRect),
                    with: .color(Color.brown.opacity(0.075)),
                    lineWidth: 1.2
                )
                context.stroke(
                    Path(ellipseIn: ringRect.insetBy(dx: 4, dy: 3)),
                    with: .color(Color.brown.opacity(0.028)),
                    lineWidth: 3.5
                )
            }

            if selectedAccidents.contains(.inkSpatter) {
                let contentBottom = min(
                    size.height * 0.72,
                    35 + composition.headerHeight + composition.topInset + inkUsedHeight
                )
                let lowerY = min(size.height - 108, contentBottom + 42)
                let center = CGPoint(
                    x: size.width * (0.70 + unit(190) * 0.16),
                    y: lowerY > contentBottom + 24 ? lowerY : size.height * (0.52 + unit(191) * 0.16)
                )
                for index in 0..<8 {
                    let radius = 0.7 + unit(200 + index) * (index == 0 ? 4.5 : 1.8)
                    let x = center.x + (unit(220 + index) - 0.5) * 42
                    let y = center.y + (unit(240 + index) - 0.5) * 38
                    let drop = Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2.1, height: radius * 1.65))
                    context.fill(drop, with: .color(BookPalette.ink.opacity(index == 0 ? 0.15 : 0.10)))
                }
            }

            if selectedAccidents.contains(.softCrease) {
                var crease = Path()
                let startY = size.height * (0.28 + unit(270) * 0.43)
                crease.move(to: CGPoint(x: size.width * 0.10, y: startY))
                crease.addCurve(
                    to: CGPoint(x: size.width * 0.90, y: startY + (unit(271) - 0.5) * 18),
                    control1: CGPoint(x: size.width * 0.33, y: startY - 5),
                    control2: CGPoint(x: size.width * 0.66, y: startY + 7)
                )
                context.stroke(crease, with: .color(Color.brown.opacity(0.045)), lineWidth: 1)
                context.stroke(crease, with: .color(.white.opacity(0.045)), lineWidth: 0.45)
            }

            if recipe.hasWornCorner {
                let corner = Path(ellipseIn: CGRect(x: size.width - 34, y: size.height - 29, width: 42, height: 37))
                context.fill(corner, with: .color(tint.opacity(0.026)))
            }
        }
        .blendMode(.multiply)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func unit(_ salt: Int) -> CGFloat {
        let raw = UInt(bitPattern: (recipe.seed &+ salt &* 4_049).stableScramble) % 10_000
        return CGFloat(raw) / 9_999
    }

    /// Foxing and edge wear are the paper's baseline. Ordinary leaves take at
    /// most one foreground accident; the occasional richer composition may
    /// carry two. Nothing arrives wearing every story it owns at once.
    private var selectedAccidents: Set<MaterialAccident> {
        var candidates: [MaterialAccident] = []
        if recipe.hasWaterRing { candidates.append(.waterRing) }
        if recipe.hasInkSpatter { candidates.append(.inkSpatter) }
        if recipe.hasSoftCrease { candidates.append(.softCrease) }
        let limit = composition.decorationBudget >= 3 && unit(307) < 0.72 ? 2 : 1
        return Set(candidates.sorted { left, right in
            let leftRank = (recipe.seed &+ left.rawValue &* 7_919).stableScramble
            let rightRank = (recipe.seed &+ right.rawValue &* 7_919).stableScramble
            return leftRank < rightRank
        }.prefix(limit))
    }
}

/// The collision map shared by every foreground mark on a leaf. It derives
/// from the same stored paper dimensions and composition insets used by the
/// paginator, so the rail is real blank paper rather than a decorative layer
/// painted over prose.
private struct FolioLeafSpatialPlan {
    let safeBounds: CGRect
    let inkBounds: CGRect
    let inkRects: [CGRect]
    let preferredRail: CGRect
    let oppositeRail: CGRect
    let lowerField: CGRect
    let watermarkField: CGRect

    init(leaf: FolioLeaf, size: CGSize) {
        let composition = leaf.composition
        let footerTop = max(1, size.height - 136)
        let inkTop = FolioLeafMeasure.paperVerticalPadding
            + composition.headerHeight
            + 21
            + composition.topInset
        let inkFieldOriginY = FolioLeafMeasure.paperVerticalPadding
            + composition.headerHeight
            + 7
        var resolvedInkRects = leaf.fragments.map { fragment in
            CGRect(
                x: FolioLeafMeasure.paperPadding + fragment.placement.minX,
                y: inkFieldOriginY + fragment.placement.minY,
                width: fragment.placement.width,
                height: fragment.placement.height
            )
        }.filter { $0.width > 0 && $0.height > 0 }
        if let interaction = leaf.interactionPlacement {
            resolvedInkRects.append(CGRect(
                x: FolioLeafMeasure.paperPadding + interaction.minX,
                y: inkFieldOriginY + interaction.minY,
                width: interaction.width,
                height: interaction.height
            ))
        }
        inkRects = resolvedInkRects
        if let first = resolvedInkRects.first {
            inkBounds = resolvedInkRects.dropFirst().reduce(first) { partial, rect in
                partial.union(rect)
            }
        } else {
            let baseContentWidth = FolioLeafMeasure.typesettingWidth(pageWidth: size.width)
            inkBounds = CGRect(
                x: FolioLeafMeasure.paperPadding
                    + FolioLeafMeasure.inkPadding
                    + FolioLeafMeasure.typesettingSafetyInset
                    + composition.leadingInset,
                y: inkTop,
                width: composition.contentWidth(
                    for: .body,
                    baseContentWidth: baseContentWidth
                ),
                height: 0
            )
        }
        safeBounds = CGRect(
            x: 7,
            y: inkTop - 5,
            width: max(1, size.width - 14),
            height: max(1, footerTop - inkTop + 5)
        )

        let leadingRail = CGRect(
            x: safeBounds.minX,
            y: safeBounds.minY,
            width: max(0, inkBounds.minX - safeBounds.minX - 7),
            height: safeBounds.height
        )
        let trailingRail = CGRect(
            x: inkBounds.maxX + 7,
            y: safeBounds.minY,
            width: max(0, safeBounds.maxX - inkBounds.maxX - 7),
            height: safeBounds.height
        )
        switch composition.marginaliaSide {
        case .leading:
            preferredRail = leadingRail
            oppositeRail = trailingRail
        case .trailing:
            preferredRail = trailingRail
            oppositeRail = leadingRail
        case .none:
            if leadingRail.width >= trailingRail.width {
                preferredRail = leadingRail
                oppositeRail = trailingRail
            } else {
                preferredRail = trailingRail
                oppositeRail = leadingRail
            }
        }

        lowerField = Self.largestOpenField(
            between: inkTop + 34,
            and: footerTop - 5,
            avoiding: resolvedInkRects,
            pageWidth: size.width
        )
        watermarkField = CGRect(
            x: max(inkBounds.minX, size.width * 0.39),
            y: max(inkTop + 28, inkBounds.midY - 62),
            width: min(138, max(1, inkBounds.maxX - max(inkBounds.minX, size.width * 0.39))),
            height: min(138, max(1, footerTop - max(inkTop + 28, inkBounds.midY - 62)))
        )
    }

    /// Finds the largest vertical breath between typeset regions. Because the
    /// final acceptance test uses each exact ink rectangle, this can safely
    /// recover the intentional open field between a hero statement and its
    /// provenance line instead of treating their union as solid prose.
    private static func largestOpenField(
        between top: CGFloat,
        and bottom: CGFloat,
        avoiding rects: [CGRect],
        pageWidth: CGFloat
    ) -> CGRect {
        let insetX = FolioLeafMeasure.paperPadding + 8
        let width = max(0, pageWidth - insetX * 2)
        guard bottom > top else {
            return CGRect(x: insetX, y: top, width: width, height: 0)
        }

        let intervals = rects
            .map { (minY: max(top, $0.minY - 8), maxY: min(bottom, $0.maxY + 8)) }
            .filter { $0.maxY > top && $0.minY < bottom }
            .sorted { $0.minY < $1.minY }
        var gaps: [ClosedRange<CGFloat>] = []
        var cursor = top
        for interval in intervals {
            if interval.minY > cursor {
                gaps.append(cursor...interval.minY)
            }
            cursor = max(cursor, interval.maxY)
        }
        if cursor < bottom { gaps.append(cursor...bottom) }
        guard let largest = gaps.max(by: {
            ($0.upperBound - $0.lowerBound) < ($1.upperBound - $1.lowerBound)
        }) else {
            return CGRect(x: insetX, y: top, width: width, height: 0)
        }
        return CGRect(
            x: insetX,
            y: largest.lowerBound,
            width: width,
            height: max(0, largest.upperBound - largest.lowerBound)
        )
    }
}

private struct FolioMarginaliaAssetMark: View {
    let asset: IlluminationAsset
    let accent: Color
    let frame: CGRect
    let opacity: Double
    let rotation: Double
    var inkSeed = ""

    var body: some View {
        Group {
            if asset.leafTraits?.crop == .fill {
                BookMarginaliaImage(assetName: asset.assetName)
                    .scaledToFill()
            } else {
                BookMarginaliaImage(assetName: asset.assetName)
                    .scaledToFit()
            }
        }
        .frame(width: frame.width, height: frame.height)
        .bookInkEmergence(seed: inkSeed, style: .picture)
        .clipped()
        .colorMultiply(usesStrongTint ? accent : .white)
        .saturation(saturation)
        .opacity(renderedOpacity)
        .blendMode(blendMode)
        .rotationEffect(.degrees(rotation))
        .position(x: frame.midX, y: frame.midY)
    }

    private var usesStrongTint: Bool {
        asset.canTint && (asset.leafTraits?.tintStrength ?? 1) >= 0.5
    }

    private var opacityWeight: Double {
        min(1.18, max(0.72, asset.leafTraits?.visualWeight ?? 1))
    }

    private var renderedOpacity: Double {
        // `1` is semantic here: this mark stands on open paper and must not
        // become translucent again because an asset's visual weight is low.
        guard opacity < 0.999 else { return 1 }
        return min(1, opacity * opacityWeight)
    }

    private var saturation: Double {
        switch asset.leafTraits?.semanticRole {
        case .watercolor: return 0.94
        case .botanical, .portrait: return 0.82
        case .fieldNote, .scribble: return 0.64
        default: return 0.72
        }
    }

    private var blendMode: BlendMode {
        switch asset.leafTraits?.blend {
        case .normal: return .normal
        case .screen: return .screen
        case .overlay: return .overlay
        case .multiply, nil: return .multiply
        }
    }
}

/// An irregular little piece of paper, drawn once as part of the leaf.
private struct FolioInterleafScrapShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX + 4, y: rect.minY + 3))
        path.addLine(to: CGPoint(x: rect.maxX - 22, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + 21))
        path.addLine(to: CGPoint(x: rect.maxX - 2, y: rect.maxY - 4))
        path.addLine(to: CGPoint(x: rect.minX + 6, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - 9))
        path.closeSubpath()
        return path
    }
}

private struct FolioLeafMarginaliaMarks: View {
    private enum Content {
        case asset(IlluminationAsset)
        case handwriting(String)
        case discovery(IlluminationAsset?, String)
    }

    private struct Placement: Identifiable {
        var id: String
        var content: Content
        var frame: CGRect
        var opacity: Double
        var rotation: Double
    }

    let leaf: FolioLeaf
    let accent: Color
    let handwrittenNote: String?
    @ObservedObject var interactionStore: FolioInteractionStore
    let isVisible: Bool
    let onInspectArtifact: (FolioInspectableArtifact) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { proxy in
            let resolved = placements(in: proxy.size)
            ZStack {
                ForEach(resolved) { placement in
                    switch placement.content {
                    case .asset(let asset):
                        FolioMarginaliaAssetMark(
                            asset: asset,
                            accent: accent,
                            frame: placement.frame,
                            opacity: placement.opacity,
                            rotation: placement.rotation,
                            inkSeed: "\(leaf.id)|\(placement.id)"
                        )
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)

                        // Every mark on the paper opens full screen. A crumb
                        // keeps a hit area close to its own size, and it is
                        // drawn after the larger marks, so it takes only the
                        // taps that land on it and the hero keeps the rest.
                        inspectionButton(
                            artifact: .marginalia(asset, accent: accent),
                            frame: placement.frame,
                            minimumSide: placement.id.hasPrefix("crumb-") ? 36 : 44
                        )
                    case .handwriting(let note):
                        Text(note)
                            .font(FolioInkRole.handwritten.swiftUIFont(pointSize: 12.5, composition: leaf.composition))
                            .foregroundStyle(accent.opacity(placement.opacity))
                            .multilineTextAlignment(.center)
                            .lineSpacing(1)
                            .frame(width: placement.frame.width, height: placement.frame.height)
                            .bookInkEmergence(seed: "\(leaf.id)|\(placement.id)")
                            .rotationEffect(.degrees(placement.rotation))
                            .position(x: placement.frame.midX, y: placement.frame.midY)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)

                        inspectionButton(
                            artifact: .handwriting(note, accent: accent),
                            frame: placement.frame
                        )
                    case .discovery(let guardAsset, let line):
                        discovery(guardAsset: guardAsset, line: line, frame: placement.frame)
                    }
                }
            }
            .task(id: "\(isVisible)|\(resolved.map(\.id).joined(separator: "|"))") {
                guard isVisible, leaf.isInterstitial, leaf.interstitialKind?.carriesMarginalia == true else { return }
                let keys = resolved.flatMap { placement -> [String] in
                    switch placement.content {
                    case .asset(let asset): return ["margin-asset:\(asset.assetName)"]
                    case .handwriting(let text):
                        guard let note = leaf.decorationRecipe.handwrittenSnippet, note.text == text else { return [] }
                        return ["margin-note:\(note.packID)|\(note.id)"]
                    case .discovery(let asset, _): return asset.map { ["margin-asset:\($0.assetName)"] } ?? []
                    }
                }
                interactionStore.onVisibleInterleafMarginalia(keys)
                let now = Date()
                for key in keys where key.hasPrefix("margin-asset:") {
                    let name = String(key.dropFirst("margin-asset:".count))
                    if let event = TarotEditionEncounter.interleaf(assetName: name, leafID: leaf.id, date: now) {
                        TarotEditionEncounterStore.shared.record(event)
                    }
                }
            }
        }
    }

    private func discovery(guardAsset: IlluminationAsset?, line: String, frame: CGRect) -> some View {
        let discoveryID = "\(leaf.id)|\(line)"
        let opened = interactionStore.scrapIsOpen(discoveryID)
        return Button {
            BookFeedback.pressTick()
            if opened {
                // An uncovered scrap opens full screen like any other mark.
                onInspectArtifact(.handwriting(line, accent: accent))
            } else {
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.28)) { interactionStore.openScrap(discoveryID) }
            }
        } label: {
            ZStack {
                FolioInterleafScrapShape()
                    .fill(BookPalette.page.opacity(0.95))
                    .overlay(FolioInterleafScrapShape().stroke(accent.opacity(0.38), lineWidth: 0.8))
                    .shadow(color: .black.opacity(0.16), radius: 2, x: 1, y: 2)
                if opened {
                    Text(line)
                        .font(FolioInkRole.handwritten.swiftUIFont(pointSize: 13, composition: leaf.composition))
                        .foregroundStyle(accent)
                        .multilineTextAlignment(.center)
                        .padding(9)
                        .transition(.opacity)
                }
                if let guardAsset {
                    BookMarginaliaImage(assetName: guardAsset.assetName)
                        .scaledToFit()
                        .padding(5)
                        .scaleEffect(opened ? 0.28 : 1)
                        .offset(x: opened ? frame.width * 0.33 : 0, y: opened ? -frame.height * 0.31 : 0)
                        .allowsHitTesting(false)
                } else if !opened {
                    Text("psst")
                        .font(FolioInkRole.handwritten.swiftUIFont(pointSize: 14, composition: leaf.composition))
                        .foregroundStyle(accent)
                    Path { path in
                        path.move(to: CGPoint(x: frame.width - 22, y: 0))
                        path.addLine(to: CGPoint(x: frame.width - 22, y: 22))
                        path.addLine(to: CGPoint(x: frame.width, y: 22))
                    }.stroke(accent.opacity(0.35), lineWidth: 0.8)
                }
            }
            .frame(width: frame.width, height: frame.height)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .position(x: frame.midX, y: frame.midY)
        .accessibilityLabel(opened ? line : (guardAsset == nil ? "A folded scrap" : "A scrap under a drawing"))
        .accessibilityHint(opened ? "Opens the writing full screen" : "Tap to uncover the writing")
    }

    private func inspectionButton(
        artifact: FolioInspectableArtifact,
        frame: CGRect,
        minimumSide: CGFloat = 44
    ) -> some View {
        Button {
            BookFeedback.pressTick()
            onInspectArtifact(artifact)
        } label: {
            Color.clear
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .frame(width: max(minimumSide, frame.width), height: max(minimumSide, frame.height))
        .position(x: frame.midX, y: frame.midY)
        .accessibilityLabel("Open \(artifact.label) full screen")
        .accessibilityHint("Shows this piece of marginalia at a larger size")
    }

    private func placements(in size: CGSize) -> [Placement] {
        // A standalone writing leaf is all writing surface. When interaction
        // shares a reading leaf, its measured rectangle joins the collision
        // map and decorations may still use genuinely empty paper elsewhere.
        guard leaf.interactionKind == nil || leaf.interactionPlacement != nil else {
            return []
        }

        let recipe = leaf.decorationRecipe
        let composition = leaf.composition
        let plan = FolioLeafSpatialPlan(leaf: leaf, size: size)
        var accepted: [Placement] = []
        var occupied: [CGRect] = []

        func resolvedAssetOpacity(_ requestedOpacity: Double, in frame: CGRect) -> Double {
            let isUnderText = plan.inkRects.contains { frame.intersects($0) }
            return isUnderText ? requestedOpacity : 1
        }

        func accepts(_ frame: CGRect, allowsContentOverlap: Bool = false) -> Bool {
            guard plan.safeBounds.contains(frame) else { return false }
            if !allowsContentOverlap,
               plan.inkRects.contains(where: {
                   frame.intersects($0.insetBy(dx: -7, dy: -6))
               }) {
                return false
            }
            return !occupied.contains { $0.insetBy(dx: -5, dy: -5).intersects(frame) }
        }

        func appendFirstAvailable(
            id: String,
            content: Content,
            opacity: Double,
            rotation: Double,
            frames: [CGRect],
            allowsContentOverlap: Bool = false
        ) {
            guard accepted.count < composition.decorationBudget else { return }
            for frame in frames {
                if case .handwriting(let text) = content {
                    let style = NSMutableParagraphStyle()
                    style.lineSpacing = 1
                    style.alignment = .center
                    let height = (text as NSString).boundingRect(
                        with: CGSize(width: frame.width, height: .greatestFiniteMagnitude),
                        options: [.usesLineFragmentOrigin, .usesFontLeading],
                        attributes: [
                            .font: FolioInkRole.handwritten.uiFont(pointSize: 12.5, composition: composition),
                            .paragraphStyle: style
                        ], context: nil
                    ).height
                    guard ceil(height) + 2 <= frame.height else { continue }
                }
                // The visible corners rotate too. Reserve their complete
                // footprint, rather than the unrotated image's rectangle.
                let angle = CGFloat(rotation * .pi / 180)
                let width = abs(frame.width * cos(angle)) + abs(frame.height * sin(angle))
                let height = abs(frame.height * cos(angle)) + abs(frame.width * sin(angle))
                let footprint = CGRect(x: frame.midX - width / 2, y: frame.midY - height / 2, width: width, height: height)
                guard accepts(footprint, allowsContentOverlap: allowsContentOverlap) else { continue }
                let placedOpacity: Double
                switch content {
                case .asset:
                    placedOpacity = resolvedAssetOpacity(opacity, in: frame)
                case .handwriting, .discovery:
                    placedOpacity = 1
                }
                accepted.append(Placement(id: id, content: content, frame: frame, opacity: placedOpacity, rotation: rotation))
                occupied.append(footprint)
                return
            }
        }

        func appendCompanions(in zones: [CGRect]) {
            for (index, asset) in recipe.companionAssets.enumerated() {
                guard accepted.count < composition.decorationBudget else { break }
                guard supportsCurrentDialect(asset) else { continue }
                let scale = midTierScale(salt: 241 + index * 17)
                let base: CGFloat = leaf.isDecorationPlate ? 70 : 62
                let markSize = desiredSize(
                    for: asset,
                    fallback: CGSize(width: base * scale, height: base * scale)
                )
                let railCandidates = zones.flatMap { zone in
                    candidateFrames(in: zone, desiredSize: markSize, minimumScale: 0.80, salt: 173 + index * 13)
                }
                // Full-paper candidates make a crowded plate possible. The
                // same ink, footer, and rotated-mark exclusions still apply.
                let field = plan.safeBounds.insetBy(dx: 8, dy: 8)
                let scattered: [CGRect] = (0..<4).flatMap { (row: Int) -> [CGRect] in
                    (0..<3).map { (column: Int) -> CGRect in
                        CGRect(
                            x: field.minX + max(0, field.width - markSize.width) * CGFloat(column) / 2,
                            y: field.minY + max(0, field.height - markSize.height) * CGFloat(row) / 3,
                            width: markSize.width, height: markSize.height
                        )
                    }
                }
                let offset = (index * 5 + 3) % scattered.count
                let frames = Array(scattered[offset...]) + Array(scattered[..<offset])
                appendFirstAvailable(
                    id: "companion-\(index)-\(asset.id)", content: .asset(asset),
                    opacity: asset.defaultOpacity, rotation: rotation(salt: 181 + index * 11),
                    frames: railCandidates + frames
                )
            }
        }

        /// Crumbs come last and spend no budget. They sit in whatever gaps
        /// remain, may tuck against the edge of a larger mark the way a bee
        /// lands on a stem, and never touch the text or one another.
        func appendCrumbs(in zones: [CGRect]) {
            guard composition.decorationBudget > 1, !recipe.crumbAssets.isEmpty else { return }
            var crumbFootprints: [CGRect] = []
            let anchors = accepted.filter {
                if case .asset = $0.content { return $0.frame.width >= 56 || $0.frame.height >= 56 }
                return false
            }.map(\.frame)
            for (index, asset) in recipe.crumbAssets.enumerated() {
                guard supportsCurrentDialect(asset) else { continue }
                let salt = 601 + index * 29
                // Skewed small: most crumbs are fingernails, a few are thumbs.
                let longSide = 24 + pow(unit(salt), 1.5) * 22
                let aspect = CGFloat(min(2.6, max(0.38, asset.leafTraits?.aspectRatio ?? 1)))
                let size = aspect >= 1
                    ? CGSize(width: longSide, height: longSide / aspect)
                    : CGSize(width: longSide * aspect, height: longSide)
                let angle = (Double(unit(salt + 1)) - 0.5) * 44
                let radians = CGFloat(angle * .pi / 180)
                let footprintSize = CGSize(
                    width: abs(size.width * cos(radians)) + abs(size.height * sin(radians)),
                    height: abs(size.height * cos(radians)) + abs(size.width * sin(radians))
                )

                var centres: [CGPoint] = []
                if !anchors.isEmpty, index < 3 || unit(salt + 2) < 0.35 {
                    let anchor = anchors[Int(unit(salt + 3) * CGFloat(anchors.count)) % anchors.count]
                    let perimeter: [CGPoint] = [
                        CGPoint(x: anchor.maxX, y: anchor.minY + anchor.height * 0.2),
                        CGPoint(x: anchor.minX, y: anchor.maxY - anchor.height * 0.15),
                        CGPoint(x: anchor.midX + anchor.width * 0.3, y: anchor.maxY),
                        CGPoint(x: anchor.minX + anchor.width * 0.2, y: anchor.minY),
                        CGPoint(x: anchor.maxX, y: anchor.maxY - anchor.height * 0.3),
                        CGPoint(x: anchor.minX, y: anchor.minY + anchor.height * 0.35)
                    ]
                    centres += rotateCandidates(perimeter, by: Int(unit(salt + 4) * 6))
                }
                let usable = zones.filter { $0.width > footprintSize.width + 6 && $0.height > footprintSize.height + 6 }
                if !usable.isEmpty {
                    for draw in 0..<14 {
                        let zone = usable[Int(unit(salt + 10 + draw * 3) * CGFloat(usable.count)) % usable.count]
                            .insetBy(dx: footprintSize.width / 2 + 3, dy: footprintSize.height / 2 + 3)
                        centres.append(CGPoint(
                            x: zone.minX + zone.width * unit(salt + 11 + draw * 3),
                            y: zone.minY + zone.height * unit(salt + 12 + draw * 3)
                        ))
                    }
                }

                for centre in centres {
                    let footprint = CGRect(
                        x: centre.x - footprintSize.width / 2, y: centre.y - footprintSize.height / 2,
                        width: footprintSize.width, height: footprintSize.height
                    )
                    guard plan.safeBounds.contains(footprint),
                          !plan.inkRects.contains(where: { footprint.intersects($0.insetBy(dx: -4, dy: -4)) }),
                          !crumbFootprints.contains(where: { $0.insetBy(dx: -3, dy: -3).intersects(footprint) })
                    else { continue }
                    let area = max(1, footprint.width * footprint.height)
                    let tucked = occupied.allSatisfy { other in
                        let overlap = other.intersection(footprint)
                        return overlap.isNull || overlap.width * overlap.height <= area * 0.3
                    }
                    guard tucked else { continue }
                    let frame = CGRect(
                        x: centre.x - size.width / 2, y: centre.y - size.height / 2,
                        width: size.width, height: size.height
                    )
                    accepted.append(Placement(
                        id: "crumb-\(index)-\(asset.id)", content: .asset(asset),
                        frame: frame, opacity: 1, rotation: angle
                    ))
                    crumbFootprints.append(footprint)
                    break
                }
            }
        }

        if leaf.isDecorationPlate {
            guard leaf.interstitialKind?.carriesMarginalia == true else { return accepted }
            let plateField = plan.safeBounds.insetBy(dx: 16, dy: 18)
            let crowded = recipe.density == .rich || recipe.density == .overdone
            let baseHeroWidth = min(238, plateField.width * (crowded ? 0.48 : 0.68))
            let baseHeroHeight = min(290, plateField.height * (crowded ? 0.36 : 0.52))
            let heroScale: CGFloat = 1
            let heroWidth = baseHeroWidth
            let heroHeight = baseHeroHeight
            let heroFrame = CGRect(
                x: plateField.midX - heroWidth / 2,
                y: plateField.minY + plateField.height * 0.10,
                width: heroWidth,
                height: heroHeight
            )
            // A hero owns the plate: most of its width, sized to the drawing's
            // own proportions, and placed where it lands rather than always
            // centred at the top.
            let ownedHeroFrames: [CGRect] = {
                guard recipe.primaryTier == .hero, let primary = recipe.primaryAsset else { return [] }
                let aspect = CGFloat(min(2.4, max(0.4, primary.leafTraits?.aspectRatio ?? 1)))
                var width = plateField.width * (0.64 + unit(223) * 0.26)
                var height = width / aspect
                let maxHeight = plateField.height * (crowded ? 0.56 : 0.70)
                if height > maxHeight {
                    height = maxHeight
                    width = height * aspect
                }
                let xs: [CGFloat] = [
                    plateField.midX - width / 2,
                    plateField.minX,
                    plateField.maxX - width
                ]
                let ys: [CGFloat] = [
                    plateField.minY + plateField.height * 0.04,
                    plateField.midY - height / 2,
                    plateField.maxY - height
                ]
                let frames = ys.flatMap { y in xs.map { x in CGRect(x: x, y: y, width: width, height: height) } }
                let shrunk = frames.map { $0.insetBy(dx: $0.width * 0.14, dy: $0.height * 0.14) }
                return rotateCandidates(frames, by: Int(unit(227) * 9)) + shrunk
            }()
            let surprise: String?
            if case .marginalia? = leaf.interstitialKind {
                surprise = InterleafCuration.discovery(seed: recipe.seed)
            } else {
                surprise = nil
            }
            let creatureWords: Set<String> = ["creature", "animal", "bird", "fox", "rabbit", "frog", "moth", "bee"]
            let guarded = surprise != nil && recipe.primaryAsset.map { asset in
                !Set((asset.tags + (asset.leafTraits?.subjectTags ?? [])).map { $0.lowercased() }).isDisjoint(with: creatureWords)
            } == true
            if let primary = recipe.primaryAsset {
                let before = accepted.count
                if guarded, let surprise {
                    appendFirstAvailable(id: "guarded-scrap-\(primary.id)", content: .discovery(primary, surprise),
                        opacity: 1, rotation: 0, frames: [heroFrame])
                }
                if accepted.count == before {
                    appendFirstAvailable(
                        id: "plate-primary-\(primary.id)",
                        content: .asset(primary),
                        opacity: min(0.52, primary.defaultOpacity * 0.74),
                        rotation: rotation(salt: 3) * 0.46,
                        frames: ownedHeroFrames + [heroFrame] + candidateFrames(
                            in: plan.lowerField,
                            desiredSize: CGSize(width: 96 * heroScale, height: 96 * heroScale),
                            minimumScale: 0.82,
                            salt: 109
                        )
                    )
                }
            }
            if let surprise, !guarded {
                let scrapSize = CGSize(width: min(132, plateField.width * 0.43), height: min(88, plateField.height * 0.20))
                let scrapFrame = CGRect(x: plateField.midX - scrapSize.width / 2,
                    y: plateField.maxY - scrapSize.height - plateField.height * 0.10,
                    width: scrapSize.width, height: scrapSize.height)
                appendFirstAvailable(id: "folded-scrap", content: .discovery(nil, surprise), opacity: 1,
                    rotation: 0, frames: [scrapFrame] + candidateFrames(in: plateField, desiredSize: scrapSize, minimumScale: 1, salt: 207))
            }

            let placedHero = accepted.first { $0.id.hasPrefix("plate-primary-") || $0.id.hasPrefix("guarded-scrap-") }?.frame ?? heroFrame
            if let secondary = recipe.secondaryAsset {
                let heroFrame = placedHero
                let side = min(
                    min(96, plateField.width * 0.29) * midTierScale(salt: 229),
                    plateField.width * 0.42
                )
                let secondaryFrame = CGRect(
                    x: plateField.minX + plateField.width * 0.04,
                    y: plateField.maxY - side - plateField.height * 0.06,
                    width: side,
                    height: side
                )
                appendFirstAvailable(
                    id: "plate-secondary-\(secondary.id)",
                    content: .asset(secondary),
                    opacity: min(0.38, secondary.defaultOpacity * 0.56),
                    rotation: rotation(salt: 11),
                    frames: [
                        CGRect(x: heroFrame.maxX + 7, y: heroFrame.midY - side / 2, width: side, height: side),
                        CGRect(x: heroFrame.minX - side - 7, y: heroFrame.midY - side / 2, width: side, height: side),
                        secondaryFrame
                    ]
                )
            }

            let plateHandwriting = recipe.handwrittenSnippet?.text.nonEmpty
                ?? handwrittenNote?.nonEmpty
            if let plateHandwriting {
                let heroFrame = placedHero
                let noteWidth = min(142, plateField.width * 0.43)
                let noteHeight = min(106, plateField.height * 0.22)
                let noteFrame = CGRect(
                    x: plateField.maxX - noteWidth - plateField.width * 0.03,
                    y: plateField.maxY - noteHeight - plateField.height * 0.045,
                    width: noteWidth,
                    height: noteHeight
                )
                appendFirstAvailable(
                    id: "plate-handwriting",
                    content: .handwriting(plateHandwriting),
                    opacity: 1,
                    rotation: rotation(salt: 83),
                    frames: [
                        CGRect(x: heroFrame.maxX + 8, y: heroFrame.maxY - noteHeight, width: noteWidth, height: noteHeight),
                        noteFrame
                    ]
                )
            }
            appendCompanions(in: [plateField])
            appendCrumbs(in: [plateField])
            return accepted
        }

        var remainingBudget = composition.decorationBudget
        if remainingBudget > 0,
           let primary = recipe.primaryAsset,
           supportsCurrentDialect(primary) {
            let width: CGFloat = primary.kind == .stamp ? 60 : 70
            let primarySize = desiredSize(
                for: primary,
                fallback: primary.directedOnly
                    ? CGSize(width: 230, height: 68)
                    : CGSize(width: width, height: width)
            )
            let directedFrames = traitFrames(
                for: primary,
                plan: plan,
                desiredSize: primarySize,
                salt: 107
            )
            let railFrames = directedFrames.isEmpty
                ? primaryFrames(
                    placement: recipe.primaryPlacement,
                    plan: plan,
                    desiredSize: primarySize,
                    salt: 113
                )
                : directedFrames
            // A hero on a reading leaf takes the open paper below the text
            // when there is some, or lies large and faint beneath it.
            if recipe.primaryTier == .hero {
                let heroSide = min(250, max(140, plan.lowerField.width * 0.72))
                appendFirstAvailable(
                    id: "primary-\(primary.id)",
                    content: .asset(primary),
                    opacity: 1,
                    rotation: rotation(salt: 3) * 0.5,
                    frames: candidateFrames(
                        in: plan.lowerField,
                        desiredSize: desiredSize(for: primary, fallback: CGSize(width: heroSide, height: heroSide)),
                        minimumScale: 0.58,
                        salt: 117
                    )
                )
                if !accepted.contains(where: { $0.id == "primary-\(primary.id)" }), plan.inkBounds.width > 80 {
                    let side = min(290, plan.inkBounds.width * 0.86)
                    let size = desiredSize(for: primary, fallback: CGSize(width: side, height: side))
                    let fit = min(1, plan.inkBounds.width / max(1, size.width), max(1, plan.inkBounds.height) / max(1, size.height))
                    let frame = CGRect(
                        x: plan.inkBounds.midX - size.width * fit / 2,
                        y: plan.inkBounds.minY + max(0, plan.inkBounds.height - size.height * fit) * (0.2 + unit(119) * 0.6),
                        width: size.width * fit, height: size.height * fit
                    )
                    if fit >= 0.6 {
                        appendFirstAvailable(
                            id: "watermark-\(primary.id)",
                            content: .asset(primary),
                            opacity: min(0.11, primary.defaultOpacity * 0.18),
                            rotation: rotation(salt: 5) * 0.4,
                            frames: [frame],
                            allowsContentOverlap: true
                        )
                    }
                }
            }
            let heroPlaced = accepted.contains { $0.id == "primary-\(primary.id)" || $0.id == "watermark-\(primary.id)" }
            if heroPlaced {
                // Already on the paper as the hero.
            } else if recipe.primaryPlacement == .faintWatermark
                || primary.leafTraits?.allowsTextOverlap == true
                || primary.leafTraits?.preferredAnchors?.contains(.watermark) == true {
                appendFirstAvailable(
                    id: "watermark-\(primary.id)",
                    content: .asset(primary),
                    opacity: min(0.095, primary.defaultOpacity * 0.16),
                    rotation: rotation(salt: 5),
                    frames: candidateFrames(
                        in: plan.watermarkField,
                        desiredSize: desiredSize(
                            for: primary,
                            fallback: CGSize(width: 128, height: 128)
                        ),
                        minimumScale: 0.72,
                        salt: 127
                    ),
                    allowsContentOverlap: true
                )
            } else {
                appendFirstAvailable(
                    id: "primary-\(primary.id)",
                    content: .asset(primary),
                    opacity: min(0.34, primary.defaultOpacity * 0.52),
                    rotation: rotation(salt: 3),
                    frames: railFrames
                )
            }
            if accepted.contains(where: { $0.id == "primary-\(primary.id)" }) {
                remainingBudget -= 1
            } else if accepted.contains(where: { $0.id == "watermark-\(primary.id)" }) {
                remainingBudget -= 1
            }
        }

        if remainingBudget > 0,
           let support = recipe.supportAsset,
           supportsCurrentDialect(support) {
            let supportSize = desiredSize(
                for: support,
                fallback: CGSize(width: 126, height: 86)
            )
            appendFirstAvailable(
                id: "support-\(support.id)",
                content: .asset(support),
                opacity: min(0.34, support.defaultOpacity * 0.48),
                rotation: rotation(salt: 71) * 0.54,
                frames: candidateFrames(
                    in: plan.lowerField,
                    desiredSize: supportSize,
                    minimumScale: 0.68,
                    salt: 73
                ) + candidateFrames(
                    in: plan.preferredRail,
                    desiredSize: supportSize,
                    minimumScale: 0.58,
                    salt: 79
                ),
                allowsContentOverlap: support.leafTraits?.allowsTextOverlap == true
            )
            if let supportPlacement = accepted.first(where: { $0.id == "support-\(support.id)" }) {
                remainingBudget -= 1
                if let fastening = recipe.fasteningAsset,
                   supportsCurrentDialect(fastening) {
                    let tapeSize = desiredSize(
                        for: fastening,
                        fallback: CGSize(width: 54, height: 20)
                    )
                    let tapeFrame = CGRect(
                        x: supportPlacement.frame.midX - tapeSize.width / 2,
                        y: supportPlacement.frame.minY - tapeSize.height * 0.28,
                        width: tapeSize.width,
                        height: tapeSize.height
                    )
                    let crossesInk = plan.inkRects.contains {
                        tapeFrame.intersects($0.insetBy(dx: -5, dy: -4))
                    }
                    if plan.safeBounds.contains(tapeFrame), !crossesInk {
                        accepted.append(Placement(
                            id: "fastening-\(fastening.id)",
                            content: .asset(fastening),
                            frame: tapeFrame,
                            opacity: resolvedAssetOpacity(
                                min(0.42, fastening.defaultOpacity * 0.58),
                                in: tapeFrame
                            ),
                            rotation: rotation(salt: 81) * 0.28
                        ))
                    }
                }
            }
        }

        let resolvedHandwriting = recipe.handwrittenSnippet?.text.nonEmpty
            ?? (unit(89) < 0.34 ? handwrittenNote?.nonEmpty : nil)
        if remainingBudget > 0, let resolvedHandwriting {
            let handwritingZones: [CGRect]
            switch composition.spatialStyle {
            case .heroPlate, .letterMargin:
                handwritingZones = [plan.lowerField, plan.preferredRail, plan.oppositeRail]
            case .fieldRail:
                handwritingZones = [plan.preferredRail, plan.lowerField, plan.oppositeRail]
            case .cabinetRail:
                handwritingZones = [plan.preferredRail, plan.oppositeRail, plan.lowerField]
            case .quietColumn:
                handwritingZones = [plan.lowerField, plan.preferredRail]
            }
            let handwritingFrames = handwritingZones.flatMap { zone in
                candidateFrames(
                    in: zone,
                    desiredSize: CGSize(width: 96, height: 82),
                    minimumScale: 0.62,
                    salt: 97
                )
            }
            let countBeforeHandwriting = accepted.count
            appendFirstAvailable(
                id: "handwriting",
                content: .handwriting(resolvedHandwriting),
                opacity: 1,
                rotation: rotation(salt: 83),
                frames: handwritingFrames
            )
            if accepted.count > countBeforeHandwriting {
                remainingBudget = max(0, remainingBudget - 1)
            }
        }

        if remainingBudget > 0,
           let secondary = recipe.secondaryAsset,
           supportsCurrentDialect(secondary) {
            let width: CGFloat = secondary.kind == .stamp ? 52 : 60
            let secondarySize = desiredSize(
                for: secondary,
                fallback: CGSize(width: width, height: width)
            )
            appendFirstAvailable(
                id: "secondary-\(secondary.id)",
                content: .asset(secondary),
                opacity: min(0.25, secondary.defaultOpacity * 0.38),
                rotation: rotation(salt: 11),
                frames: {
                    let directed = traitFrames(
                        for: secondary,
                        plan: plan,
                        desiredSize: secondarySize,
                        salt: 137
                    )
                    return directed.isEmpty
                        ? candidateFrames(
                            in: plan.oppositeRail,
                            desiredSize: secondarySize,
                            minimumScale: 0.72,
                            salt: 139
                        ) + candidateFrames(
                            in: plan.lowerField,
                            desiredSize: secondarySize,
                            minimumScale: 0.82,
                            salt: 149
                        )
                        : directed
                }()
            )
        }

        appendCompanions(in: [plan.preferredRail, plan.oppositeRail, plan.lowerField])
        appendCrumbs(in: [plan.preferredRail, plan.oppositeRail, plan.lowerField])

        return accepted
    }

    /// The middle tier: marks that sit beside the text or around a hero.
    /// Plates spread wider than reading leaves, whose rails are narrow. The
    /// hero and the crumbs carry the contrast; this only keeps the middle
    /// from looking stamped out of one cutter.
    private func midTierScale(salt: Int) -> CGFloat {
        let draw = unit(salt)
        return leaf.isDecorationPlate ? 0.78 + draw * 0.88 : 0.96 + draw * 0.42
    }

    private func supportsCurrentDialect(_ asset: IlluminationAsset) -> Bool {
        guard let dialects = asset.leafTraits?.supportedDialects,
              !dialects.isEmpty else { return true }
        return dialects.contains(leaf.composition.dialect)
    }

    private func desiredSize(
        for asset: IlluminationAsset,
        fallback: CGSize
    ) -> CGSize {
        let weight = CGFloat(min(1.7, max(0.55, asset.leafTraits?.visualWeight ?? 1)))
        let ratio = CGFloat(asset.leafTraits?.aspectRatio ?? Double(fallback.width / max(1, fallback.height)))
        let area = max(1, fallback.width * fallback.height * weight)
        let height = sqrt(area / max(0.2, ratio))
        return CGSize(width: height * ratio, height: height)
    }

    private func traitFrames(
        for asset: IlluminationAsset,
        plan: FolioLeafSpatialPlan,
        desiredSize: CGSize,
        salt: Int
    ) -> [CGRect] {
        guard let anchors = asset.leafTraits?.preferredAnchors,
              !anchors.isEmpty else { return [] }
        let leadingRail = plan.preferredRail.minX <= plan.oppositeRail.minX
            ? plan.preferredRail
            : plan.oppositeRail
        let trailingRail = plan.preferredRail.minX > plan.oppositeRail.minX
            ? plan.preferredRail
            : plan.oppositeRail
        return anchors.enumerated().flatMap { index, anchor -> [CGRect] in
            let zone: CGRect
            let rotation: Int
            switch anchor {
            case .upperLeading: zone = leadingRail; rotation = 0
            case .upperTrailing: zone = trailingRail; rotation = 0
            case .middleLeading: zone = leadingRail; rotation = 1
            case .middleTrailing: zone = trailingRail; rotation = 1
            case .lowerLeading: zone = leadingRail; rotation = 2
            case .lowerTrailing: zone = trailingRail; rotation = 2
            case .lowerField: zone = plan.lowerField; rotation = 1
            case .watermark: zone = plan.watermarkField; rotation = 1
            }
            let frames = candidateFrames(
                in: zone,
                desiredSize: desiredSize,
                minimumScale: anchor == .lowerField || anchor == .watermark ? 0.62 : 0.70,
                salt: salt + index * 17
            )
            return rotateCandidates(frames, by: rotation)
        }
    }

    private func primaryFrames(
        placement: LeafMarginaliaPlacement,
        plan: FolioLeafSpatialPlan,
        desiredSize: CGSize,
        salt: Int
    ) -> [CGRect] {
        let preferred = candidateFrames(
            in: plan.preferredRail,
            desiredSize: desiredSize,
            minimumScale: 0.70,
            salt: salt
        )
        let opposite = candidateFrames(
            in: plan.oppositeRail,
            desiredSize: desiredSize,
            minimumScale: 0.70,
            salt: salt + 19
        )
        let lower = candidateFrames(
            in: plan.lowerField,
            desiredSize: desiredSize,
            minimumScale: 0.86,
            salt: salt + 31
        )
        switch placement {
        case .upperOuterMargin: return preferred + opposite + lower
        case .middleOuterMargin:
            return rotateCandidates(preferred, by: 1) + opposite + lower
        case .lowerOuterCorner:
            return Array(preferred.reversed()) + lower + Array(opposite.reversed())
        case .faintWatermark: return []
        }
    }

    /// Produces stable candidate boxes inside a semantic zone. The desired
    /// mark may shrink modestly to fit a phone rail, but disappears rather
    /// than becoming an illegible postage speck.
    private func candidateFrames(
        in zone: CGRect,
        desiredSize: CGSize,
        minimumScale: CGFloat,
        salt: Int
    ) -> [CGRect] {
        guard zone.width > 8, zone.height > 8 else { return [] }
        let insetZone = zone.insetBy(dx: 3, dy: 5)
        guard insetZone.width > 4, insetZone.height > 4 else { return [] }
        let scale = min(
            1,
            min(
                insetZone.width / max(1, desiredSize.width),
                insetZone.height / max(1, desiredSize.height)
            )
        )
        guard scale >= minimumScale else { return [] }
        let markSize = CGSize(
            width: desiredSize.width * scale,
            height: desiredSize.height * scale
        )
        let xTravel = max(0, insetZone.width - markSize.width)
        let yTravel = max(0, insetZone.height - markSize.height)
        let verticalFractions: [CGFloat] = [0.12, 0.48, 0.84]
        return verticalFractions.enumerated().map { index, fraction in
            let x = insetZone.minX + xTravel * unit(salt + index * 7)
            let jitteredFraction = min(
                1,
                max(0, fraction + (unit(salt + index * 11 + 3) - 0.5) * 0.12)
            )
            let y = insetZone.minY + yTravel * jitteredFraction
            return CGRect(origin: CGPoint(x: x, y: y), size: markSize)
        }
    }

    private func rotateCandidates<Candidate>(_ frames: [Candidate], by count: Int) -> [Candidate] {
        guard !frames.isEmpty else { return frames }
        let split = count % frames.count
        return Array(frames[split...]) + Array(frames[..<split])
    }

    private func rotation(salt: Int) -> Double {
        (Double(unit(salt)) - 0.5) * 15 + (leaf.documentLeafIndex.isMultiple(of: 2) ? -1.4 : 1.4)
    }

    private func unit(_ salt: Int) -> CGFloat {
        let raw = UInt(bitPattern: (leaf.decorationRecipe.seed &+ salt &* 5_239).stableScramble) % 10_000
        return CGFloat(raw) / 9_999
    }
}

/// Ink written straight onto a leaf with the Pencil.
private enum FolioLeafInk {
    /// The Page's ink as kept images, one per leaf that was written on. Done
    /// at the moment of keeping, so a trashed Page leaves no file behind.
    static func keptMedia(_ ink: [Int: Data], sourceID: String) -> [BookPageMediaAsset] {
        let base = InsideCoverStore.containerURL
            ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return ink.keys.sorted().compactMap { leafIndex in
            guard let data = ink[leafIndex],
                  let drawing = try? PKDrawing(data: data),
                  let png = FolioMarginSketchSheet.renderedInk(drawing) else { return nil }
            let url = base.appendingPathComponent("folio-ink-\(UUID().uuidString).png")
            guard (try? png.write(to: url, options: [.atomic])) != nil else { return nil }
            return BookPageMediaAsset(
                kind: .renderedImageFile,
                reference: url.path,
                caption: "Written in the margin",
                sourceID: sourceID,
                metadata: [
                    "folioLeafCapture": "true",
                    "marginSketch": "true",
                    "leafInk": "true",
                    "leafIndex": String(leafIndex)
                ]
            )
        }
    }
}

/// A PencilKit sheet laid over a leaf that answers only to the Pencil. Every
/// other touch falls straight through to the leaf beneath — a finger still
/// turns the page, writes in the margin box, and presses Keep. A double tap
/// on the Pencil swaps the nib for the eraser and back.
private struct FolioLeafInkCanvas: UIViewRepresentable {
    @Binding var drawing: Data?
    let ink: UIColor

    func makeCoordinator() -> Coordinator { Coordinator(drawing: $drawing) }

    func makeUIView(context: Context) -> PencilOnlyCanvasView {
        let canvas = PencilOnlyCanvasView()
        canvas.backgroundColor = .clear
        canvas.isOpaque = false
        canvas.isScrollEnabled = false
        canvas.drawingPolicy = .pencilOnly
        canvas.overrideUserInterfaceStyle = .light
        canvas.tool = PKInkingTool(.pen, color: ink, width: 2.4)
        if let drawing, let restored = try? PKDrawing(data: drawing) {
            canvas.drawing = restored
        }
        canvas.delegate = context.coordinator
        context.coordinator.ink = ink
        let pencil = UIPencilInteraction()
        pencil.delegate = context.coordinator
        canvas.addInteraction(pencil)
        return canvas
    }

    func updateUIView(_ canvas: PencilOnlyCanvasView, context: Context) {
        context.coordinator.ink = ink
        let current = canvas.drawing.dataRepresentation()
        if let drawing, drawing != current, let restored = try? PKDrawing(data: drawing) {
            canvas.drawing = restored
        } else if drawing == nil, !canvas.drawing.strokes.isEmpty {
            canvas.drawing = PKDrawing()
        }
    }

    final class Coordinator: NSObject, PKCanvasViewDelegate, UIPencilInteractionDelegate {
        @Binding var drawing: Data?
        var ink: UIColor = .black
        private var isErasing = false

        init(drawing: Binding<Data?>) {
            _drawing = drawing
        }

        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            drawing = canvasView.drawing.strokes.isEmpty ? nil : canvasView.drawing.dataRepresentation()
        }

        func pencilInteractionDidTap(_ interaction: UIPencilInteraction) {
            guard let canvas = interaction.view as? PKCanvasView else { return }
            isErasing.toggle()
            canvas.tool = isErasing
                ? PKEraserTool(.vector)
                : PKInkingTool(.pen, color: ink, width: 2.4)
        }
    }
}

/// Takes a touch only when it is the Pencil's.
private final class PencilOnlyCanvasView: PKCanvasView {
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard let touches = event?.allTouches,
              touches.contains(where: { $0.type == .pencil }) else { return nil }
        return super.hitTest(point, with: event)
    }
}

/// Paper to draw on before a Page is kept. On an iPad this is where the
/// Pencil goes; on a phone a finger draws the same. The ink is the Book's
/// own brown on its own paper, whatever the room's light is doing.
private struct FolioMarginSketchSheet: View {
    let accent: Color
    let onKeep: (Data) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var drawing = PKDrawing()

    var body: some View {
        NavigationStack {
            FolioSketchCanvas(drawing: $drawing)
                .background(BookPalette.page)
                .overlay(alignment: .center) {
                    if drawing.strokes.isEmpty {
                        Text("Draw what the words can't hold.")
                            .font(.system(size: 15, design: .serif))
                            .italic()
                            .foregroundStyle(BookPalette.ink.opacity(0.34))
                            .allowsHitTesting(false)
                    }
                }
                .ignoresSafeArea(edges: .bottom)
                .navigationTitle("The margin")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Not now") { dismiss() }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Keep it") {
                            if let png = Self.renderedInk(drawing) {
                                onKeep(png)
                            }
                            dismiss()
                        }
                        .disabled(drawing.strokes.isEmpty)
                    }
                }
        }
        // The paper is never dark, so neither is the ink on the bar above it.
        .environment(\.colorScheme, .light)
        .tint(accent)
    }

    /// The strokes alone, in light ink, with a little paper round them. Drawn
    /// under a light trait: PencilKit inverts dark ink for a dark room, and
    /// the Book's paper is never dark.
    static func renderedInk(_ drawing: PKDrawing) -> Data? {
        guard !drawing.strokes.isEmpty else { return nil }
        let bounds = drawing.bounds.insetBy(dx: -18, dy: -18)
        var image: UIImage?
        UITraitCollection(userInterfaceStyle: .light).performAsCurrent {
            image = drawing.image(from: bounds, scale: 2)
        }
        return image?.pngData()
    }
}

private struct FolioSketchCanvas: UIViewRepresentable {
    @Binding var drawing: PKDrawing

    func makeCoordinator() -> Coordinator { Coordinator(drawing: $drawing) }

    func makeUIView(context: Context) -> PKCanvasView {
        let canvas = PKCanvasView()
        canvas.backgroundColor = .clear
        canvas.isOpaque = false
        canvas.drawingPolicy = .anyInput
        canvas.overrideUserInterfaceStyle = .light
        canvas.tool = PKInkingTool(.pen, color: UIColor(BookPalette.ink), width: 3)
        canvas.drawing = drawing
        canvas.delegate = context.coordinator
        let picker = context.coordinator.toolPicker
        picker.overrideUserInterfaceStyle = .light
        picker.addObserver(canvas)
        picker.setVisible(true, forFirstResponder: canvas)
        DispatchQueue.main.async { canvas.becomeFirstResponder() }
        return canvas
    }

    func updateUIView(_ canvas: PKCanvasView, context: Context) {}

    final class Coordinator: NSObject, PKCanvasViewDelegate {
        @Binding var drawing: PKDrawing
        let toolPicker = PKToolPicker()

        init(drawing: Binding<PKDrawing>) {
            _drawing = drawing
        }

        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            drawing = canvasView.drawing
        }
    }
}

/// Plain paper: the facing side of the last leaf when the block runs out on
/// a left-hand page, and the endpaper opposite the contents in a spread.
private struct FolioBlankLeaf: View {
    @Environment(\.folioLeafIsVerso) private var isVerso

    var body: some View {
        Color.clear
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .parchmentSurface(accent: BookPalette.lampGold.opacity(0.55), isActive: false)
            .overlay(alignment: isVerso ? .trailing : .leading) {
                FolioOpenLeafBinding(tint: BookPalette.lampGold)
                    .frame(width: 31)
                    .padding(.vertical, 8)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

private struct FolioEndLeaf: View {
    let onExploreDeeper: () -> Void
    let onReturnToStart: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.folioLeafIsVerso) private var isVerso

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)

            // A printer's asterism: the mark that closes a section.
            Text("⁂")
                .font(.system(size: 30, design: .serif))
                .foregroundStyle(BookPalette.lampGold.opacity(0.66))
                .padding(.bottom, 16)

            Text("That's all I set out tonight.")
                .font(.system(size: 19, weight: .semibold, design: .serif))
                .foregroundStyle(BookPalette.ink.opacity(0.86))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Text("Nine more Pages are tucked deeper in the binding. I can shake them loose.")
                .font(.system(size: 13, design: .serif))
                .italic()
                .foregroundStyle(BookPalette.ink.opacity(0.56))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 7)
                .padding(.horizontal, 12)

            Button(action: onExploreDeeper) {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.down.to.line.compact")
                        .font(.system(size: 12, weight: .bold))
                    Text("Explore deeper")
                        .font(.system(size: 14, weight: .bold, design: .serif))
                }
                .foregroundStyle(BookPalette.ink.opacity(0.90))
                .padding(.horizontal, 20)
                .padding(.vertical, 11)
                .background(BookPalette.lampGold.opacity(0.20), in: Capsule())
                .overlay {
                    Capsule().stroke(BookPalette.lampGold.opacity(0.60), lineWidth: 1)
                }
            }
            .buttonStyle(.plain)
            .padding(.top, 22)
            .accessibilityHint("Binds nine more Pages and turns to the first new leaf")

            Button(action: onReturnToStart) {
                Text("Back to the first leaf")
                    .font(.system(size: 12, weight: .semibold, design: .serif))
                    .foregroundStyle(BookPalette.ink.opacity(0.52))
                    .underline()
            }
            .buttonStyle(.plain)
            .padding(.top, 13)

            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, 26)
        .padding(.vertical, 18)
        .parchmentSurface(accent: BookPalette.lampGold.opacity(0.70), isActive: false)
        .overlay(alignment: isVerso ? .trailing : .leading) {
            FolioOpenLeafBinding(tint: BookPalette.lampGold)
                .frame(width: 31)
                .padding(.vertical, 8)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("The end of tonight's leaves")
    }
}

private struct FolioInkBleed: View {
    let tint: Color
    let seed: String

    var body: some View {
        HStack(alignment: .bottom, spacing: 9) {
            ForEach(0..<9, id: \.self) { index in
                let value = abs(seed.stableHash + index * 37)
                Capsule(style: .continuous)
                    .fill(tint.opacity(0.035 + Double(value % 4) * 0.012))
                    .frame(
                        width: CGFloat(2 + value % 4),
                        height: CGFloat(5 + value % 15)
                    )
                    .blur(radius: CGFloat(value % 3) * 0.35)
                    .offset(y: CGFloat(value % 4))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .mask {
            LinearGradient(
                colors: [.clear, .white.opacity(0.92)],
                startPoint: .top,
                endPoint: .bottom
            )
        }
        .blendMode(.multiply)
    }
}

private struct FolioPreparedIlluminationRequest: Equatable {
    let boundaryID: String
    let seed: Int
    let themeTags: [String]
    let relatedIdentifiers: [String]

    var key: String { "\(boundaryID)|\(seed)|\(themeTags.joined(separator: ","))|\(relatedIdentifiers.joined(separator: ","))" }
}

/// Metadata is fetched and scored away from reading; only the nearest few
/// photo leaves are decoded. One worker owns preparation and reservations.
@MainActor
private final class FolioPreparedIlluminationStore: ObservableObject {
    static let shared = FolioPreparedIlluminationStore()

    private struct Prepared {
        let image: UIImage
        let identifier: String
        let captureDate: Date?
        let readyAt: Date
        var cost: Int { (image.cgImage?.bytesPerRow ?? 0) * (image.cgImage?.height ?? 0) }
    }
    private struct Catalog {
        let assets: [String: PHAsset]
        let candidates: [PhotoCandidate]
        let subjects: [String: Set<String>]
        let refreshedAt: Date
        let authorization: PHAuthorizationStatus
        let historySnapshot: String
        let relatedIdentifiers: Set<String>
        let lastSuggestedAt: [String: Date]
    }

    @Published private var prepared: [String: Prepared] = [:]
    private var order: [String] = []
    private var failedUntil: [String: Date] = [:]
    private var locallyUnavailableUntil: [String: Date] = [:]
    private var pending: [FolioPreparedIlluminationRequest] = []
    private var activeKeys = Set<String>()
    private var worker: Task<Void, Never>?
    private var loadingTask: Task<UIImage, Error>?
    private var loadingKey: String?
    private var catalog: Catalog?
    private var cloudBackoffUntil = Date.distantPast
    private var recentlySeen: [String: Date]
    private var visitKeys = Set<String>()
    private var visitDates: [Date] = []
    private var chosenIdentifiers: [String: String] = [:]
    private static let historyKey = "interleafPhotoLastSeen.v1"

    private init() {
        recentlySeen = UserDefaults.standard.data(forKey: Self.historyKey)
            .flatMap { try? JSONDecoder().decode([String: Date].self, from: $0) } ?? [:]
    }

    func image(for request: FolioPreparedIlluminationRequest) -> UIImage? { prepared[request.key]?.image }
    func identifier(for request: FolioPreparedIlluminationRequest) -> String? { prepared[request.key]?.identifier }

    func arrival(for request: FolioPreparedIlluminationRequest, leafArrival: Date?) -> Date? {
        guard let leafArrival, let readyAt = prepared[request.key]?.readyAt else { return nil }
        // Late Photos delivery still gets one complete reveal. A leaf already
        // settled by turning away stays settled when its host is recreated.
        return leafArrival == .distantPast ? leafArrival : max(leafArrival, readyAt)
    }

    /// Called only when the displayed leaf actually has a prepared photograph.
    /// Prewarming neighbours does not consume their seven-day repeat exclusion.
    func recordVisible(_ request: FolioPreparedIlluminationRequest) {
        guard let value = prepared[request.key], visitKeys.insert(request.key).inserted else { return }
        let now = Date()
        recentlySeen[value.identifier] = now
        recentlySeen = recentlySeen.filter { now.timeIntervalSince($0.value) < 90 * 86_400 }
        if recentlySeen.count > 512 {
            recentlySeen = Dictionary(uniqueKeysWithValues: recentlySeen.sorted { $0.value > $1.value }.prefix(512).map { ($0.key, $0.value) })
        }
        if let data = try? JSONEncoder().encode(recentlySeen) { UserDefaults.standard.set(data, forKey: Self.historyKey) }
        if let date = value.captureDate { visitDates = Array((visitDates + [date]).suffix(24)) }
    }

    func prepare(_ requests: [FolioPreparedIlluminationRequest]) async {
        // Reprioritise on every turn. Never render the whole growing binding.
        var seen = Set<String>()
        let nearest = requests.filter { seen.insert($0.key).inserted }.prefix(3)
        activeKeys = Set(nearest.map(\.key))
        if let loadingKey, !activeKeys.contains(loadingKey) { loadingTask?.cancel() }
        failedUntil = failedUntil.filter { $0.value > Date() }
        locallyUnavailableUntil = locallyUnavailableUntil.filter { $0.value > Date() }
        pending = nearest.filter { prepared[$0.key] == nil && (failedUntil[$0.key] ?? .distantPast) <= Date() }
        guard worker == nil, !pending.isEmpty else { return }
        worker = Task { @MainActor [weak self] in
            guard let self else { return }
            defer { self.worker = nil }
            while !self.pending.isEmpty, !Task.isCancelled {
                let request = self.pending.removeFirst()
                if self.prepared[request.key] != nil { continue }
                await self.prepareOne(request)
                await Task.yield()
            }
        }
    }

    private func currentCatalog(including identifiers: [String]) async -> Catalog {
        let now = Date()
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        let rawHistory = UserDefaults.standard.string(forKey: "illuminatedPhotoHistory") ?? "{}"
        if let catalog, catalog.authorization == status, catalog.historySnapshot == rawHistory,
           Set(identifiers).isSubset(of: catalog.relatedIdentifiers),
           now.timeIntervalSince(catalog.refreshedAt) < 300 { return catalog }
        let related = Array(Set(identifiers + pending.flatMap(\.relatedIdentifiers)).sorted().prefix(24))
        let history = rawHistory.data(using: .utf8)
            .flatMap { try? JSONDecoder().decode(IlluminatedPhotoHistory.self, from: $0) } ?? IlluminatedPhotoHistory()
        let refreshed = await Task.detached(priority: .utility) {
            let library = PhotoLibraryService().interleafCatalog(now: now, relatedIdentifiers: related)
            let candidates = PhotoCandidateScorer().scoreAssets(library.assets, history: history, context: .current(now: now))
                .filter { !history.dismissedAssetIdentifiers.contains($0.assetLocalIdentifier) }
            return Catalog(assets: Dictionary(library.assets.map { ($0.localIdentifier, $0) }, uniquingKeysWith: { first, _ in first }),
                candidates: candidates, subjects: library.albumSubjects, refreshedAt: now, authorization: status,
                historySnapshot: rawHistory, relatedIdentifiers: Set(related),
                lastSuggestedAt: history.lastSuggestedAtByAsset)
        }.value
        catalog = refreshed
        return refreshed
    }

    private func prepareOne(_ request: FolioPreparedIlluminationRequest) async {
        let catalog = await currentCatalog(including: request.relatedIdentifiers)
        guard activeKeys.contains(request.key) else { return }
        let now = Date()
        var reserved = Set(chosenIdentifiers.filter { $0.key != request.key && activeKeys.contains($0.key) }.map(\.value))
        reserved.formUnion(prepared.filter { $0.key != request.key }.map { $0.value.identifier })
        let seenDates = recentlySeen.merging(catalog.lastSuggestedAt) { max($0, $1) }
        let ranked = InterleafPhotoCuration.ranked(catalog.candidates, subjectTags: catalog.subjects,
            wantedTags: Set(request.themeTags).subtracting(["book", "margin", "margins", "illustration", "labyrinth"]),
            relatedIdentifiers: Set(request.relatedIdentifiers),
            recentlySeen: seenDates, excluding: reserved,
            captureDatesToAvoid: visitDates + prepared.values.compactMap(\.captureDate), now: now, seed: request.seed)
        // Recreating an evicted host must keep its photograph when possible.
        var ids = ranked.map(\.assetLocalIdentifier)
        if let held = chosenIdentifiers[request.key],
           catalog.candidates.contains(where: { $0.assetLocalIdentifier == held }) {
            ids.removeAll { $0 == held }; ids.insert(held, at: 0)
        }
        // The final local fallback may relax the seven-day rule: an old local
        // picture is better than an empty photo encounter when fresh choices
        // live in iCloud and cannot load. The first four keep the strict pool.
        let primary = Array(ids.prefix(4))
        let fallback = InterleafPhotoCuration.ranked(catalog.candidates, subjectTags: catalog.subjects,
            wantedTags: Set(request.themeTags).subtracting(["book", "margin", "margins", "illustration", "labyrinth"]),
            relatedIdentifiers: Set(request.relatedIdentifiers), recentlySeen: [:],
            excluding: reserved.union(primary), captureDatesToAvoid: [], now: now, seed: request.seed)
        ids = primary + fallback.map(\.assetLocalIdentifier).filter { !primary.contains($0) }
        let attempts = InterleafPhotoCuration.loadingAttempts(identifiers: ids, allowsCloud: Date() >= cloudBackoffUntil)
        let library = PhotoLibraryService()
        var selected: (String, UIImage)?
        for attempt in attempts {
            guard activeKeys.contains(request.key), !Task.isCancelled else { return }
            let id = attempt.identifier
            if !attempt.allowsNetwork, (locallyUnavailableUntil[id] ?? .distantPast) > Date() { continue }
            guard let asset = catalog.assets[id] else { continue }
            do {
                let loading = Task { try await library.requestInterleafImage(for: asset, networkAllowed: attempt.allowsNetwork) }
                loadingKey = request.key
                loadingTask = loading
                let image = try await loading.value
                loadingTask = nil
                loadingKey = nil
                locallyUnavailableUntil.removeValue(forKey: id)
                guard activeKeys.contains(request.key),
                      let preview = await compose(request, identifier: id, sourceImage: image, now: now) else { continue }
                selected = (id, preview)
                break
            } catch {
                loadingTask = nil
                loadingKey = nil
                if error is CancellationError { continue }
                if attempt.allowsNetwork { cloudBackoffUntil = Date().addingTimeInterval(60) }
                else { locallyUnavailableUntil[id] = Date().addingTimeInterval(300) }
            }
        }
        guard activeKeys.contains(request.key) else { return }
        guard let (identifier, image) = selected else {
            failedUntil[request.key] = Date().addingTimeInterval(60)
            return
        }
        chosenIdentifiers[request.key] = identifier
        prepared[request.key] = Prepared(image: image, identifier: identifier,
            captureDate: catalog.assets[identifier]?.creationDate, readyAt: Date())
        failedUntil.removeValue(forKey: request.key)
        order.removeAll { $0 == request.key }; order.append(request.key)
        trim()
    }

    private func compose(_ request: FolioPreparedIlluminationRequest, identifier: String,
                         sourceImage: UIImage, now: Date) async -> UIImage? {
        let context = PhotoIlluminationContext.current(themeTags: request.themeTags, now: now)
        var analysis = PhotoAnalysis.contextualPreview(context: context)
        analysis.scene = "A photograph from your library, returned between Pages."
        analysis.mood = "kept and rediscovered"
        analysis.usesFallbackMarginalia = true
        analysis.souvenirCandidates = []
        let seed = Int(UInt(bitPattern: (request.seed ^ identifier.stableHash).stableScramble) % UInt(Int.max))
        let draft = IlluminatedPageComposer.compose(analysis: analysis, sourceAssetName: "IlluminatedPhotoSource",
            seed: seed, assetLocalIdentifier: identifier,
            sourceImageSize: CodableSize(width: Double(sourceImage.size.width), height: Double(sourceImage.size.height)))
        return await IlluminatedPageRenderer.preparePreview(draft: draft, sourceImage: sourceImage, persist: false)
    }

    private func trim() {
        while prepared.count > 8 || prepared.values.reduce(0, { $0 + $1.cost }) > 48 * 1_024 * 1_024 {
            guard let key = order.first(where: { !activeKeys.contains($0) }) else { break }
            order.removeAll { $0 == key }
            prepared.removeValue(forKey: key)
        }
        if chosenIdentifiers.count > 256 {
            chosenIdentifiers = chosenIdentifiers.filter { prepared[$0.key] != nil || activeKeys.contains($0.key) }
            visitKeys = visitKeys.intersection(chosenIdentifiers.keys)
        }
        failedUntil = failedUntil.filter { $0.value > Date() }
        locallyUnavailableUntil = locallyUnavailableUntil.filter { $0.value > Date() }
    }
}

private struct FolioMediaView: View {
    let media: FolioMedia
    let accent: Color
    var fillsArtworkLeaf: Bool = false

    var body: some View {
        Group {
            switch media {
            case .placePlate(let leaf, _):
                MapPlateView(spec: leaf.plate, title: leaf.title)
            case .asset(let name, _):
                Image(name)
                    .resizable()
                    .scaledToFill()
            case .fittedAsset(let name, _):
                ZStack {
                    BookPalette.ink.opacity(fillsArtworkLeaf ? 0 : 0.04)
                    if let card = TarotDeck.card(assetName: name) {
                        TarotCardFace(card: card)
                            .padding(fillsArtworkLeaf ? 12 : 9)
                    } else {
                        Image(name)
                            .resizable()
                            .scaledToFit()
                            .padding(fillsArtworkLeaf ? 0 : 9)
                    }
                }
            case .file(let path, _):
                if let image = BookRenderedImageCache.shared.image(for: path) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    missingImage
                }
            case .fittedFile(let path, _):
                ZStack {
                    BookPalette.ink.opacity(fillsArtworkLeaf ? 0 : 0.04)
                    if let image = BookRenderedImageCache.shared.image(for: path) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .padding(fillsArtworkLeaf ? 0 : 9)
                    } else {
                        missingImage
                    }
                }
            case .photoLibrary(let identifier, _):
                FolioPhotoLibraryImage(identifier: identifier, accent: accent)
            case .fittedPhotoLibrary(let identifier, _):
                ZStack {
                    BookPalette.ink.opacity(0.04)
                    FolioPhotoLibraryImage(
                        identifier: identifier,
                        accent: accent,
                        contentMode: .fit
                    )
                    .padding(9)
                }
            case .illuminatedLibraryPhoto(
                let request,
                let fallbackDecoration,
                _
            ):
                FolioDeterministicLibraryIllumination(
                    request: request,
                    fallbackDecoration: fallbackDecoration,
                    accent: accent
                )
            case .illuminated(let draft, _):
                IlluminatedArtifactPreview(draft: draft)
            case .ephemera(let artifact):
                FolioEphemeraScrapView(artifact: artifact, accent: accent)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: fillsArtworkLeaf ? 0 : 7, style: .continuous))
        .overlay {
            if showsContainerBorder {
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .stroke(accent.opacity(0.30), lineWidth: 1)
            }
        }
        .accessibilityLabel(media.label)
    }

    private var showsContainerBorder: Bool {
        if fillsArtworkLeaf { return false }
        if case .illuminatedLibraryPhoto = media { return false }
        if case .ephemera = media { return false }
        return true
    }

    private var missingImage: some View {
        ZStack {
            BookPalette.paper.opacity(0.46)
            Image(systemName: "photo.on.rectangle.angled")
                .font(.title)
                .foregroundStyle(accent.opacity(0.58))
        }
    }
}

/// The share is no longer typeset as the leaf. It is a second piece of matter
/// lying on top of it, with a small, deterministic human imperfection and one
/// honest fastener.
private struct FolioEphemeraScrapView: View {
    let artifact: FolioEphemeraArtifact
    let accent: Color

    private var shape: DeckledPaperScrapShape {
        DeckledPaperScrapShape(seed: artifact.seed, amplitude: 1.7)
    }

    private var rotation: Double {
        let degrees = Double(abs(artifact.seed % 4)) * 0.45 + 0.65
        return artifact.seed.isMultiple(of: 2) ? degrees : -degrees
    }

    var body: some View {
        ZStack {
            shape.fill(paperGradient)

            Image("ParchmentFiber")
                .resizable()
                .scaledToFill()
                .opacity(artifact.kind == .image ? 0.08 : 0.18)
                .blendMode(.multiply)
                .allowsHitTesting(false)

            if artifact.kind == .text {
                linedPaper
            }

            content
                .bookInkEmergence(seed: "ephemera-\(artifact.id)", style: artifact.kind == .image ? .picture : .writing)
                .padding(.horizontal, 20)
                .padding(.vertical, 24)
        }
        .clipShape(shape)
        .overlay { shape.stroke(accent.opacity(0.30), lineWidth: 0.9) }
        .overlay(alignment: .top) { fastener }
        .rotationEffect(.degrees(rotation))
        .padding(10)
        .shadow(color: .black.opacity(0.28), radius: 9, x: 2, y: 7)
        .accessibilityLabel(artifact.label)
        .accessibilityHint("Double tap to slide this scrap out of the Book")
    }

    @ViewBuilder
    private var content: some View {
        if let imagePath = artifact.imagePath,
           let image = BookRenderedImageCache.shared.image(for: imagePath) {
            VStack(alignment: .leading, spacing: 10) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
                    .overlay {
                        Rectangle().stroke(BookPalette.ink.opacity(0.16), lineWidth: 0.8)
                    }

                Text(artifact.title)
                    .font(.system(.callout, design: .serif, weight: .semibold))
                    .foregroundStyle(BookPalette.ink.opacity(0.90))
                    .lineLimit(2)

                sourceLine
            }
        } else {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 7) {
                    Image(systemName: artifact.kind.symbolName)
                    Text(artifact.kind.title.uppercased())
                        .tracking(1.0)
                }
                .font(.system(size: 9, weight: .black, design: .serif))
                .foregroundStyle(accent.opacity(0.78))

                Text(artifact.title)
                    .font(.system(.title3, design: .serif, weight: .bold))
                    .foregroundStyle(BookPalette.ink)
                    .lineLimit(3)

                if !artifact.previewBody.isEmpty {
                    Text(artifact.previewBody)
                        .font(
                            artifact.kind == .link
                                ? .system(.body, design: .serif)
                                : .system(.body, design: .monospaced)
                        )
                        .foregroundStyle(BookPalette.ink.opacity(0.82))
                        .lineSpacing(4)
                        .lineLimit(8)
                }

                Spacer(minLength: 0)
                sourceLine
            }
        }
    }

    private var sourceLine: some View {
        Text("from \(artifact.sourceName)")
            .font(.system(size: 9, weight: .semibold, design: .serif))
            .foregroundStyle(BookPalette.ink.opacity(0.52))
            .lineLimit(1)
    }

    private var linedPaper: some View {
        GeometryReader { proxy in
            Path { path in
                for y in stride(from: CGFloat(42), through: proxy.size.height - 18, by: 23) {
                    path.move(to: CGPoint(x: 12, y: y))
                    path.addLine(to: CGPoint(x: proxy.size.width - 12, y: y))
                }
            }
            .stroke(accent.opacity(0.11), lineWidth: 0.7)
        }
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private var fastener: some View {
        if artifact.seed.isMultiple(of: 2) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(Color(red: 0.85, green: 0.79, blue: 0.60).opacity(0.62))
                .overlay {
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .stroke(BookPalette.ink.opacity(0.08), lineWidth: 0.7)
                }
                .frame(width: 76, height: 24)
                .rotationEffect(.degrees(-5))
                .offset(y: -7)
                .shadow(color: .black.opacity(0.10), radius: 2, y: 2)
        } else {
            Image(systemName: "paperclip")
                .font(.system(size: 34, weight: .light))
                .foregroundStyle(Color(red: 0.31, green: 0.28, blue: 0.24).opacity(0.76))
                .rotationEffect(.degrees(13))
                .offset(x: 72, y: -7)
                .shadow(color: .white.opacity(0.44), radius: 0.5, x: -1, y: -1)
        }
    }

    private var paperGradient: LinearGradient {
        let colors: [Color]
        switch artifact.kind {
        case .image:
            colors = [Color(red: 0.97, green: 0.95, blue: 0.90), Color(red: 0.86, green: 0.82, blue: 0.73)]
        case .link:
            colors = [Color(red: 0.93, green: 0.88, blue: 0.76), Color(red: 0.80, green: 0.70, blue: 0.54)]
        case .text:
            colors = [Color(red: 0.95, green: 0.93, blue: 0.82), Color(red: 0.82, green: 0.81, blue: 0.68)]
        case .file:
            colors = [Color(red: 0.91, green: 0.91, blue: 0.84), Color(red: 0.76, green: 0.79, blue: 0.70)]
        case .mixed:
            colors = [Color(red: 0.94, green: 0.88, blue: 0.80), Color(red: 0.80, green: 0.69, blue: 0.60)]
        }
        return LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

/// The Book lifts one thing out of the leaf and holds it close without turning
/// the reader out into a generic photo browser. The artifact stays exactly the
/// kind of thing it was on paper: an illuminated photograph remains
/// illuminated, handwriting remains live ink, and transparent marginalia gets
/// enough paper behind it to be seen.
private struct FolioExpandedArtifactView: View {
    let artifact: FolioInspectableArtifact

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var zoom: CGFloat = 1
    @State private var settledZoom: CGFloat = 1
    @State private var pan: CGSize = .zero
    @State private var settledPan: CGSize = .zero

    private let maximumZoom: CGFloat = 5

    private var isMagnified: Bool {
        zoom > 1.01 || abs(pan.width) > 0.5 || abs(pan.height) > 0.5
    }

    private var isReadingEphemera: Bool {
        if case .ephemera = artifact.content { return true }
        return false
    }

    var body: some View {
        GeometryReader { proxy in
            let viewport = CGSize(
                width: max(1, proxy.size.width - 28),
                height: max(1, proxy.size.height - 142)
            )

            ZStack {
                LinearGradient(
                    colors: [
                        Color.black,
                        BookPalette.nightPanel,
                        Color(red: 0.055, green: 0.045, blue: 0.065)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()

                if isReadingEphemera {
                    artifactSurface
                        .frame(width: viewport.width, height: viewport.height)
                        .accessibilityLabel(artifact.label)
                } else {
                    artifactSurface
                        .frame(width: viewport.width, height: viewport.height)
                        .scaleEffect(zoom)
                        .offset(pan)
                        .contentShape(Rectangle())
                        .gesture(inspectionGesture(viewport: viewport))
                        .onTapGesture(count: 2) {
                            toggleMagnification(viewport: viewport)
                        }
                        .accessibilityLabel(artifact.label)
                }
            }
            .overlay(alignment: .topTrailing) {
                closeButton
                    .padding(.top, 12)
                    .padding(.trailing, 14)
            }
            .overlay(alignment: .bottom) {
                if !isReadingEphemera {
                    Text(artifact.label)
                        .font(.system(.footnote, design: .serif, weight: .semibold))
                        .foregroundStyle(BookPalette.nightText.opacity(0.76))
                        .multilineTextAlignment(.center)
                        .lineLimit(2)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                        .background(BookPalette.nightPanel.opacity(0.88), in: Capsule())
                        .padding(.horizontal, 24)
                        .padding(.bottom, 16)
                        .allowsHitTesting(false)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if isMagnified {
                    resetButton
                        .padding(.trailing, 14)
                        .padding(.bottom, 72)
                        .transition(.opacity.combined(with: .scale(scale: 0.82)))
                }
            }
        }
        .statusBarHidden()
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder
    private var artifactSurface: some View {
        switch artifact.content {
        case .media(let media):
            FolioExpandedMediaView(media: media, accent: artifact.accent)
                .rotationEffect(.degrees(artifact.rotationDegrees))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .shadow(color: .black.opacity(0.46), radius: 22, y: 12)

        case .marginalia(let asset):
            expandedPaper {
                BookMarginaliaImage(assetName: asset.assetName)
                    .scaledToFit()
                    .colorMultiply(
                        asset.canTint && (asset.leafTraits?.tintStrength ?? 1) >= 0.5
                            ? artifact.accent
                            : .white
                    )
                    .saturation(saturation(for: asset))
                    .padding(36)
            }

        case .handwriting(let note):
            expandedPaper {
                Text(note)
                    .font(.system(size: 34, weight: .medium, design: .serif).italic())
                    .foregroundStyle(artifact.accent.opacity(0.94))
                    .multilineTextAlignment(.center)
                    .lineSpacing(6)
                    .minimumScaleFactor(0.58)
                    .padding(42)
            }

        case .ephemera(let ephemera):
            FolioExpandedEphemeraReader(artifact: ephemera, accent: artifact.accent)
        }
    }

    private func expandedPaper<Content: View>(
        @ViewBuilder content: () -> Content
    ) -> some View {
        ZStack {
            BookPalette.page
            Image("ParchmentFiber")
                .resizable()
                .scaledToFill()
                .opacity(0.17)
                .blendMode(.multiply)
                .allowsHitTesting(false)
            content()
        }
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(artifact.accent.opacity(0.28), lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.48), radius: 22, y: 12)
    }

    private var closeButton: some View {
        Button {
            BookFeedback.pressTick()
            dismiss()
        } label: {
            Image(systemName: "xmark")
                .font(.system(size: 14, weight: .black))
                .foregroundStyle(BookPalette.nightText)
                .frame(width: 44, height: 44)
                .background(BookPalette.nightPanel.opacity(0.92), in: Circle())
                .overlay {
                    Circle().stroke(BookPalette.lampGold.opacity(0.48), lineWidth: 1)
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Close full-screen artifact")
    }

    private var resetButton: some View {
        Button {
            BookFeedback.pressTick()
            resetTransform(animated: true)
        } label: {
            Image(systemName: "arrow.up.left.and.down.right.magnifyingglass")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(BookPalette.nightText)
                .frame(width: 44, height: 44)
                .background(BookPalette.nightPanel.opacity(0.90), in: Circle())
                .overlay {
                    Circle().stroke(BookPalette.lampGold.opacity(0.40), lineWidth: 1)
                }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Reset picture size")
    }

    private func inspectionGesture(
        viewport: CGSize
    ) -> some Gesture {
        MagnificationGesture()
            .onChanged { value in
                zoom = min(maximumZoom, max(1, settledZoom * value))
                pan = clampedPan(pan, viewport: viewport)
            }
            .onEnded { _ in
                settledZoom = zoom
                pan = clampedPan(pan, viewport: viewport)
                settledPan = pan
            }
            .simultaneously(with:
                DragGesture(minimumDistance: 12)
                    .onChanged { value in
                        guard zoom > 1.01 else { return }
                        pan = clampedPan(
                            CGSize(
                                width: settledPan.width + value.translation.width,
                                height: settledPan.height + value.translation.height
                            ),
                            viewport: viewport
                        )
                    }
                    .onEnded { _ in
                        pan = clampedPan(pan, viewport: viewport)
                        settledPan = pan
                    }
            )
    }

    private func clampedPan(_ proposed: CGSize, viewport: CGSize) -> CGSize {
        let maximumX = max(0, (viewport.width * zoom - viewport.width) / 2)
        let maximumY = max(0, (viewport.height * zoom - viewport.height) / 2)
        return CGSize(
            width: min(maximumX, max(-maximumX, proposed.width)),
            height: min(maximumY, max(-maximumY, proposed.height))
        )
    }

    private func toggleMagnification(viewport: CGSize) {
        if isMagnified {
            resetTransform(animated: true)
            return
        }
        let changes = {
            zoom = 2
            settledZoom = 2
            pan = clampedPan(.zero, viewport: viewport)
            settledPan = pan
        }
        if reduceMotion {
            changes()
        } else {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.84), changes)
        }
    }

    private func resetTransform(animated: Bool) {
        let changes = {
            zoom = 1
            settledZoom = 1
            pan = .zero
            settledPan = .zero
        }
        if reduceMotion || !animated {
            changes()
        } else {
            withAnimation(.spring(response: 0.30, dampingFraction: 0.86), changes)
        }
    }

    private func saturation(for asset: IlluminationAsset) -> Double {
        switch asset.leafTraits?.semanticRole {
        case .watercolor: return 0.94
        case .botanical, .portrait: return 0.82
        case .fieldNote, .scribble: return 0.64
        default: return 0.72
        }
    }
}

private struct FolioExpandedEphemeraReader: View {
    let artifact: FolioEphemeraArtifact
    let accent: Color

    private var shape: DeckledPaperScrapShape {
        DeckledPaperScrapShape(seed: artifact.seed, amplitude: 2.1)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(systemName: artifact.kind.symbolName)
                    Text(artifact.kind.title.uppercased())
                        .tracking(1.2)
                    Spacer(minLength: 12)
                    Text("from \(artifact.sourceName)")
                        .foregroundStyle(BookPalette.ink.opacity(0.52))
                        .lineLimit(1)
                }
                .font(.system(size: 10, weight: .black, design: .serif))
                .foregroundStyle(accent.opacity(0.82))

                Text(artifact.title)
                    .font(.system(.title, design: .serif, weight: .bold))
                    .foregroundStyle(BookPalette.ink)
                    .fixedSize(horizontal: false, vertical: true)

                if let imagePath = artifact.imagePath,
                   let image = BookRenderedImageCache.shared.image(for: imagePath) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity)
                        .overlay {
                            Rectangle().stroke(BookPalette.ink.opacity(0.16), lineWidth: 0.8)
                        }
                        .shadow(color: .black.opacity(0.14), radius: 5, y: 3)
                }

                if !artifact.previewBody.isEmpty {
                    Text(artifact.previewBody)
                        .font(.system(.body, design: .serif))
                        .foregroundStyle(BookPalette.ink.opacity(0.90))
                        .lineSpacing(6)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if let urlString = artifact.urlString,
                   let url = URL(string: urlString),
                   ["http", "https"].contains(url.scheme?.lowercased() ?? "") {
                    Link(destination: url) {
                        Label("Open the original", systemImage: "arrow.up.right.square")
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                    .font(.callout.weight(.bold))
                    .foregroundStyle(accent)
                    .padding(13)
                    .background(accent.opacity(0.09), in: RoundedRectangle(cornerRadius: 8))
                }

                ForEach(artifact.attachments) { attachment in
                    Link(destination: URL(fileURLWithPath: attachment.filePath)) {
                        Label(
                            attachment.originalFilename?.nonEmpty ?? "Open attachment",
                            systemImage: attachment.kind == "image" ? "photo" : "doc"
                        )
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                    .font(.callout.weight(.semibold))
                    .foregroundStyle(accent)
                    .padding(13)
                    .background(BookPalette.ink.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
                }

                Text("It was loose. I caught it.")
                    .font(.system(.footnote, design: .serif).italic())
                    .foregroundStyle(BookPalette.ink.opacity(0.48))
                    .padding(.top, 4)
            }
            .padding(.horizontal, 30)
            .padding(.vertical, 34)
        }
        .background {
            ZStack {
                shape.fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.96, green: 0.92, blue: 0.82),
                            Color(red: 0.82, green: 0.75, blue: 0.62)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                Image("ParchmentFiber")
                    .resizable()
                    .scaledToFill()
                    .opacity(0.16)
                    .blendMode(.multiply)
                    .clipShape(shape)
            }
        }
        .clipShape(shape)
        .overlay { shape.stroke(accent.opacity(0.30), lineWidth: 1) }
        .shadow(color: .black.opacity(0.48), radius: 22, y: 12)
        .padding(4)
    }
}

private struct FolioExpandedMediaView: View {
    let media: FolioMedia
    let accent: Color

    var body: some View {
        ZStack {
            BookPalette.page.opacity(0.96)

            switch media {
            case .placePlate(let leaf, _):
                VStack(spacing: 10) {
                    MapPlateView(spec: leaf.plate, title: leaf.title)
                    Text(leaf.line)
                        .font(.system(size: 12, design: .serif))
                        .italic()
                        .foregroundStyle(BookPalette.ink.opacity(0.72))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(14)
            case .asset(let name, _), .fittedAsset(let name, _):
                if let card = TarotDeck.card(assetName: name) {
                    TarotCardFace(card: card)
                        .padding(10)
                } else {
                    Image(name)
                        .resizable()
                        .scaledToFit()
                        .padding(10)
                }

            case .file(let path, _), .fittedFile(let path, _):
                if let image = BookRenderedImageCache.shared.image(for: path) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                } else {
                    missingImage
                }

            case .photoLibrary(let identifier, _),
                 .fittedPhotoLibrary(let identifier, _):
                FolioPhotoLibraryImage(
                    identifier: identifier,
                    accent: accent,
                    contentMode: .fit,
                    targetSize: CGSize(width: 2_400, height: 2_400)
                )

            case .illuminatedLibraryPhoto(
                let request,
                let fallbackDecoration,
                _
            ):
                FolioDeterministicLibraryIllumination(
                    request: request,
                    fallbackDecoration: fallbackDecoration,
                    accent: accent
                )

            case .illuminated(let draft, _):
                IlluminatedArtifactPreview(draft: draft)

            case .ephemera(let artifact):
                FolioExpandedEphemeraReader(artifact: artifact, accent: accent)
            }
        }
        .accessibilityLabel(media.label)
        .environment(\.folioPhotoIsVisible, true)
    }

    private var missingImage: some View {
        ZStack {
            BookPalette.paper.opacity(0.46)
            Image(systemName: "photo.on.rectangle.angled")
                .font(.largeTitle)
                .foregroundStyle(accent.opacity(0.58))
        }
    }
}

/// A real illuminated composition around a library photograph. The boundary
/// and photo identifier choose its template furniture deterministically; the
/// photograph is never described, classified, captioned, or handed to Gemma.
private struct FolioDeterministicLibraryIllumination: View {
    let request: FolioPreparedIlluminationRequest
    let fallbackDecoration: LeafDecorationRecipe
    let accent: Color
    @ObservedObject private var preparedIlluminations = FolioPreparedIlluminationStore.shared
    @Environment(\.bookLeafInkArrival) private var inkArrival
    @Environment(\.folioPhotoIsVisible) private var isPhotoVisible

    var body: some View {
        Group {
            if let image = preparedIlluminations.image(for: request) {
                // One decoded composition owns the same emergence as an
                // illustration: photograph, frame, scraps and handwriting.
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .bookInkEmergence(seed: request.key, style: .picture)
                    .environment(\.bookLeafInkArrival,
                        preparedIlluminations.arrival(for: request, leafArrival: inkArrival))
            } else {
                FolioIlluminationDecorationFallback(
                    recipe: fallbackDecoration,
                    accent: accent
                )
            }
        }
        .task(id: "\(isPhotoVisible)|\(preparedIlluminations.identifier(for: request) ?? "")") {
            if isPhotoVisible { preparedIlluminations.recordVisible(request) }
        }
    }
}

/// The photo compositor can fail when an iCloud item is unavailable, Photos
/// permission changes, or preview rendering cannot finish. In that case use
/// the same semantically selected cabinet marks that a marginalia plate would
/// have received; do not manufacture a second, empty piece of paper.
private struct FolioIlluminationDecorationFallback: View {
    let recipe: LeafDecorationRecipe
    let accent: Color

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            ZStack {
                if let primary = recipe.primaryAsset {
                    FolioMarginaliaAssetMark(
                        asset: primary,
                        accent: accent,
                        frame: CGRect(
                            x: size.width * 0.12,
                            y: size.height * 0.08,
                            width: size.width * 0.76,
                            height: size.height * 0.62
                        ),
                        opacity: 1,
                        rotation: fallbackRotation(salt: 3) * 0.4
                    )
                }

                if let secondary = recipe.secondaryAsset {
                    let side = min(size.width, size.height) * 0.24
                    FolioMarginaliaAssetMark(
                        asset: secondary,
                        accent: accent,
                        frame: CGRect(
                            x: size.width * 0.08,
                            y: size.height * 0.70,
                            width: side,
                            height: side
                        ),
                        opacity: 1,
                        rotation: fallbackRotation(salt: 11)
                    )
                }

                if let note = recipe.handwrittenSnippet?.text.nonEmpty {
                    Text(note)
                        .font(FolioInkRole.handwritten.swiftUIFont(pointSize: 14))
                        .foregroundStyle(accent.opacity(0.86))
                        .multilineTextAlignment(.center)
                        .lineSpacing(1)
                        .frame(width: size.width * 0.44)
                        .rotationEffect(.degrees(fallbackRotation(salt: 17) * 0.5))
                        .position(x: size.width * 0.70, y: size.height * 0.82)
                }

                if recipe.primaryAsset == nil,
                   recipe.secondaryAsset == nil,
                   recipe.handwrittenSnippet?.text.nonEmpty == nil {
                    Image(systemName: "sparkles")
                        .font(.title2)
                        .foregroundStyle(accent.opacity(0.54))
                }
            }
        }
        .accessibilityHidden(true)
    }

    private func fallbackRotation(salt: Int) -> Double {
        Double(Int(UInt(bitPattern: recipe.seed &+ salt) % 9) - 4)
    }
}

private struct FolioPhotoLibraryImage: View {
    let identifier: String
    let accent: Color
    var contentMode: ContentMode = .fill
    var targetSize = CGSize(width: 1_200, height: 1_200)
    @State private var image: UIImage?

    var body: some View {
        Group {
            if let image {
                if contentMode == .fit {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                } else {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                }
            } else {
                ZStack {
                    BookPalette.paper.opacity(0.46)
                    Image(systemName: "photo.on.rectangle.angled")
                        .font(.title)
                        .foregroundStyle(accent.opacity(0.58))
                }
            }
        }
        .task(id: identifier) {
            guard image == nil,
                  let asset = PHAsset.fetchAssets(
                    withLocalIdentifiers: [identifier],
                    options: nil
                  ).firstObject else { return }
            let options = PHImageRequestOptions()
            options.deliveryMode = .highQualityFormat
            options.resizeMode = .fast
            options.isNetworkAccessAllowed = true
            PHImageManager.default().requestImage(
                for: asset,
                targetSize: targetSize,
                contentMode: contentMode == .fit ? .aspectFit : .aspectFill,
                options: options
            ) { loaded, _ in
                guard let loaded else { return }
                DispatchQueue.main.async { image = loaded }
            }
        }
    }
}

// MARK: - Reduced Motion pager

private struct FolioStillPager: View {
    let leaves: [FolioLeaf]
    let photosAreVisible: Bool
    @Binding var currentLeafID: String?
    let interactionStore: FolioInteractionStore
    let isBusy: (SurfacePage) -> Bool
    let isRetiring: (SurfacePage) -> Bool
    let animatesArrival: (SurfacePage) -> Bool
    let selectedSurfaceID: String?
    let onOpen: (SurfacePage) -> Void
    /// What this Page can do on its own leaf. Empty for most Pages, which is the
    /// point: a Page earns a printed control by being worth one.
    /// How full the moon is tonight, 0...1.
    var moonlight: Double = 0
    var leafActions: (SurfacePage) -> [FolioLeafAction] = { _ in [] }
    var onLeafAction: (SurfacePage, FolioLeafAction.Kind) -> Void = { _, _ in }
    var endLeafControls: (SurfacePage, FolioPageControlActions) -> AnyView = { _, _ in AnyView(EmptyView()) }
    var endLeafControlsRevision: Int = 0
    let onKeep: (SurfacePage, String, [BookPageMediaAsset]) -> FolioLeafKeepDisposition
    let onDismiss: (SurfacePage) -> Void
    let savedRibbons: [SavedPageRibbon]
    let onPlaceRibbon: (SurfacePage, String, Int, Int?) -> Void
    let onLiftRibbon: (String) -> Void
    let onExploreDeeper: () -> Void
    let onReturnToStart: () -> Void
    var onOpenInterleafSource: (String) -> Void = { _ in }
    let onInspectArtifact: (FolioInspectableArtifact) -> Void

    private var currentIndex: Int {
        guard let currentLeafID,
              let index = leaves.firstIndex(where: { $0.id == currentLeafID }) else { return 0 }
        return index
    }

    var body: some View {
        ZStack {
            if leaves.indices.contains(currentIndex) {
                let leaf = leaves[currentIndex]
                let leafIndex = currentIndex
                let isCurrent = true
                Group {
                    if leaf.isEnding {
                        FolioEndLeaf(
                            onExploreDeeper: onExploreDeeper,
                            onReturnToStart: onReturnToStart
                        )
                    } else {
                        FolioLeafPage(
                            leaf: leaf,
                            interactionStore: interactionStore,
                            canGoBackward: leafIndex > 0,
                            canGoForward: leafIndex + 1 < leaves.count,
                            isBusy: !leaf.isInterstitial && isBusy(leaf.surface),
                            isRetiring: !leaf.isInterstitial && isRetiring(leaf.surface),
                            animatesArrival: leaf.isFirstDocumentLeaf && !leaf.isInterstitial && animatesArrival(leaf.surface),
                            isSelected: !leaf.isInterstitial && selectedSurfaceID == leaf.documentID,
                            isInkVisible: isCurrent,
                            canRecordPhotoVisibility: photosAreVisible,
                            onOpen: { onOpen(leaf.surface) },
                            moonlight: moonlight,
                            actions: leaf.isInterstitial ? [] : leafActions(leaf.surface),
                            onAction: { onLeafAction(leaf.surface, $0) },
                            endLeafControls: endLeafControls,
                            onResolveControls: { advanceAfterResolution(of: leaf.documentID) },
                            onUnfoldControls: onOpen,
                            onRestartControls: { restartControls(for: leaf.documentID) },
                            onKeep: { input, media in
                                let disposition = onKeep(leaf.surface, input, media)
                                if disposition == .saving, !leaf.keepNeedsAuthoredContinuation {
                                    advanceAfterResolution(of: leaf.documentID)
                                }
                                return disposition
                            },
                            onDismiss: {
                                advanceAfterResolution(of: leaf.documentID)
                                onDismiss(leaf.surface)
                            },
                            isRibbonHere: savedRibbons.contains { $0.marks(documentID: leaf.documentID, textRange: leaf.textRange) },
                            onToggleRibbon: {
                                if savedRibbons.contains { $0.marks(documentID: leaf.documentID, textRange: leaf.textRange) } {
                                    onLiftRibbon(leaf.documentID)
                                } else {
                                    onPlaceRibbon(
                                        leaf.surface,
                                        leaf.documentID,
                                        leaf.textRange.lowerBound, nil
                                    )
                                }
                            },
                            onNavigate: move,
                            onOpenInterleafSource: onOpenInterleafSource,
                            onInspectArtifact: onInspectArtifact
                        )
                    }
                }
                .id(leaf.id)
                .transition(.opacity)
            }
        }
        .animation(BookMotion.pageTurn(true), value: currentLeafID)
    }

    private func move(_ delta: Int) {
        let next = currentIndex + delta
        guard leaves.indices.contains(next) else { return }
        currentLeafID = leaves[next].id
    }

    private func restartControls(for documentID: String) {
        guard let first = leaves.first(where: { $0.documentID == documentID && $0.interactionKind == .pageControls }) else { return }
        currentLeafID = first.id
        interactionStore.restartControls(for: documentID)
    }

    private func advanceAfterResolution(of documentID: String) {
        // Return from the Keep/dismiss callback before publishing navigation.
        // These callbacks can still hold the Book's large root view on stack.
        DispatchQueue.main.async {
            guard let next = FolioLeaf.preparedSuccessor(
                after: documentID, currentLeafID: currentLeafID, in: leaves
            ) else { return }
            var transaction = Transaction(animation: nil)
            transaction.disablesAnimations = true
            withTransaction(transaction) { currentLeafID = next.id }
        }
    }
}

// MARK: - Interactive native page curl

/// `UIPageViewController` supplies the finger-following paper curl used by
/// Apple's book readers. SwiftUI still owns every leaf and all actions.
private struct FolioCurlPager: UIViewControllerRepresentable {
    let leaves: [FolioLeaf]
    let photosAreVisible: Bool
    /// The size of one leaf. In a spread the pager is two of these wide.
    let pageSize: CGSize
    /// The Book lies open across two leaves on a middle spine, the way it does
    /// on a wide iPad. Fixed for the life of the controller: UIKit takes the
    /// spine location only at creation, so the folio gives a spread pager its
    /// own identity.
    var isSpread: Bool = false
    @Binding var currentLeafID: String?
    let interactionStore: FolioInteractionStore
    let isBusy: (SurfacePage) -> Bool
    let isRetiring: (SurfacePage) -> Bool
    let animatesArrival: (SurfacePage) -> Bool
    let selectedSurfaceID: String?
    let onOpen: (SurfacePage) -> Void
    /// What this Page can do on its own leaf. Empty for most Pages, which is the
    /// point: a Page earns a printed control by being worth one.
    /// How full the moon is tonight, 0...1.
    var moonlight: Double = 0
    var leafActions: (SurfacePage) -> [FolioLeafAction] = { _ in [] }
    var onLeafAction: (SurfacePage, FolioLeafAction.Kind) -> Void = { _, _ in }
    var endLeafControls: (SurfacePage, FolioPageControlActions) -> AnyView = { _, _ in AnyView(EmptyView()) }
    var endLeafControlsRevision: Int = 0
    let onKeep: (SurfacePage, String, [BookPageMediaAsset]) -> FolioLeafKeepDisposition
    let onDismiss: (SurfacePage) -> Void
    let savedRibbons: [SavedPageRibbon]
    let onPlaceRibbon: (SurfacePage, String, Int, Int?) -> Void
    let onLiftRibbon: (String) -> Void
    let onExploreDeeper: () -> Void
    let onReturnToStart: () -> Void
    var onOpenInterleafSource: (String) -> Void = { _ in }
    let onInspectArtifact: (FolioInspectableArtifact) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIViewController(context: Context) -> UIPageViewController {
        let controller = UIPageViewController(
            transitionStyle: .pageCurl,
            navigationOrientation: .horizontal,
            options: isSpread ? [.spineLocation: UIPageViewController.SpineLocation.mid.rawValue] : nil
        )
        // A middle spine needs both faces of every sheet, and in a spread both
        // faces are real leaves: the back of the sheet being turned is the
        // next left-hand page. Nothing is ever a blank reverse.
        controller.isDoubleSided = isSpread
        controller.dataSource = context.coordinator
        controller.delegate = context.coordinator
        controller.view.backgroundColor = .clear
        controller.view.directionalLayoutMargins = .zero
        controller.view.preservesSuperviewLayoutMargins = false
        controller.view.insetsLayoutMarginsFromSafeArea = false
        // Page curl owns an internal transition view. Left unclipped, its
        // dimmed paper backside paints a tall translucent strip behind the
        // fore-edge bookmarks even after the turn has settled.
        controller.view.clipsToBounds = true
        context.coordinator.synchronize(controller)
        return controller
    }

    /// Exactly the paper it was given. Left to size itself, a page
    /// controller with a middle spine grew wider than the block: the clip hid
    /// the overhang, but it still took every touch over the fore-edge seals
    /// beside the spread.
    func sizeThatFits(
        _ proposal: ProposedViewSize,
        uiViewController: UIPageViewController,
        context: Context
    ) -> CGSize? {
        CGSize(
            width: proposal.width ?? pageSize.width * (isSpread ? 2 : 1),
            height: proposal.height ?? pageSize.height
        )
    }

    func updateUIViewController(
        _ uiViewController: UIPageViewController,
        context: Context
    ) {
        context.coordinator.parent = self
        context.coordinator.synchronize(uiViewController)
    }

    @MainActor
    final class Coordinator: NSObject, UIPageViewControllerDataSource, UIPageViewControllerDelegate {
        var parent: FolioCurlPager
        private var hosts: [String: UIHostingController<AnyView>] = [:]
        private var knownLeafIDs: [String] = []
        private var knownPageSize: CGSize = .zero
        private var hasInstalledLeaf = false
        private var isTransitioning = false
        private var hostPresentationSignatures: [String: Int] = [:]
        private var neighborPreparationTicket = 0
        private var neighborPreparationTask: Task<Void, Never>?
        private var resolutionTargetID: String?

        init(parent: FolioCurlPager) {
            self.parent = parent
        }

        deinit { neighborPreparationTask?.cancel() }

        func synchronize(_ controller: UIPageViewController) {
            guard !isTransitioning else { return }

            let nextLeafIDs = parent.leaves.map(\.id)
            let leavesChanged = nextLeafIDs != knownLeafIDs
            let paperSizeChanged = abs(knownPageSize.width - parent.pageSize.width) > 0.5
                || abs(knownPageSize.height - parent.pageSize.height) > 0.5
            knownLeafIDs = nextLeafIDs
            knownPageSize = parent.pageSize
            if paperSizeChanged {
                // A host created for the old paper size can remain installed
                // inside UIPageViewController even after SwiftUI has narrowed
                // the Book. Recreate it rather than letting the curl retain an
                // invisible old canvas that clips every Page family alike.
                hosts.removeAll()
                hostPresentationSignatures.removeAll()
                neighborPreparationTicket &+= 1
                neighborPreparationTask?.cancel()
                hasInstalledLeaf = false
            } else if leavesChanged {
                let retainedIDs = Set(nextLeafIDs)
                hosts = hosts.filter { retainedIDs.contains($0.key) }
                hostPresentationSignatures = hostPresentationSignatures.filter {
                    retainedIDs.contains($0.key)
                }
            }

            guard !parent.leaves.isEmpty else {
                neighborPreparationTask?.cancel()
                controller.setViewControllers(
                    nil,
                    direction: .forward,
                    animated: false,
                    completion: nil
                )
                hasInstalledLeaf = false
                return
            }

            let requestedID = parent.currentLeafID.flatMap { requested in
                parent.leaves.contains(where: { $0.id == requested }) ? requested : nil
            } ?? parent.leaves[0].id
            guard let requestedIndex = index(of: requestedID) else { return }
            // A spread is named by its left-hand leaf. Asking for a right-hand
            // leaf opens the Book to the spread it is on.
            let targetIndex = parent.isSpread ? requestedIndex - requestedIndex % 2 : requestedIndex
            let targetID = parent.leaves[targetIndex].id
            let isResolutionHandoff = resolutionTargetID == targetID
            resolutionTargetID = nil

            // After the paper changes size the visible controller is one of the
            // discarded hosts, still laid out for the old paper. It names the
            // right leaf, so it must not count as already installed — that is
            // how a turned iPad kept its portrait leaf, clipped, until the
            // reader turned a page.
            if hasInstalledLeaf,
               let visible = controller.viewControllers?.first,
               leafID(for: visible) == targetID {
                refreshHost(for: targetID)
                if parent.isSpread, targetIndex + 1 < parent.leaves.count {
                    refreshHost(for: parent.leaves[targetIndex + 1].id)
                }
                prepareNeighborHosts(around: targetID)
                return
            }

            let visibleIndex = controller.viewControllers?.first
                .flatMap(leafID(for:))
                .flatMap(index(of:))
            let direction: UIPageViewController.NavigationDirection =
                (visibleIndex ?? targetIndex) <= targetIndex ? .forward : .reverse
            let animated = !isResolutionHandoff && hasInstalledLeaf && !leavesChanged
            let target = host(for: targetID)
            var spread: [UIViewController] = [target]
            if parent.isSpread {
                spread.append(
                    targetIndex + 1 < parent.leaves.count
                        ? host(for: parent.leaves[targetIndex + 1].id)
                        : blankVerso()
                )
            }
            if animated { isTransitioning = true }
            controller.setViewControllers(
                spread,
                direction: direction,
                animated: animated,
                completion: { [weak self, weak controller] _ in
                    guard let self else { return }
                    self.isTransitioning = false
                    guard let controller else { return }
                    DispatchQueue.main.async { [weak self, weak controller] in
                        guard let self, let controller else { return }
                        self.synchronize(controller)
                    }
                }
            )
            hasInstalledLeaf = true
            prepareNeighborHosts(around: targetID)
        }

        private func advanceAfterResolution(of documentID: String) {
            // A Keep callback must not replace its own UIKit host while that
            // callback (and the ink submission task) is still unwinding. Match
            // the deferred boundary used by the physical-curl delegate above.
            DispatchQueue.main.async { [weak self] in
                guard let self, !self.isTransitioning,
                      let next = FolioLeaf.preparedSuccessor(
                        after: documentID, currentLeafID: self.parent.currentLeafID,
                        in: self.parent.leaves, isSpread: self.parent.isSpread
                      ), let nextIndex = self.index(of: next.id) else { return }
                let targetIndex = self.parent.isSpread ? nextIndex - nextIndex % 2 : nextIndex
                self.resolutionTargetID = self.parent.leaves[targetIndex].id
                var transaction = Transaction(animation: nil)
                transaction.disablesAnimations = true
                withTransaction(transaction) { self.parent.currentLeafID = next.id }
                // updateUIViewController owns host installation. Do not call
                // synchronize/setViewControllers recursively from this action.
            }
        }

        func pageViewController(
            _ pageViewController: UIPageViewController,
            viewControllerBefore viewController: UIViewController
        ) -> UIViewController? {
            guard let currentIndex = faceIndex(of: viewController),
                  currentIndex > 0 else { return nil }
            return preparedHost(for: parent.leaves[currentIndex - 1].id)
        }

        func pageViewController(
            _ pageViewController: UIPageViewController,
            viewControllerAfter viewController: UIViewController
        ) -> UIViewController? {
            guard let currentIndex = faceIndex(of: viewController) else { return nil }
            guard currentIndex + 1 < parent.leaves.count else {
                // The last sheet can have nothing on its right-hand side. A
                // nil there would refuse the turn that reaches it, so the
                // final left-hand leaf faces blank paper instead. A nil after
                // a right-hand page is the real end of the block.
                guard parent.isSpread,
                      currentIndex < parent.leaves.count,
                      currentIndex.isMultiple(of: 2) else { return nil }
                return blankVerso()
            }
            return preparedHost(for: parent.leaves[currentIndex + 1].id)
        }

        /// Where a face sits in the block. The blank that ends an odd spread
        /// stands one past the last leaf.
        private func faceIndex(of controller: UIViewController) -> Int? {
            if let blank, controller === blank { return parent.leaves.count }
            return leafID(for: controller).flatMap(index(of:))
        }

        private var blank: UIHostingController<AnyView>?

        private func blankVerso() -> UIHostingController<AnyView> {
            if let blank, blank.preferredContentSize == parent.pageSize { return blank }
            let host = UIHostingController(rootView: AnyView(
                FolioHostedPaperRoot(pageSize: parent.pageSize) {
                    FolioBlankLeaf()
                }
            ))
            configure(host)
            blank = host
            return host
        }

        func pageViewController(
            _ pageViewController: UIPageViewController,
            willTransitionTo pendingViewControllers: [UIViewController]
        ) {
            isTransitioning = true
            neighborPreparationTask?.cancel()
            // The finger has lifted a corner: the leaf answers with a two-note
            // step up (or down, turning back). Programmatic moves carry their own
            // cues, so only the physical curl speaks here.
            if let pendingIndex = pendingViewControllers.first.flatMap(faceIndex(of:)),
               let visibleIndex = pageViewController.viewControllers?.first
                   .flatMap(faceIndex(of:)) {
                BookSoundBank.pageTurn(forward: pendingIndex > visibleIndex)
            }
        }

        func pageViewController(
            _ pageViewController: UIPageViewController,
            didFinishAnimating finished: Bool,
            previousViewControllers: [UIViewController],
            transitionCompleted completed: Bool
        ) {
            isTransitioning = false
            let settledLeafID = completed
                ? pageViewController.viewControllers?.first.flatMap(leafID(for:))
                : nil
            // UIKit has already completed the physical curl. Publish the
            // reading position — or restore a cancelled curl — after its
            // delegate stack returns so the SwiftUI representable cannot
            // update itself recursively inside either path.
            DispatchQueue.main.async { [weak self, weak pageViewController] in
                guard let self, let pageViewController else { return }
                if let settledLeafID {
                    self.parent.currentLeafID = settledLeafID
                }
                self.synchronize(pageViewController)
            }
        }

        private func host(for leafID: String) -> UIHostingController<AnyView> {
            let signature = presentationSignature(for: leafID)
            if let host = hosts[leafID] {
                if hostPresentationSignatures[leafID] != signature {
                    host.rootView = rootView(for: leafID)
                    hostPresentationSignatures[leafID] = signature
                }
                return host
            }
            let host = UIHostingController(rootView: rootView(for: leafID))
            configure(host)
            hosts[leafID] = host
            hostPresentationSignatures[leafID] = signature
            return host
        }

        /// The data-source callback is part of the live finger gesture. A host
        /// prepared after the prior settled frame is already current, so return
        /// it directly without hashing metadata or rebuilding its root there.
        private func preparedHost(for leafID: String) -> UIHostingController<AnyView> {
            hosts[leafID] ?? host(for: leafID)
        }

        private func configure(_ host: UIHostingController<AnyView>) {
            host.preferredContentSize = parent.pageSize
            host.additionalSafeAreaInsets = .zero
            host.view.backgroundColor = .clear
            host.view.clipsToBounds = true
            host.view.directionalLayoutMargins = .zero
            host.view.preservesSuperviewLayoutMargins = false
            host.view.insetsLayoutMarginsFromSafeArea = false
        }

        private func refreshHost(for leafID: String) {
            guard hosts[leafID] != nil else { return }
            _ = host(for: leafID)
        }

        /// UIKit asks its data source for the neighboring controller as the
        /// finger first catches the paper. Prepare those two hosts just after
        /// the settled frame so that request does not construct a SwiftUI leaf
        /// during the opening millimetres of the curl.
        private func prepareNeighborHosts(around leafID: String) {
            neighborPreparationTicket &+= 1
            neighborPreparationTask?.cancel()
            let ticket = neighborPreparationTicket
            neighborPreparationTask = Task { @MainActor [weak self] in
                do { try await Task.sleep(for: .milliseconds(90)) }
                catch { return }
                guard let self,
                      !Task.isCancelled,
                      ticket == self.neighborPreparationTicket,
                      !self.isTransitioning,
                      let index = self.index(of: leafID) else { return }
                // A spread turns a sheet: two leaves on each side are what the
                // finger can reach.
                let reach = self.parent.isSpread ? [-2, -1, 2, 3] : [-1, 1]
                var preparationIDs: [String] = []
                for offset in reach where self.parent.leaves.indices.contains(index + offset) {
                    preparationIDs.append(self.parent.leaves[index + offset].id)
                }
                // Keep/Rip removes a whole logical Page, so its destination
                // lies beyond the intervening boundary leaf, not just one curl
                // away. Prepare that host while the reader is still here.
                if let next = FolioLeaf.preparedSuccessor(
                    after: self.parent.leaves[index].documentID,
                    currentLeafID: leafID,
                    in: self.parent.leaves,
                    isSpread: self.parent.isSpread
                ), let nextIndex = self.index(of: next.id) {
                    let first = self.parent.isSpread ? nextIndex - nextIndex % 2 : nextIndex
                    preparationIDs.append(self.parent.leaves[first].id)
                    if self.parent.isSpread, self.parent.leaves.indices.contains(first + 1) {
                        preparationIDs.append(self.parent.leaves[first + 1].id)
                    }
                }
                var preparedIDs = Set<String>()
                for preparationID in preparationIDs where preparedIDs.insert(preparationID).inserted {
                    guard !Task.isCancelled, ticket == self.neighborPreparationTicket,
                          !self.isTransitioning else { return }
                    if let target = self.index(of: preparationID) {
                        let paths = self.parent.leaves[target].fragments.compactMap { fragment -> String? in
                            guard case .image(let media) = fragment.content else { return nil }
                            switch media {
                            case .file(let path, _), .fittedFile(let path, _): return path
                            case .ephemera(let artifact): return artifact.imagePath
                            default: return nil
                            }
                        }
                        await BookRenderedImageCache.shared.prepare(paths)
                    }
                    guard !Task.isCancelled, ticket == self.neighborPreparationTicket,
                          !self.isTransitioning else { return }
                    _ = self.host(for: preparationID)
                    // This is speculative work. Give drawing and a new finger
                    // gesture a turn before constructing another SwiftUI host.
                    do { try await Task.sleep(for: .milliseconds(16)) }
                    catch { return }
                }
            }
        }

        /// Closures are refreshed through the coordinator and always read its
        /// latest parent. Rebuild a hosted leaf only when something the leaf
        /// actually renders changed, rather than whenever an unrelated menu or
        /// home overlay caused the representable to update.
        private func presentationSignature(for leafID: String) -> Int {
            guard let leafIndex = index(of: leafID) else { return 0 }
            let leaf = parent.leaves[leafIndex]
            var hasher = Hasher()
            // A leaf changes sides when one before it leaves the block.
            hasher.combine(parent.isSpread && leafIndex.isMultiple(of: 2))
            hasher.combine(leaf.id)
            hasher.combine(inkIsVisible(for: leafID))
            hasher.combine(parent.photosAreVisible)
            hasher.combine(leaf.documentID)
            // A boundary can keep its id while a source is removed or a map's
            // reason changes. Refresh its hosted content and source menu too.
            switch leaf.interstitialKind {
            case .quotation(let text): hasher.combine(text)
            case .placePlate(let place): hasher.combine(place)
            case .illustration(let name): hasher.combine(name)
            case .libraryPhoto(let request): hasher.combine(request.key)
            default: break
            }
            hasher.combine(leaf.globalLeafIndex)
            hasher.combine(leaf.globalLeafCount)
            hasher.combine(leaf.documentLeafIndex)
            hasher.combine(leaf.documentLeafCount)
            hasher.combine(leaf.surface.id)
            hasher.combine(leaf.surface.type)
            hasher.combine(leaf.surface.prompt)
            hasher.combine(leaf.surface.detail)
            hasher.combine(leaf.surface.payload.headline)
            hasher.combine(leaf.surface.payload.body)
            hasher.combine(leaf.surface.pagesRisingReadingBody)
            for pair in leaf.surface.payload.metadata.sorted(by: { $0.key < $1.key }) {
                hasher.combine(pair.key)
                hasher.combine(pair.value)
            }
            hasher.combine(!leaf.isInterstitial && parent.isBusy(leaf.surface))
            hasher.combine(!leaf.isInterstitial && parent.isRetiring(leaf.surface))
            hasher.combine(!leaf.isInterstitial && parent.animatesArrival(leaf.surface))
            hasher.combine(!leaf.isInterstitial && parent.selectedSurfaceID == leaf.documentID)
            hasher.combine(Int((parent.moonlight * 1_000).rounded()))
            if leaf.interactionKind == .pageControls {
                hasher.combine(parent.endLeafControlsRevision)
            }
            hasher.combine(parent.savedRibbons.contains { $0.marks(documentID: leaf.documentID, textRange: leaf.textRange) })
            for action in leaf.isInterstitial ? [] : parent.leafActions(leaf.surface) {
                hasher.combine(action.kind.rawValue)
                hasher.combine(action.title)
                hasher.combine(action.systemImage)
                hasher.combine(action.detail)
                hasher.combine(action.isBusy)
                hasher.combine(action.progress)
            }
            return hasher.finalize()
        }

        private func inkIsVisible(for leafID: String) -> Bool {
            guard let leafIndex = index(of: leafID) else { return false }
            let requested = parent.currentLeafID.flatMap(index(of:)) ?? 0
            let first = parent.isSpread ? requested - requested % 2 : requested
            return leafIndex == first || (parent.isSpread && leafIndex == first + 1)
        }

        private func rootView(for leafID: String) -> AnyView {
            guard let leafIndex = index(of: leafID) else { return AnyView(EmptyView()) }
            let leaf = parent.leaves[leafIndex]
            let isVerso = parent.isSpread && leafIndex.isMultiple(of: 2)

            if leaf.isEnding {
                return AnyView(FolioHostedPaperRoot(pageSize: parent.pageSize) {
                    FolioEndLeaf(
                        onExploreDeeper: { [weak self] in self?.parent.onExploreDeeper() },
                        onReturnToStart: { [weak self] in self?.parent.onReturnToStart() }
                    )
                }
                .environment(\.folioLeafIsVerso, isVerso))
            }

            return AnyView(FolioHostedPaperRoot(pageSize: parent.pageSize) {
                FolioLeafPage(
                    leaf: leaf,
                    interactionStore: parent.interactionStore,
                    canGoBackward: leafIndex > 0,
                    canGoForward: leafIndex + 1 < parent.leaves.count,
                    isBusy: !leaf.isInterstitial && parent.isBusy(leaf.surface),
                    isRetiring: !leaf.isInterstitial && parent.isRetiring(leaf.surface),
                    animatesArrival: leaf.isFirstDocumentLeaf && !leaf.isInterstitial && parent.animatesArrival(leaf.surface),
                    isSelected: !leaf.isInterstitial && parent.selectedSurfaceID == leaf.documentID,
                    isInkVisible: inkIsVisible(for: leafID),
                    canRecordPhotoVisibility: parent.photosAreVisible,
                    onOpen: { [weak self] in self?.parent.onOpen(leaf.surface) },
                    moonlight: parent.moonlight,
                    actions: leaf.isInterstitial ? [] : parent.leafActions(leaf.surface),
                    onAction: { [weak self] kind in self?.parent.onLeafAction(leaf.surface, kind) },
                    endLeafControls: parent.endLeafControls,
                    onResolveControls: { [weak self] in
                        self?.advanceAfterResolution(of: leaf.documentID)
                    },
                    onUnfoldControls: { [weak self] surface in self?.parent.onOpen(surface) },
                    onRestartControls: { [weak self] in
                        guard let self, let index = self.parent.leaves.firstIndex(where: {
                            $0.documentID == leaf.documentID && $0.interactionKind == .pageControls
                        }) else { return }
                        let target = self.parent.isSpread ? index - index % 2 : index
                        self.parent.currentLeafID = self.parent.leaves[target].id
                        self.parent.interactionStore.restartControls(for: leaf.documentID)
                    },
                    onKeep: { [weak self, keep = parent.onKeep] input, media in
                        // A confirmed Keep outlives this curl coordinator if
                        // the Reader changes tabs while their ink is sinking.
                        let disposition = keep(leaf.surface, input, media)
                        if disposition == .saving, !leaf.keepNeedsAuthoredContinuation {
                            self?.advanceAfterResolution(of: leaf.documentID)
                        }
                        return disposition
                    },
                    onDismiss: { [weak self, dismiss = parent.onDismiss] in
                        self?.advanceAfterResolution(of: leaf.documentID)
                        dismiss(leaf.surface)
                    },
                    isRibbonHere: parent.savedRibbons.contains { $0.marks(documentID: leaf.documentID, textRange: leaf.textRange) },
                    onToggleRibbon: { [weak self] in
                        guard let self else { return }
                        if self.parent.savedRibbons.contains { $0.marks(documentID: leaf.documentID, textRange: leaf.textRange) } {
                            self.parent.onLiftRibbon(leaf.documentID)
                        } else {
                            self.parent.onPlaceRibbon(
                                leaf.surface,
                                leaf.documentID,
                                leaf.textRange.lowerBound, nil
                            )
                        }
                    },
                    onNavigate: { [weak self] delta in self?.move(from: leafID, by: delta) },
                    onOpenInterleafSource: { [weak self] pageID in
                        self?.parent.onOpenInterleafSource(pageID)
                    },
                    onInspectArtifact: { [weak self] artifact in
                        self?.parent.onInspectArtifact(artifact)
                    }
                )
            }
            .environment(\.folioLeafIsVerso, isVerso))
        }

        private func move(from leafID: String, by delta: Int) {
            guard let currentIndex = index(of: leafID) else { return }
            // In a spread a turn is a whole sheet: two leaves on from the
            // left-hand page, whichever of the pair asked.
            let nextIndex = parent.isSpread
                ? currentIndex - currentIndex % 2 + delta * 2
                : currentIndex + delta
            guard parent.leaves.indices.contains(nextIndex) else { return }
            parent.currentLeafID = parent.leaves[nextIndex].id
        }

        private func index(of leafID: String) -> Int? {
            parent.leaves.firstIndex(where: { $0.id == leafID })
        }

        private func leafID(for controller: UIViewController) -> String? {
            hosts.first(where: { $0.value === controller })?.key
        }
    }
}

/// `UIPageViewController` sometimes keeps a transition canvas wider than its
/// representable after a curl or a parent-width change. A fixed-size SwiftUI
/// root is centered in that canvas by default, leaving the visible paper to
/// show only its middle. Anchor the measured paper at the transition origin;
/// the outer folio supplies the rounded clip and no hidden width can become
/// part of typesetting again.
private struct FolioHostedPaperRoot<Paper: View>: View {
    let pageSize: CGSize
    let paper: Paper

    init(pageSize: CGSize, @ViewBuilder paper: () -> Paper) {
        self.pageSize = pageSize
        self.paper = paper()
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            paper
                .frame(width: pageSize.width, height: pageSize.height)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .ignoresSafeArea()
    }
}

private extension ContentSizeCategory {
    var isFolioAccessibilityCategory: Bool {
        switch self {
        case .accessibilityMedium, .accessibilityLarge, .accessibilityExtraLarge,
             .accessibilityExtraExtraLarge, .accessibilityExtraExtraExtraLarge:
            return true
        default:
            return false
        }
    }

    var uiContentSizeCategory: UIContentSizeCategory {
        switch self {
        case .extraSmall: return .extraSmall
        case .small: return .small
        case .medium: return .medium
        case .large: return .large
        case .extraLarge: return .extraLarge
        case .extraExtraLarge: return .extraExtraLarge
        case .extraExtraExtraLarge: return .extraExtraExtraLarge
        case .accessibilityMedium: return .accessibilityMedium
        case .accessibilityLarge: return .accessibilityLarge
        case .accessibilityExtraLarge: return .accessibilityExtraLarge
        case .accessibilityExtraExtraLarge: return .accessibilityExtraExtraLarge
        case .accessibilityExtraExtraExtraLarge: return .accessibilityExtraExtraExtraLarge
        @unknown default: return .large
        }
    }
}

extension SurfacePage {
    /// Bound paper previews activities, while Keep always retains the full text.
    var pagesRisingLeafBody: String {
        guard !pagesRisingNeedsUserInitiatedGeneration,
              leafPresentation == .activityPreview else { return pagesRisingReadingBody }
        return leafActivityPreview(from: pagesRisingReadingBody)
    }
}


extension String {
    /// A privacy badge worth printing on a leaf. "Public reference" is the
    /// curator's bookkeeping for lore the Book carries, not something a
    /// reader needs warning about, so it never prints.
    var readerFacingPrivacyLabel: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed.lowercased() != "public reference" else { return nil }
        return trimmed.capitalized
    }
}
