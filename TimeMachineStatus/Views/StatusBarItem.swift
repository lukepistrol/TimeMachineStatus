//
//  StatusBarItem.swift
//  TimeMachineStatus
//
//  Created by Lukas Pistrol on 2023-11-10.
//
//  Copyright © 2023 Lukas Pistrol. All rights reserved.
//
//  See LICENSE.md for license information.
//  

import Combine
import Logging
import SFSafeSymbols
import SwiftUI

struct ItemSizePreferenceKey: PreferenceKey {
    static var defaultValue: CGSize = .zero

    static func reduce(value: inout CGSize, nextValue: () -> CGSize) {
        value = nextValue()
    }
}

struct StatusBarItem: View {

    @Environment(\.colorScheme) private var colorScheme

    @AppStorage(StorageKeys.horizontalPadding.id)
    private var padding: Double = StorageKeys.horizontalPadding.default

    @AppStorage(StorageKeys.verticalPadding.id)
    private var verticalPadding: Double = StorageKeys.verticalPadding.default

    @AppStorage(StorageKeys.boldFont.id)
    private var boldFont: Bool = StorageKeys.boldFont.default

    @AppStorage(StorageKeys.boldIcon.id)
    private var boldIcon: Bool = StorageKeys.boldIcon.default

    @AppStorage(StorageKeys.showStatus.id)
    private var showStatus: Bool = StorageKeys.showStatus.default

    @AppStorage(StorageKeys.showPercentage.id)
    private var showPercentage: Bool = StorageKeys.showPercentage.default

    @AppStorage(StorageKeys.spacing.id)
    private var spacing: Double = StorageKeys.spacing.default

    @AppStorage(StorageKeys.backgroundColor.id)
    private var bgColor: Color = StorageKeys.backgroundColor.default

    @AppStorage(StorageKeys.cornerRadius.id)
    private var cornerRadius: Double = StorageKeys.cornerRadius.default

    @AppStorage(StorageKeys.animateIcon.id)
    private var animateIcon: Bool = StorageKeys.animateIcon.default

    var sizePassthrough: PassthroughSubject<CGSize, Never>
    @State var utility: TMUtilityImpl

    private let log = Logger(label: "\(Bundle.identifier).StatusBarItem")

    // The menu bar item is drawn with AppKit views (template symbol image and
    // label-colored text) instead of SwiftUI `Image`/`Text`. Only those get the
    // system's vibrancy treatment, which dims status items on the menu bar of an
    // inactive display, like every other menu bar extra.
    private var mainContent: some View {
        HStack(spacing: spacing) {
            if utility.isIdle {
                MenuBarSymbol(
                    symbol: utility.hasFailedBackup ? .exclamationmarkArrowCirclepath : .clockArrowCirclepath,
                    bold: boldIcon,
                    animated: false
                )
            } else {
                MenuBarSymbol(symbol: .arrowTriangle2Circlepath, bold: boldIcon, animated: animateIcon)
            }
            if showStatus, !utility.isIdle {
                MenuBarLabel(text: utility.status.shortStatusString, bold: boldFont)
            }
            if let percentage = utility.status.progessPercentage, showPercentage {
                MenuBarLabel(
                    text: percentage.formatted(.percent.precision(.fractionLength(0))),
                    bold: boldFont,
                    monospacedDigits: true
                )
            }
        }
    }

    var body: some View {
        mainContent
            .padding(.horizontal, 4 + padding)
            .frame(maxHeight: .infinity)
            .background(bgColor, in: .rect(cornerRadius: cornerRadius))
            .padding(.vertical, verticalPadding)
            .fixedSize(horizontal: true, vertical: false)
            .overlay(
                GeometryReader { geometryProxy in
                    Color.clear
                        .preference(key: ItemSizePreferenceKey.self, value: geometryProxy.size)
                }
            )
            .onPreferenceChange(ItemSizePreferenceKey.self) { size in
                log.trace("Size: \(size)")
                sizePassthrough.send(size)
            }
            .offset(y: -1)
            .onChange(of: utility.isIdle) { oldValue, newValue in
                log.trace("Changed: \(oldValue) -> \(newValue)")
            }
            .overlay(alignment: .topTrailing) {
                #if DEBUG
                Text("D")
                    .font(.system(size: 6))
                    .bold()
                    .padding(.horizontal, 2)
                    .background(.red, in: .rect(cornerRadius: 3))
                #endif
            }
    }
}

/// SF Symbol drawn as an AppKit template image, so the menu bar can tint and dim it.
private struct MenuBarSymbol: NSViewRepresentable {
    let symbol: SFSymbol
    let bold: Bool
    let animated: Bool

    final class Coordinator {
        var isAnimating = false
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSImageView {
        let view = NSImageView()
        view.imageScaling = .scaleNone
        view.setContentHuggingPriority(.required, for: .horizontal)
        view.setContentHuggingPriority(.required, for: .vertical)
        return view
    }

    func updateNSView(_ view: NSImageView, context: Context) {
        let config = NSImage.SymbolConfiguration(textStyle: .body)
            .applying(.init(pointSize: 0, weight: bold ? .bold : .medium))
        let image = NSImage(systemSymbolName: symbol.rawValue, accessibilityDescription: nil)?
            .withSymbolConfiguration(config)
        image?.isTemplate = true
        if view.image?.name() != image?.name() || view.symbolConfiguration != config {
            view.image = image
            view.symbolConfiguration = config
        }
        if animated != context.coordinator.isAnimating {
            context.coordinator.isAnimating = animated
            if animated {
                view.addSymbolEffect(.rotate.byLayer, options: .repeat(.continuous))
            } else {
                view.removeAllSymbolEffects()
            }
        }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSImageView, context: Context) -> CGSize? {
        nsView.image?.size
    }
}

/// Text drawn as an AppKit template image, so the menu bar can tint and dim it.
/// (An `NSTextField` inside the hosting view does not get dimmed.)
private struct MenuBarLabel: NSViewRepresentable {
    let text: String
    let bold: Bool
    var monospacedDigits: Bool = false

    func makeNSView(context: Context) -> NSImageView {
        let view = NSImageView()
        view.imageScaling = .scaleNone
        view.setContentHuggingPriority(.required, for: .horizontal)
        view.setContentHuggingPriority(.required, for: .vertical)
        return view
    }

    func updateNSView(_ view: NSImageView, context: Context) {
        let key = "\(text)|\(bold)|\(monospacedDigits)"
        guard view.identifier?.rawValue != key else { return }
        view.identifier = .init(key)
        view.image = Self.render(text: text, font: font)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSImageView, context: Context) -> CGSize? {
        nsView.image?.size
    }

    private var font: NSFont {
        let size = NSFont.preferredFont(forTextStyle: .caption2).pointSize
        let weight: NSFont.Weight = bold ? .bold : .medium
        return monospacedDigits
            ? NSFont.monospacedDigitSystemFont(ofSize: size, weight: weight)
            : NSFont.systemFont(ofSize: size, weight: weight)
    }

    private static func render(text: String, font: NSFont) -> NSImage {
        let string = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: NSColor.black])
        let bounds = string.boundingRect(with: .zero, options: [.usesLineFragmentOrigin])
        let size = NSSize(width: ceil(bounds.width), height: ceil(bounds.height))
        let image = NSImage(size: size, flipped: false) { rect in
            string.draw(in: rect)
            return true
        }
        image.isTemplate = true
        return image
    }
}

#Preview("Light") {
    StatusBarItem(sizePassthrough: .init(), utility: .init())
        .frame(height: 24)
}

#Preview("Dark") {
    StatusBarItem(sizePassthrough: .init(), utility: .init())
        .frame(height: 24)
        .preferredColorScheme(.dark)
}
