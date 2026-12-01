import SwiftUI

enum Theme {
    enum Spacing {
        static let xxs: CGFloat = 2
        static let xs: CGFloat = 4
        static let sm: CGFloat = 6
        static let md: CGFloat = 8
        static let lg: CGFloat = 10
        static let xl: CGFloat = 12
        static let dialogInset: CGFloat = 18
        static let xxl: CGFloat = 20
        static let xxxl: CGFloat = 28
        static let sectionHeaderBottom: CGFloat = 4
        static let followTailSlack: CGFloat = 44
        static let sectionSpacing: CGFloat = 12
        static let emojiSectionSpacing: CGFloat = 14
    }

    enum Radius {
        static let panel: CGFloat = 26
        static let row: CGFloat = 10
        static let formField: CGFloat = 10
        static let emojiCell: CGFloat = 12
        static let menu: CGFloat = 6
        static let menuRow: CGFloat = 10
        static let barControl: CGFloat = 8
        static let menuPanel: CGFloat = 16
        static let dialogSymbol: CGFloat = 16
        static let dialog: CGFloat = 20
        static let thumbnail: CGFloat = 6
        static let glyph: CGFloat = 2
        static let card: CGFloat = 10
        static let roomCard: CGFloat = 16
        static let keyCap: CGFloat = 6
        static let recorderKeyCap: CGFloat = 4
        static let tooltip: CGFloat = 8
        static let switcherPanel: CGFloat = 28
        static let switcherSelection: CGFloat = 18
        static let switcherThumbnail: CGFloat = 12
        static let loupe: CGFloat = 8
    }

    enum Size {
        static let panelWidth: CGFloat = 750
        static let panelHeight: CGFloat = 475
        static let noteWindow = CGSize(width: 440, height: 180)
        static let noteWindowMaxHeight: CGFloat = 860
        static let noteEditorInset: CGFloat = 16
        static let noteEditorTopInset: CGFloat = 6
        static let noteSearchHeight: CGFloat = 34
        static let noteSwitcher = CGSize(width: 300, height: 240)
        static let noteSwitcherEmptyHeight: CGFloat = 96
        static let noteSwitcherDrop: CGFloat = 56
        static let noteHeadingMenu = CGSize(
            width: 220, height: menuRowHeight * 4 + menuRowSpacing * 3 + Spacing.sm * 2)
        static let noteFooterHeight: CGFloat = 28
        static let noteTitlebar: CGFloat = 52
        static let noteTitleInset: CGFloat = 120
        static let noteTrafficLightInset: CGFloat = 20
        static let paletteTopMarginFraction: CGFloat = 0.18
        /// The search row; padded alike above and below, it is the compact bar's whole height.
        static let headerHeight: CGFloat = 36
        static let headerIconSlot: CGFloat = 22
        static let searchFieldMinWidth: CGFloat = 60
        static let headerPadding: CGFloat = 10
        static let compactHeight: CGFloat = headerHeight + headerPadding * 2
        static let paletteGlassOutset: CGFloat = 4
        static let paletteSnapDistance: CGFloat = 8
        static let paletteMinimumVisible: CGFloat = 44
        static let dropGuideDash: CGFloat = 8
        static let dropGuideGap: CGFloat = 12
        static let dropGuideWidth: CGFloat = 2
        static let dropGuideCombinedFlashTolerance: CGFloat = 6
        static let dropGuideFadeThreshold: CGFloat = 36
        static let dropGuideFadeDistance: CGFloat = 180
        static let bottomBarHeight: CGFloat = 52
        /// The unit a form's text area counts its minimum height in, so it scales with the interface.
        static let textAreaUnit: CGFloat = 44
        static let barButtonHeight: CGFloat = 28
        static let rowIcon: CGFloat = 24
        static let resultRowIcon: CGFloat = 26
        static let colorDot: CGFloat = 8
        static let keyCap: CGFloat = 18
        static let recorderKeyCap: CGFloat = 16
        static let shortcutRecorder: CGFloat = 120
        static let shortcutPopoverLine: CGFloat = 14
        static let shortcutPopover = CGSize(
            width: 176,
            height: Spacing.sm * 2 + heroKeyCap + Spacing.sm + shortcutPopoverLine * 2 + Spacing.sm
                + compactKeyCap + calloutCaretHeight)
        static let calloutCaretWidth: CGFloat = 15
        static let calloutCaretHeight: CGFloat = 7
        static let calloutCaretTip: CGFloat = 2.5
        static let compactKeyCap: CGFloat = 15
        static let heroKeyCap: CGFloat = 22
        static let menuButton: CGFloat = 36
        static let noteGlyph: CGFloat = 16
        static let noteEmptyGlyph: CGFloat = 28
        static let hairline: CGFloat = 1
        static let markdownListMarker: CGFloat = 20
        static let markdownQuoteBar: CGFloat = 2
        static let dropHintStroke: CGFloat = 2
        static let checkbox: CGFloat = 16
        static let clipboardListWidth: CGFloat = 290
        static let emojiGridInset: CGFloat = 16
        static let emojiCell: CGFloat = 56
        static let formMenuMinimumWidth: CGFloat = 200
        static let formMenuExtraRowsHeight: CGFloat = 20
        static let formFieldFocusStroke: CGFloat = 2
        static let actionMenuWidth: CGFloat = 320
        static let clipboardFilterMenuWidth: CGFloat = 200
        static let fileSearchFilterMenuWidth: CGFloat = 200
        static let emojiCategoryMenuWidth: CGFloat = 220
        static let menuRowHeight: CGFloat = menuIcon + Spacing.md * 2
        static let menuRowSpacing: CGFloat = 1
        static let menuSectionHeader: CGFloat = 16
        static let menuVisibleRows: CGFloat = 5.5
        static var menuRowsMaxHeight: CGFloat {
            (menuVisibleRows * (menuRowHeight + menuRowSpacing)).rounded()
        }
        static let menuIcon: CGFloat = 20
        static let clipboardMediaHeight: CGFloat = 260
        static let clipboardPreviewPixel: CGFloat = 900
        static let previewAspectRatio: CGFloat = 16 / 9
        static let settingsWindow = CGSize(width: 900, height: 700)
        static let settingsSidebar: CGFloat = 232
        static let settingsDetailMinimum: CGFloat = 420
        static let settingsRowIcon: CGFloat = 20
        static let settingsRowButton: CGFloat = 24
        static let settingsSidebarGlyph: CGFloat = 14
        static let settingsControlHeight: CGFloat = 28
        static let emojiSkinToneGlyph: CGFloat = 13
        static let emojiSettingsGridPreview: CGFloat = 72
        static let layoutEditorSheet = CGSize(width: 900, height: 660)
        static let layoutInspectorColumn: CGFloat = 300
        static let layoutEntryPopover: CGFloat = 260
        static let layoutPreviewIcon: CGFloat = 22
        static let layoutDisplayTab: CGFloat = 24
        static let layoutControlHeight: CGFloat = 28
        static let layoutFieldUnit: CGFloat = 16
        static let layoutPositionGlyph = CGSize(width: 26, height: 19)
        static let layoutPositionStroke: CGFloat = 1.5
        static let layoutPositionCell: CGFloat = 34
        static let editorSheetWidth: CGFloat = 480
        static let hudMaxWidth: CGFloat = 420
        static let hudEdgeOffset: CGFloat = 48
        static let dialogCompactWidth: CGFloat = 290
        static let dialogWidth: CGFloat = 420
        static let dialogTextHeight: CGFloat = 180
        static let dialogButtonHeight: CGFloat = menuButton - 2
        static let dialogSymbol: CGFloat = 28
        static let dialogSymbolContainer: CGFloat = 52
        static let dialogIcon: CGFloat = 32
        static let cameraStage = CGSize(width: 560, height: 315)
        static let hudWidth: CGFloat = 200
        static let hudHeight: CGFloat = 100
        static let volumeTrackHeight: CGFloat = 6
        static let volumeReadout: CGFloat = 38
        static let roomCardTitleBar: CGFloat = 40
        static let roomCardStroke: CGFloat = 2
        static let roomCardShadowRadius: CGFloat = 24
        static let roomCardShadowOffset: CGFloat = 8
        static let roomCardDot: CGFloat = 8
        static let roomCardIcon: CGFloat = 64
        static let roomCardIconLarge: CGFloat = 96
        static let roomCardIconMinHeight: CGFloat = 160
        static let roomCardLargeIconMinSide: CGFloat = 320
        static let switcherThumbnail = CGSize(width: 312, height: 195)
        static let switcherBadgeIcon: CGFloat = 28
        static let switcherBadgeInset: CGFloat = 6
        static let switcherPlaceholderIcon: CGFloat = 96
        static let switcherSelectionInset: CGFloat = 5
        static let switcherGap: CGFloat = 10
        static let switcherPadding: CGFloat = 10
        static let switcherSelectionStroke: CGFloat = 1.5
        static let switcherScreenFraction = CGSize(width: 0.92, height: 0.85)
        static let switcherMinimumScale: CGFloat = 0.5
        static let captureBorder: CGFloat = 1
        static let captureHandle: CGFloat = 8
        static let captureHandleRim: CGFloat = 1.5
        static let captureHandleReach: CGFloat = 6
        static let captureClickSlop: CGFloat = 3
        static let loupeCell: CGFloat = 8
        static let loupeCaption: CGFloat = 36
        static let loupeOffset: CGFloat = 20
        static let pinMinimum: CGFloat = 40
    }

    enum Markup {
        static let strokes: [CGFloat] = [2, 4, 8, 14]
        static let highlighters: [CGFloat] = [8, 14, 20, 30]
        static let highlighterOpacity: CGFloat = 0.5
        static let textSizes: [CGFloat] = [14, 20, 28]
        static let brushes: [CGFloat] = [12, 24, 40]
        static let stepInset: CGFloat = 5
        static let mosaicBlock: CGFloat = 10
        static let blurBlock: CGFloat = 4
        static let hitSlop: CGFloat = 4
        static let dragSlop: CGFloat = 3
        static let selectionDash: [CGFloat] = [4, 3]
        static let selectionOutset: CGFloat = 4
        static let swatch: CGFloat = 14
        static let levelDots: [CGFloat] = [4, 7, 10]
        static let widthDots: [CGFloat] = [3, 5, 8, 12]
        static let chromeScale: CGFloat = 1.25
        static let scrollStatusWidth: CGFloat = 140
        static let recordingStatusWidth: CGFloat = 72
        static let recordingDot: CGFloat = 8
        static let recordingPickerCard = CGSize(width: 220, height: 138)
        static let recordingPickerColumns = 4
        static let recordingPickerIcon: CGFloat = 16
        static let levelText: [CGFloat] = [10, 13, 16]
        static let keyHint: CGFloat = 8
    }

    enum Duration {
        static let messageHUD: TimeInterval = 2.4
        static let volumeHUD: TimeInterval = 1.6
        static let enter: TimeInterval = 0.18
        static let exit: TimeInterval = 0.12
        static let dialogEnter: TimeInterval = 0.12
        static let dialogExit: TimeInterval = 0.10
        static let tooltip: TimeInterval = 0.15
        static let dropGuide: TimeInterval = 0.24
        static let tooltipDelay: TimeInterval = 0.4
        static let hover: TimeInterval = 0.12
        static let menuChevron: TimeInterval = 0.34
        static let copyFeedback: TimeInterval = 1.2
        static let settingsReveal: TimeInterval = 0.28
        static let settingsFlash: TimeInterval = 2.0
        static let settingsFlashOut: TimeInterval = 0.6
        static let roomGlide: TimeInterval = 0.32
        static let roomCardEnter: TimeInterval = 0.2
        static let roomCardExit: TimeInterval = 0.18
        static let roomSettle: TimeInterval = 0.25
    }

    enum RoomMotion {
        static let glide = Animation.timingCurve(0.2, 0, 0, 1, duration: Theme.Duration.roomGlide)
    }

    enum CompactBarMotion {
        /// Under the 10pt gap, so resting buttons stand apart and only moving ones fuse.
        static let blend: CGFloat = 8
        /// Parked inside the capsule's end this small, so each button pinches out of it.
        static let parkedScale: CGFloat = 0.36
        /// One button after another, beaded off the capsule.
        static let stagger: TimeInterval = 0.055
        /// A summon lands first; the buttons extrude once the window has arrived.
        static let revealDelay: TimeInterval = 0.12
        /// The glyph surfaces once its glass has formed, and blurs in rather than popping.
        static let glyphDelay: TimeInterval = 0.24
        static let glyphFade: TimeInterval = 0.16
        static let glyphBlur: CGFloat = 4
        /// Past the window's own close animation, so parking the buttons is never seen.
        static let parkAfterHide: TimeInterval = 0.3
        /// The capsule undershoots as it shortens, then settles.
        static let capsule = Animation.spring(response: 0.44, dampingFraction: 0.62)
        /// The buttons barely overshoot: the last rests on the window's edge, which would clip it.
        static let button = Animation.spring(response: 0.44, dampingFraction: 0.86)
    }

    enum MenuMotion {
        static let chevronAnimation = Animation.timingCurve(
            0.16, 1, 0.3, 1, duration: Theme.Duration.menuChevron)
    }

    enum SlotChordMotion {
        static let reveal = Animation.easeOut(duration: 0.15)
    }

    enum Typography {
        static let searchFieldSize: CGFloat = 20
        static let searchField = Font.system(size: searchFieldSize, weight: .regular)
        /// `NSFont` is not `Sendable`, hence the isolation; every reader is a view anyway.
        @MainActor static let searchFieldNSFont = NSFont.systemFont(
            ofSize: searchFieldSize, weight: .regular)
        static let headerIconSize: CGFloat = 18
        static let headerIcon = Font.system(size: headerIconSize, weight: .medium)
        static let rowTitle = Font.body
        static let rowTrailing = Font.callout
        static let sectionHeader = Font.subheadline.weight(.medium)
        static let panelTitle = Font.headline
        static let calcResult = Font.title
        static let keyCap = Font.caption
        static let compactKeyCap = Font.caption2
        static let heroKeyCap = Font.body
        static let code = Font.system(.callout, design: .monospaced)
        static let bar = Font.callout.weight(.medium)
        static let disclosure = Font.caption.weight(.semibold)
        static let menuRow = Font.body
        static let menuIcon = Font.body
        static let menuSymbolSize: CGFloat = 14
        static let menuSymbolWeight = Font.Weight.medium
        static let noteTitle = Font.headline
    }

    enum Onboarding {
        static let inset: CGFloat = 36
        static let setupWidth: CGFloat = 460
        static let importOptionsWidth: CGFloat = 552
        static let passphraseWidth: CGFloat = 196
        static let fileCardInset: CGFloat = 16
        static let fileGlyphSize: CGFloat = 24
        static let compactSetupHeight: CGFloat = 340
        static let setupIconSize: CGFloat = 60
        static let importItemPadding: CGFloat = 5
        static let titleSize: CGFloat = 42
        static let stepTitleSize: CGFloat = 34
        static let markSize: CGFloat = 84
        static let carouselWidth: CGFloat = 576
        static let featureIconSize: CGFloat = 37
        static let featureSymbolSize: CGFloat = 14
        static let featureIconEdgeRadius: CGFloat = 14
        static let carouselFade: Gradient = {
            let leading = (0...6).map { index in
                let progress = Double(index) / 6
                return Gradient.Stop(
                    color: .black.opacity(progress * progress * (3 - 2 * progress)),
                    location: progress * 0.22)
            }
            let trailing = leading.reversed().map {
                Gradient.Stop(color: $0.color, location: 1 - $0.location)
            }
            return Gradient(stops: leading + trailing)
        }()
        static let carouselSpeed: CGFloat = 13
        static let revealDuration = 1.2
        static let revealBackdropDelay = revealDuration * 0.50
        static let revealShadowDelay = 0.64
        static let revealFeather: CGFloat = 480
        static let shortcutConfirmationDuration = 0.44
        static let pageTravel: CGFloat = 48
        static let pageMotion = Animation.smooth(duration: 0.28, extraBounce: 0)

        static let night = Color(red: 0.038, green: 0.025, blue: 0.072)
        static let importItemSelectedFill = Colors.brand.opacity(0.28)
        static let featureIconFill = Colors.brand.opacity(0.14)
        static let emblemInk = Colors.brand.mix(with: .primary, by: 0.40)
        static let featureIconTopEdge = RadialGradient(
            colors: [emblemInk.opacity(0.34), .clear],
            center: .top, startRadius: 0, endRadius: featureIconEdgeRadius)
        static let featureIconBottomEdge = RadialGradient(
            colors: [emblemInk.opacity(0.20), .clear],
            center: .bottom, startRadius: 0, endRadius: featureIconEdgeRadius)
        static let fileCardFill = Colors.cardFill.opacity(0.74)
        static let returnKeyBorder = Color.white.opacity(0.45)
        /// "↵" falls back to a face that seats high, so it drops as it does in `KeyCapChip`.
        static let returnGlyphDrop: CGFloat = 1.1

        /// The shortcut step's keys, in fractions of one key's height so every fitted size matches.
        enum Keycap {
            static let size: CGFloat = 92
            static let compactScale: CGFloat = 0.72
            static let smallestScale: CGFloat = 0.52
            static let gap: CGFloat = 0.15
            static let cornerRadius: CGFloat = 0.14
            static let labelledWidth: CGFloat = 1.22
            static let spaceWidth: CGFloat = 3
            static let horizontalInset: CGFloat = 0.15
            static let verticalInset: CGFloat = 0.14
            static let symbolSize: CGFloat = 0.21
            static let legendSize: CGFloat = 0.17
            static let glyphSize: CGFloat = 0.26
            static let nameSize: CGFloat = 0.2
            static let glyphMinimumScale: CGFloat = 0.65
            static let plusSize: CGFloat = 0.16
            static let unboundOpacity = 0.55
            static let glowReach: CGFloat = 0.6
            static let edgeWidth: CGFloat = 0.5
            static let pressDepth: CGFloat = 1
            static let pressedRimOpacity = 0.5
            static let contactShadow = Shadow(radius: 1, offset: 1)
            static let pressedContactShadow = Shadow(radius: 0.5, offset: 0.5)
            static let ambientShadow = Shadow(radius: 7, offset: 4)
            static let pressedAmbientShadow = Shadow(radius: 2, offset: 1)
            static let press = Animation.easeOut(duration: 0.06)
            static let release = Animation.spring(duration: 0.2, bounce: 0.2)

            struct Shadow {
                let radius: CGFloat
                let offset: CGFloat
            }

            static let face = Colors.adaptive(
                dark: .srgbInk(0.125, alpha: 0.78), light: .srgbInk(1, alpha: 1))
            static let pressedFace = Colors.adaptive(
                dark: .srgbInk(0.09, alpha: 0.78), light: .srgbInk(0.955, alpha: 1))
            static let pressedTint = Colors.adaptive(
                dark: NSColor(Colors.brand).withAlphaComponent(0.16),
                light: NSColor(Colors.brand).withAlphaComponent(0.07))
            static let sheen = LinearGradient(
                colors: [
                    Colors.adaptive(dark: .srgbInk(1, alpha: 0.045), light: .srgbInk(1, alpha: 0)),
                    Colors.adaptive(dark: .srgbInk(1, alpha: 0), light: .srgbInk(0, alpha: 0.025))
                ], startPoint: .top, endPoint: .bottom)
            static let glow = Colors.adaptive(dark: .srgbInk(1, alpha: 0.055), light: .srgbInk(1, alpha: 0))
            static let rim = LinearGradient(
                stops: [
                    .init(
                        color: Colors.adaptive(dark: .srgbInk(1, alpha: 0.2), light: .srgbInk(1, alpha: 1)),
                        location: 0),
                    .init(
                        color: Colors.adaptive(
                            dark: .srgbInk(1, alpha: 0.05), light: .srgbInk(1, alpha: 0.6)),
                        location: 0.18),
                    .init(
                        color: Colors.adaptive(dark: .srgbInk(1, alpha: 0.015), light: .srgbInk(1, alpha: 0)),
                        location: 0.6),
                    .init(
                        color: Colors.adaptive(dark: .srgbInk(1, alpha: 0.03), light: .srgbInk(1, alpha: 0)),
                        location: 1)
                ], startPoint: .top, endPoint: .bottom)
            static let edge = Colors.adaptive(dark: .srgbInk(0, alpha: 0.85), light: .srgbInk(0, alpha: 0.11))
            static let contactShadowColor = Colors.adaptive(
                dark: .srgbInk(0, alpha: 0.5), light: .srgbInk(0, alpha: 0.12))
            static let ambientShadowColor = Colors.adaptive(
                dark: .srgbInk(0, alpha: 0.35), light: .srgbInk(0, alpha: 0.08))
            static let ink = Colors.adaptive(dark: .srgbInk(0.88, alpha: 1), light: .srgbInk(0.26, alpha: 1))
            static let pressedInk = Colors.adaptive(
                dark: .srgbInk(1, alpha: 1), light: .srgbInk(0.1, alpha: 1))
        }

        enum Notice {
            static let width: CGFloat = 480
            /// Held even while no card shows, so the keys never move when one appears.
            static let reservedHeight: CGFloat = 72
            static let cornerRadius: CGFloat = 12
            static let horizontalInset: CGFloat = 16
            static let verticalInset: CGFloat = 14
            static let fill = Colors.adaptive(dark: .srgbInk(1, alpha: 0.05), light: .srgbInk(0, alpha: 0.04))
            static let stroke = Colors.adaptive(
                dark: .srgbInk(1, alpha: 0.06), light: .srgbInk(0, alpha: 0.06))
            static let strokeWidth: CGFloat = 0.5
            static let disabledOpacity = 0.5
            static let buttonHeight: CGFloat = 28
            static let buttonInset: CGFloat = 14
            static let buttonFill = Colors.adaptive(
                dark: .srgbInk(1, alpha: 0.12), light: .srgbInk(0, alpha: 0.07))
            static let buttonHover = Colors.adaptive(
                dark: .srgbInk(1, alpha: 0.16), light: .srgbInk(0, alpha: 0.1))
            static let buttonPressed = Colors.adaptive(
                dark: .srgbInk(1, alpha: 0.2), light: .srgbInk(0, alpha: 0.13))
        }

        enum Intro {
            static let duration = 3.16
            static let markSize: CGFloat = 96
            static let frameInterval = 1.0 / 60
            static let dimDuration = 1.30
            static let dimOpacity = 0.94
            static let violetDelay = 0.14
            static let violetDuration = 1.32
            static let violetCurve = UnitCurve.bezier(
                startControlPoint: .init(x: 0.16, y: 0), endControlPoint: .init(x: 0.35, y: 1))
            /// In screen diagonals, so the glow reaches every corner of any display.
            static let violetRadius: CGFloat = 0.57
            static let violetCenterOpacity = 0.40
            static let violetMidOpacity = 0.18
            static let grainOpacity = 0.055
            static let zoomDelay = 0.99
            static let zoomDuration = 1.41
            /// The mark starts this many screen diagonals tall, so the zoom opens inside it.
            static let zoomReach: CGFloat = 4.4
            static let markFadeStart = 0.48
            static let markFadeLength = 0.44
            static let liftDelay = 0.09
            static let liftCurve = UnitCurve.bezier(
                startControlPoint: .init(x: 0.72, y: 0), endControlPoint: .init(x: 0.28, y: 1))
        }
    }

    enum Colors {
        static func adaptive(dark: NSColor, light: NSColor) -> Color {
            Color(nsColor: NSColor(name: nil) { $0.isDark ? dark : light })
        }

        static func ramp(dark: Double, light: Double) -> Color {
            adaptive(dark: .srgbInk(1, alpha: dark), light: .srgbInk(0, alpha: light))
        }

        static let panelScrim = adaptive(dark: .srgbInk(0, alpha: 0.40), light: .srgbInk(1, alpha: 0.55))
        static let dialogDimming = adaptive(
            dark: .srgbInk(0, alpha: 0.34), light: .srgbInk(0, alpha: 0.34))
        static let tooltipShadow = adaptive(
            dark: .srgbInk(0, alpha: 0.18), light: .srgbInk(0, alpha: 0.18))

        static let selection = ramp(dark: 0.10, light: 0.09)
        static let rowHover = ramp(dark: 0.05, light: 0.045)
        static let emojiCell = ramp(dark: 0.045, light: 0.04)
        static let emojiHoverBorder = ramp(dark: 0.42, light: 0.34)
        static let emojiSelectionBorder = ramp(dark: 0.92, light: 0.72)
        static let emojiInnerBorder = adaptive(
            dark: .srgbInk(0, alpha: 0.72), light: .srgbInk(1, alpha: 0.72))
        static let menuHover = ramp(dark: 0.10, light: 0.09)
        static let separator = ramp(dark: 0.10, light: 0.12)
        static let controlSurface = ramp(dark: 0.10, light: 0.08)
        static let controlHover = ramp(dark: 0.16, light: 0.14)
        static let controlPressed = ramp(dark: 0.24, light: 0.20)
        static let compactShortcutSelectionTint = adaptive(
            dark: .srgbInk(0.55, alpha: 1), light: .srgbInk(0, alpha: 0.40))
        static let compactShortcutSelectedInk = adaptive(
            dark: .srgbInk(1, alpha: 1), light: .srgbInk(1, alpha: 1))
        static let border = ramp(dark: 0.20, light: 0.18)
        static let textPrimary = ramp(dark: 1.0, light: 1.0)
        static let textSecondary = ramp(dark: 0.60, light: 0.60)
        static let textTertiary = ramp(dark: 0.40, light: 0.42)
        static let menuSymbol = ramp(dark: 0.70, light: 0.70)
        static let noteText = ramp(dark: 0.90, light: 0.85)
        static let iconPlaceholder = ramp(dark: 0.06, light: 0.06)
        static let cardFill = ramp(dark: 0.05, light: 0.04)
        static let cardStroke = ramp(dark: 0.10, light: 0.10)
        static let switcherSelection = ramp(dark: 0.14, light: 0.12)
        static let switcherSelectionRim = ramp(dark: 0.50, light: 0.55)
        static let layoutPreviewWindow = adaptive(
            dark: .srgbInk(1, alpha: 0.22), light: .srgbInk(1, alpha: 0.28))
        static let layoutPreviewWindowSelected = adaptive(
            dark: .srgbInk(1, alpha: 0.38), light: .srgbInk(1, alpha: 0.44))
        static let layoutPreviewGround = adaptive(
            dark: .srgbInk(0, alpha: 0.55), light: .srgbInk(0, alpha: 0.50))
        static let roomPreviewDim = adaptive(
            dark: .srgbInk(0, alpha: 0.18), light: .srgbInk(0, alpha: 0.18))
        static let roomCardFill = adaptive(
            dark: .srgbInk(0.16, alpha: 0.94), light: .srgbInk(0.98, alpha: 0.94))
        static let roomCardStroke = Color.accentColor
        static let roomCardShadow = adaptive(
            dark: .srgbInk(0, alpha: 0.25), light: .srgbInk(0, alpha: 0.25))
        static let roomCardDot = ramp(dark: 0.25, light: 0.25)
        static let searchFlash = Color.accentColor.opacity(0.35)
        static let checkerLight = Color(nsColor: .srgbInk(1, alpha: 0.22))
        static let checkerDark = Color(nsColor: .srgbInk(0, alpha: 0.22))
        static let brand = Color(red: 0.525, green: 0.231, blue: 1.0)
        static let brandHighlight = Color(red: 0.87, green: 0.79, blue: 1)
        static let brandCanvas = adaptive(
            dark: NSColor(srgbRed: 0.051, green: 0.044, blue: 0.073, alpha: 1),
            light: .windowBackgroundColor)
        static let dropGuide = ramp(dark: 0.35, light: 0.35)
        static let dropGuideArmed = Color.blue
        static let primaryAction = Color.blue
        static let destructive = Color.red
        static let success = Color.green
        static let warning = Color.orange
        static let progress = Color.blue
        static let captureDim = Color(nsColor: .srgbInk(0, alpha: 0.45))
        static let captureHandleRim = Color(nsColor: .srgbInk(1, alpha: 1))
        static let captureMarquee = Color.blue.opacity(0.12)
        static let loupeSurface = adaptive(
            dark: .srgbInk(0.12, alpha: 0.94), light: .srgbInk(0.98, alpha: 0.94))
        static let loupeGrid = Color(nsColor: .srgbInk(0, alpha: 0.18))
        static let markupRed = Color(red: 0.961, green: 0.290, blue: 0.271)
        static let markupYellow = Color(red: 1.0, green: 0.776, blue: 0.039)
        static let markupGreen = Color(red: 0.204, green: 0.780, blue: 0.141)
        static let markupBlue = Color(red: 0.200, green: 0.439, blue: 1.0)
        static let markupBlack = Color(red: 0.122, green: 0.137, blue: 0.161)
        static let markupWhite = Color(nsColor: .srgbInk(1, alpha: 1))
        static let terminalSurface = adaptive(
            dark: .srgbInk(0.07, alpha: 1), light: .srgbInk(0.99, alpha: 1))
    }

    enum IconTile {
        static let glyphRatio: CGFloat = 0.6
        static let edgeLightRatio: CGFloat = 0.02
        static let edgeLight = LinearGradient(
            stops: [
                .init(color: .white.opacity(0.26), location: 0),
                .init(color: .white.opacity(0.03), location: 0.6)
            ], startPoint: .top, endPoint: .bottom)

        static let whiteInk = vertical(.white, .white)
        static let darkGround = ramp(0x2E2E31, 0x0F0F10)
        /// Measured off the system's Clear icons, which `NSWorkspace` flattens onto an opaque ground.
        static let clearDarkGround = ramp(0x2B2B2B, 0x2B2B2B)
        static let clearDarkInk = ramp(0xF7F7F7, 0xC8C8C8)
        static let clearLightGround = ramp(0x7D7D7D, 0x7D7D7D)
        static let clearLightInk = ramp(0xFCFCFC, 0xDCDCDC)
        static func tinted(_ tint: SystemIconTheme.Tint, isDark: Bool) -> LinearGradient {
            let color: Color
            switch tint {
            case .accent:
                color = .accentColor
            case .preset(let preset):
                color = Color(nsColor: rgb(tintSwatch(preset, isDark: isDark)))
            case .custom(let red, let green, let blue, let opacity):
                color = Color(.sRGB, red: red, green: green, blue: blue, opacity: opacity)
            }
            return vertical(color.mix(with: .white, by: 0.2), color)
        }

        private static func tintSwatch(_ preset: SystemIconTheme.Tint.Preset, isDark: Bool) -> UInt32 {
            switch preset {
            case .red: isDark ? 0xFF5257 : 0xE0383E
            case .orange: 0xF7821B
            case .yellow: isDark ? 0xFFC600 : 0xFFC726
            case .green: 0x62BA46
            case .blue: 0x007AFF
            case .purple: isDark ? 0xA550A7 : 0x953D96
            case .pink: 0xF74F9E
            case .graphite: isDark ? 0x8C8C8C : 0x989898
            }
        }

        /// Fixed in both appearances: a saturated tile carries its own contrast against white ink.
        static func fill(_ tint: IconTint) -> LinearGradient {
            switch tint {
            case .gray: ramp(0xA9A9AF, 0x77777D)
            case .graphite: ramp(0x55555B, 0x1F1F22)
            case .blue: ramp(0x4AA3FF, 0x0B6BF5)
            case .cyan: ramp(0x5CC8F7, 0x1B9BE0)
            case .mint: ramp(0x56D6C4, 0x12B2A0)
            case .green: ramp(0x5FDD70, 0x2DBB49)
            case .yellow: ramp(0xFFD43B, 0xF5AB00)
            case .orange: ramp(0xFFAD42, 0xFF8600)
            case .red: ramp(0xFF6A60, 0xEE3B31)
            case .pink: ramp(0xFF6B87, 0xF52E57)
            case .purple: ramp(0xC96BF7, 0xA235DB)
            case .indigo: ramp(0x8583FF, 0x5451E0)
            case .brown: ramp(0xC2A07A, 0x96744F)
            }
        }

        /// Graphite's ramp is the dark ground's own, so there its glyph lifts to gray.
        static func darkInk(_ tint: IconTint) -> LinearGradient {
            fill(tint == .graphite ? .gray : tint)
        }

        private static func ramp(_ top: UInt32, _ bottom: UInt32) -> LinearGradient {
            vertical(Color(nsColor: rgb(top)), Color(nsColor: rgb(bottom)))
        }

        private static func vertical(_ top: Color, _ bottom: Color) -> LinearGradient {
            LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom)
        }
    }

    private static func rgb(_ hex: UInt32) -> NSColor {
        NSColor(
            srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

extension View {
    func frosted(in shape: some Shape) -> some View {
        glassEffect(.regular.interactive(), in: shape)
    }
}
