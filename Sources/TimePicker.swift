import SwiftUI

/// A pill showing a time (e.g. "1:40 PM"); clicking it opens a click-only time picker.
struct TimePickerButton: View {
    @Binding var minuteOfDay: Int
    let title: String
    @State private var isOpen = false
    @State private var isHovering = false

    var body: some View {
        Button {
            isOpen.toggle()
        } label: {
            HStack(spacing: 4) {
                Text(ReminderModel.clockText(minuteOfDay: minuteOfDay))
                    .monospacedDigit()
                Image(systemName: "chevron.down")
                    .font(.system(size: 7, weight: .bold))
                    .foregroundStyle(.secondary)
            }
            .font(.system(size: 12, weight: .medium))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                Capsule().fill(Color.primary.opacity(isOpen || isHovering ? 0.1 : 0.05))
            )
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .popover(isPresented: $isOpen, arrowEdge: .bottom) {
            TimePickerPanel(minuteOfDay: $minuteOfDay, title: title) { isOpen = false }
        }
    }
}

/// Hour / minute / AM-PM grid picker.
private struct TimePickerPanel: View {
    @Binding var minuteOfDay: Int
    let title: String
    let onDone: () -> Void

    private let hourColumns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 6)

    private var hour24: Int { minuteOfDay / 60 }
    private var minute: Int { minuteOfDay % 60 }
    private var hour12: Int { hour24 % 12 == 0 ? 12 : hour24 % 12 }
    private var isPM: Bool { hour24 >= 12 }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(title.uppercased())
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(0.6)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(ReminderModel.clockText(minuteOfDay: minuteOfDay))
                    .font(.system(size: 22, weight: .semibold, design: .rounded))
                    .monospacedDigit()
            }

            section("Hour") {
                LazyVGrid(columns: hourColumns, spacing: 6) {
                    ForEach(1...12, id: \.self) { h in
                        GridChip(title: "\(h)", isSelected: hour12 == h) { set(hour12: h) }
                    }
                }
            }

            section("Minute") {
                LazyVGrid(columns: hourColumns, spacing: 6) {
                    ForEach(Array(stride(from: 0, to: 60, by: 5)), id: \.self) { m in
                        GridChip(title: String(format: ":%02d", m), isSelected: minute == m) { set(minute: m) }
                    }
                }
                HStack(spacing: 6) {
                    Text("Fine tune").font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    GridChip(title: "−1 min", isSelected: false) { nudge(-1) }
                        .frame(width: 64)
                    GridChip(title: "+1 min", isSelected: false) { nudge(1) }
                        .frame(width: 64)
                }
                .padding(.top, 2)
            }

            HStack {
                Picker("", selection: Binding(get: { isPM }, set: { set(pm: $0) })) {
                    Text("AM").tag(false)
                    Text("PM").tag(true)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 110)

                Spacer()

                Button("Done", action: onDone)
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(14)
        .frame(width: 260)
    }

    @ViewBuilder
    private func section<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.caption).foregroundStyle(.secondary)
            content()
        }
    }

    private func set(hour12 h: Int) {
        minuteOfDay = ((h % 12) + (isPM ? 12 : 0)) * 60 + minute
    }

    private func set(minute m: Int) {
        minuteOfDay = hour24 * 60 + m
    }

    private func set(pm: Bool) {
        let h = hour24 % 12 + (pm ? 12 : 0)
        minuteOfDay = h * 60 + minute
    }

    private func nudge(_ delta: Int) {
        minuteOfDay = ((minuteOfDay + delta) % 1440 + 1440) % 1440
    }
}

private struct GridChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void
    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: isSelected ? .semibold : .regular))
                .monospacedDigit()
                .frame(maxWidth: .infinity)
                .padding(.vertical, 5)
                .foregroundStyle(isSelected ? Color.white : Color.primary)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(isSelected ? Color.accentColor : Color.primary.opacity(isHovering ? 0.12 : 0.06))
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
    }
}
