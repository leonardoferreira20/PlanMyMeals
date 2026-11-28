import SwiftUI

/// A text field for a number and its unit, for the right side of a form row ("78,5 kg").
///
/// The value changes as you type, and both a comma and a point work as the decimal separator, because the
/// iPhone keyboard shows the one of the phone's region. An "OK" button above the keyboard closes it.
struct NumberField: View {
    @Binding var value: Double?
    var unit = ""
    /// Decimals kept when the field is left.
    var fractionDigits = 0
    /// Shown while the field is empty, e.g. the value used by default.
    var placeholder = "—"

    @State private var text = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: 4) {
            TextField(placeholder, text: $text)
                .keyboardType(fractionDigits > 0 ? .decimalPad : .numberPad)
                .multilineTextAlignment(.trailing)
                .focused($isFocused)
                .onChange(of: text) { _, newText in
                    // Only typing changes the value: showing a value mustn't round it.
                    if isFocused {
                        value = DecimalInput.parse(newText)
                    }
                }
            if !unit.isEmpty {
                Text(unit)
                    .foregroundStyle(.secondary)
            }
        }
        .onAppear {
            text = DecimalInput.format(value, fractionDigits: fractionDigits)
        }
        .onChange(of: value) { _, newValue in
            if DecimalInput.parse(text) != newValue {
                text = DecimalInput.format(newValue, fractionDigits: fractionDigits)
            }
        }
        .onChange(of: isFocused) { _, focused in
            // Tidy up what was typed ("78," becomes "78") and keep the value as it shows.
            if !focused {
                text = DecimalInput.format(value, fractionDigits: fractionDigits)
                value = DecimalInput.parse(text)
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                if isFocused {
                    Spacer()
                    Button("OK") { isFocused = false }
                }
            }
        }
    }
}

/// Numbers typed by hand in the pt-PT interface.
nonisolated enum DecimalInput {
    /// The number in `text`, read with a comma or a point as the decimal separator; nil if there isn't one.
    static func parse(_ text: String) -> Double? {
        let normalized = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard let number = Double(normalized), number.isFinite else { return nil }
        return number
    }

    /// `value` as a text field shows it: decimal comma, no thousands separator, at most `fractionDigits` decimals.
    static func format(_ value: Double?, fractionDigits: Int) -> String {
        guard let value else { return "" }
        return value.formatted(
            .number
                .precision(.fractionLength(0...max(fractionDigits, 0)))
                .grouping(.never)
                .locale(Locale(identifier: "pt_PT"))
        )
    }
}
