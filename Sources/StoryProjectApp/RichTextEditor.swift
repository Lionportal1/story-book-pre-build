import AppKit
import StoryCore
import SwiftUI

@MainActor
final class RichTextEditingContext: ObservableObject {
    weak var textView: NSTextView?
    @Published private(set) var selectedRange = NSRange(location: 0, length: 0)

    private var pendingSelectionRange: NSRange?

    func toggleBold() {
        toggleTrait(.boldFontMask)
    }

    func toggleItalic() {
        toggleTrait(.italicFontMask)
    }

    func align(_ alignment: NSTextAlignment) {
        switch alignment {
        case .center:
            textView?.alignCenter(nil)
        case .right:
            textView?.alignRight(nil)
        default:
            textView?.alignLeft(nil)
        }
    }

    func bind(_ textView: NSTextView) {
        self.textView = textView
        selectedRange = textView.selectedRange()
    }

    func requestSelection(_ range: NSRange) {
        pendingSelectionRange = range
    }

    private func toggleTrait(_ trait: NSFontTraitMask) {
        guard let textView else {
            return
        }

        let selectedRange = textView.selectedRange()
        if selectedRange.length == 0 {
            var typingAttributes = textView.typingAttributes
            let currentFont = (typingAttributes[.font] as? NSFont) ?? NSFont.systemFont(ofSize: 15)
            typingAttributes[.font] = toggledFont(from: currentFont, trait: trait)
            textView.typingAttributes = typingAttributes
            return
        }

        guard let textStorage = textView.textStorage else {
            return
        }

        textStorage.beginEditing()
        textStorage.enumerateAttribute(.font, in: selectedRange) { value, range, _ in
            let currentFont = (value as? NSFont) ?? NSFont.systemFont(ofSize: 15)
            textStorage.addAttribute(.font, value: toggledFont(from: currentFont, trait: trait), range: range)
        }
        textStorage.endEditing()
    }

    private func toggledFont(from font: NSFont, trait: NSFontTraitMask) -> NSFont {
        let manager = NSFontManager.shared
        let traits = manager.traits(of: font)
        let converted: NSFont

        if traits.contains(trait) {
            converted = manager.convert(font, toNotHaveTrait: trait)
        } else {
            converted = manager.convert(font, toHaveTrait: trait)
        }

        return converted
    }

    func applyPendingSelectionIfNeeded() {
        guard let textView, let pendingSelectionRange else {
            return
        }

        let textLength = textView.attributedString().length
        let clampedLocation = max(0, min(pendingSelectionRange.location, textLength))
        let clampedLength = max(0, min(pendingSelectionRange.length, textLength - clampedLocation))
        let clampedRange = NSRange(location: clampedLocation, length: clampedLength)

        textView.window?.makeFirstResponder(textView)
        textView.setSelectedRange(clampedRange)
        textView.scrollRangeToVisible(clampedRange)
        selectedRange = clampedRange
        self.pendingSelectionRange = nil
    }
}

struct RichTextEditor: NSViewRepresentable {
    @Binding var attributedText: NSAttributedString
    @ObservedObject var context: RichTextEditingContext

    func makeCoordinator() -> Coordinator {
        Coordinator(attributedText: $attributedText, context: context)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = false
        scrollView.drawsBackground = false
        scrollView.borderType = .noBorder

        let textView = NSTextView()
        textView.delegate = context.coordinator
        textView.isRichText = true
        textView.importsGraphics = false
        textView.allowsImageEditing = false
        textView.allowsUndo = true
        textView.isContinuousSpellCheckingEnabled = true
        textView.isGrammarCheckingEnabled = true
        textView.isAutomaticQuoteSubstitutionEnabled = true
        textView.isAutomaticDashSubstitutionEnabled = true
        textView.usesFindPanel = true
        textView.drawsBackground = false
        textView.textContainerInset = NSSize(width: 18, height: 24)
        textView.typingAttributes = StoryProject.defaultTypingAttributes()
        textView.textStorage?.setAttributedString(attributedText)

        scrollView.documentView = textView
        self.context.bind(textView)
        self.context.applyPendingSelectionIfNeeded()
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? NSTextView else {
            return
        }

        self.context.bind(textView)
        if let storage = textView.textStorage, storage.isEqual(attributedText) == false {
            storage.setAttributedString(attributedText)
        }
        self.context.applyPendingSelectionIfNeeded()
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        private var attributedText: Binding<NSAttributedString>
        private let context: RichTextEditingContext

        init(attributedText: Binding<NSAttributedString>, context: RichTextEditingContext) {
            self.attributedText = attributedText
            self.context = context
        }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else {
                return
            }

            attributedText.wrappedValue = NSAttributedString(attributedString: textView.attributedString())
        }

        func textViewDidChangeSelection(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else {
                return
            }

            context.bind(textView)
        }
    }
}
