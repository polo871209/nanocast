import AppKit
import SwiftUI

struct WindowLayoutNumberField<Value: Comparable & LosslessStringConvertible>: View {
    let label: String
    let name: String
    let suffix: String
    let range: ClosedRange<Value>
    let value: Value
    let parse: (String) -> Value?
    let format: (Value) -> String
    let onCommit: (Value) -> Void

    @State private var text: String
    @FocusState private var isFocused: Bool

    init(
        label: String, name: String, suffix: String, range: ClosedRange<Value>, value: Value,
        parse: @escaping (String) -> Value? = Value.init,
        format: @escaping (Value) -> String = { String($0) },
        onCommit: @escaping (Value) -> Void
    ) {
        self.label = label
        self.name = name
        self.suffix = suffix
        self.range = range
        self.value = value
        self.parse = parse
        self.format = format
        self.onCommit = onCommit
        _text = State(initialValue: format(value))
    }

    var body: some View {
        HStack(spacing: Theme.Spacing.sm) {
            Text(label)
                .font(Theme.Typography.keyCap)
                .foregroundStyle(Theme.Colors.textTertiary)
            TextField("", text: $text)
                .textFieldStyle(.plain)
                .monospacedDigit()
                .focused($isFocused)
                .focusEffectDisabled()
                .onSubmit(commit)
                .onExitCommand(perform: revert)
                .onChange(of: text) { _, typed in commitIfValid(typed) }
                .onChange(of: isFocused) { _, focused in if !focused { commit() } }
                .onChange(of: value) { _, new in if number(text) != new { text = format(new) } }
            Divider()
                .frame(height: Theme.Spacing.xl)
            Text(suffix)
                .font(Theme.Typography.keyCap)
                .foregroundStyle(Theme.Colors.textSecondary)
                .frame(width: Theme.Size.layoutFieldUnit, alignment: .leading)
        }
        .layoutFieldChrome(isFocused: isFocused)
        .accessibilityLabel(name)
        .accessibilityValue(Text(verbatim: "\(format(value)) \(suffix)"))
    }

    private func commitIfValid(_ typed: String) {
        guard let typed = number(typed), range.contains(typed) else { return }
        onCommit(typed)
    }

    private func commit() {
        guard let typed = number(text) else { return revert() }
        let clamped = min(max(typed, range.lowerBound), range.upperBound)
        text = format(clamped)
        onCommit(clamped)
    }

    private func revert() {
        text = format(value)
    }

    private func number(_ text: String) -> Value? {
        parse(text.trimmingCharacters(in: .whitespaces))
    }
}

extension View {
    func layoutFieldChrome(isFocused: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: Theme.Radius.barControl, style: .continuous)
        return padding(.horizontal, Theme.Spacing.md)
            .frame(height: Theme.Size.layoutControlHeight)
            .background(shape.fill(Theme.Colors.cardFill))
            .overlay(shape.stroke(isFocused ? Color.accentColor : Theme.Colors.cardStroke))
            .contentShape(shape)
    }
}
