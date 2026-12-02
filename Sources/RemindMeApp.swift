import ServiceManagement
import SwiftUI

@main
struct RemindMeApp: App {
    @StateObject private var model = ReminderModel()

    var body: some Scene {
        MenuBarExtra {
            ContentView()
                .environmentObject(model)
        } label: {
            Image(systemName: model.isOnBreak ? "cup.and.saucer.fill"
                : (model.isRunning ? "bell.fill" : "bell.slash"))
        }
        .menuBarExtraStyle(.window)
    }
}

// MARK: - Main window

struct ContentView: View {
    @EnvironmentObject private var model: ReminderModel
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?

    private let presets = [15, 30, 45, 60, 90]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header
            statusCard
            messageSection
            intervalSection
            breaksSection
            settingsSection
            footer
        }
        .padding(16)
        .frame(width: 380)
        .background(BackgroundView().ignoresSafeArea())
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 10) {
            ZStack {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(LinearGradient(colors: [.orange, .pink], startPoint: .topLeading, endPoint: .bottomTrailing))
                Image(systemName: "bell.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .frame(width: 32, height: 32)

            VStack(alignment: .leading, spacing: 1) {
                Text("Remind Me").font(.system(size: 14, weight: .semibold))
                Text("Gentle nudges, on your schedule")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
    }

    // MARK: Status

    private var statusCard: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .stroke(Color.secondary.opacity(0.18), lineWidth: 5)
                Circle()
                    .trim(from: 0, to: model.progressRemaining)
                    .stroke(model.isOnBreak ? Color.orange : Color.accentColor, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 1), value: model.progressRemaining)
                Image(systemName: model.isOnBreak ? "cup.and.saucer.fill" : (model.isRunning ? "timer" : "pause.fill"))
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(model.isOnBreak ? Color.orange : (model.isRunning ? Color.accentColor : .secondary))
            }
            .frame(width: 52, height: 52)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(model.isOnBreak ? Color.orange : (model.isRunning ? Color.green : Color.secondary.opacity(0.5)))
                        .frame(width: 7, height: 7)
                    Text(model.isOnBreak ? "On break" : (model.isRunning ? "Active" : "Paused"))
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                }
                Text(model.isRunning ? model.remainingText : "--:--")
                    .font(.system(size: 26, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(model.isRunning ? .primary : .tertiary)
                Text(statusSubtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(14)
        .background(card)
    }

    private var statusSubtitle: String {
        if model.isOnBreak, let activeBreak = model.activeBreak, let end = model.breakEndClockText {
            let name = activeBreak.name.trimmingCharacters(in: .whitespaces)
            return "\(name.isEmpty ? "Break" : name) · resumes at \(end)"
        }
        if let time = model.nextFireClockText {
            return "Next reminder at \(time)"
        }
        return "Press Start to begin reminders"
    }

    // MARK: Message

    private var messageSection: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionLabel("Message")
            ZStack(alignment: .topLeading) {
                TextEditor(text: $model.message)
                    .font(.system(size: 13))
                    .scrollContentBackground(.hidden)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 8)
                if model.message.isEmpty {
                    Text("What should I remind you about?")
                        .font(.system(size: 13))
                        .foregroundStyle(.tertiary)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 8)
                        .allowsHitTesting(false)
                }
            }
            .frame(height: 92)
            .background(card)

            Text("\(model.message.count) / \(ReminderModel.maxMessageLength)")
                .font(.caption2)
                .monospacedDigit()
                .foregroundStyle(.tertiary)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    // MARK: Interval

    private var intervalSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionLabel("Remind every")
            HStack(spacing: 6) {
                ForEach(presets, id: \.self) { minutes in
                    ChipButton(
                        title: minutes >= 60 && minutes % 60 == 0 ? "\(minutes / 60)h" : "\(minutes)m",
                        isSelected: model.intervalMinutes == minutes
                    ) {
                        model.intervalMinutes = minutes
                    }
                }
                Spacer(minLength: 4)
                HStack(spacing: 2) {
                    TextField("", value: $model.intervalMinutes, format: .number)
                        .textFieldStyle(.plain)
                        .multilineTextAlignment(.trailing)
                        .monospacedDigit()
                        .frame(width: 36)
                    Text("min").foregroundStyle(.secondary)
                    Stepper("", value: $model.intervalMinutes, in: ReminderModel.intervalRange)
                        .labelsHidden()
                        .controlSize(.small)
                }
                .font(.system(size: 12))
                .padding(.leading, 8)
                .padding(.vertical, 3)
                .background(card)
            }
        }
    }

    // MARK: Breaks

    private var breaksSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                sectionLabel("Breaks")
                Text("Countdown pauses during these times")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                Spacer()
                Button {
                    model.addBreak()
                } label: {
                    Label("Add", systemImage: "plus")
                        .font(.system(size: 11, weight: .medium))
                }
                .buttonStyle(.borderless)
                .disabled(model.breaks.count >= ReminderModel.maxBreaks)
            }

            if model.breaks.isEmpty {
                Text("No breaks. Add one for lunch, prayer or meetings.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(card)
            } else {
                VStack(spacing: 0) {
                    ForEach($model.breaks) { $period in
                        BreakRow(
                            period: $period,
                            isActive: model.activeBreak?.id == period.id,
                            onDelete: { model.removeBreak(id: period.id) }
                        )
                        if period.id != model.breaks.last?.id {
                            Divider().padding(.leading, 12)
                        }
                    }
                }
                .background(card)
            }
        }
    }

    // MARK: Settings

    private var settingsSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Label("Launch at login", systemImage: "power")
                    .font(.system(size: 13))
                Spacer()
                Toggle("", isOn: $launchAtLogin)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .labelsHidden()
                    .onChange(of: launchAtLogin) { _, enabled in setLaunchAtLogin(enabled) }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(card)

            HStack {
                Label("Lock popup for", systemImage: "lock")
                    .font(.system(size: 13))
                    .help("The popup can't be closed or snoozed until this many seconds pass. 0 turns it off.")
                Spacer()
                HStack(spacing: 2) {
                    TextField("", value: $model.readLockSeconds, format: .number)
                        .textFieldStyle(.plain)
                        .multilineTextAlignment(.trailing)
                        .monospacedDigit()
                        .frame(width: 32)
                    Text("sec").foregroundStyle(.secondary)
                    Stepper("", value: $model.readLockSeconds, in: ReminderModel.readLockRange)
                        .labelsHidden()
                        .controlSize(.small)
                }
                .font(.system(size: 12))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(card)

            if let loginError {
                Text(loginError).font(.caption).foregroundStyle(.red)
            }
        }
    }

    // MARK: Footer

    private var footer: some View {
        VStack(spacing: 10) {
            Group {
                if model.isRunning {
                    Button {
                        model.pause()
                    } label: {
                        Label("Pause reminders", systemImage: "pause.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                } else {
                    Button {
                        model.start()
                    } label: {
                        Label("Start reminders", systemImage: "play.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .disabled(!model.canStart)
                }
            }
            .controlSize(.large)

            HStack {
                Button {
                    model.showNow()
                } label: {
                    Label("Preview popup", systemImage: "eye")
                }
                .disabled(!model.canStart)

                Spacer()

                Button {
                    NSApp.terminate(nil)
                } label: {
                    Label("Quit", systemImage: "xmark.circle")
                }
                .keyboardShortcut("q")
            }
            .buttonStyle(.borderless)
            .font(.system(size: 12))
            .foregroundStyle(.secondary)
        }
    }

    // MARK: Helpers

    private var card: some View {
        RoundedRectangle(cornerRadius: 14, style: .continuous)
            .fill(Theme.cardFill)
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Theme.cardStroke, lineWidth: 1)
            )
            .shadow(color: Theme.cardShadow, radius: 10, x: 0, y: 3)
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.system(size: 10, weight: .semibold))
            .tracking(0.6)
            .foregroundStyle(.secondary)
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        let service = SMAppService.mainApp
        guard (service.status == .enabled) != enabled else { return }
        do {
            if enabled {
                try service.register()
            } else {
                try service.unregister()
            }
            loginError = nil
        } catch {
            loginError = "Couldn't change the login setting. Move the app to Applications and try again."
            launchAtLogin = service.status == .enabled
        }
    }
}

// MARK: - Break row

private struct BreakRow: View {
    @Binding var period: BreakPeriod
    let isActive: Bool
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(isActive ? Color.orange : Color.clear)
                .frame(width: 6, height: 6)
                .help(isActive ? "On break now" : "")

            TextField("Name", text: $period.name)
                .textFieldStyle(.plain)
                .font(.system(size: 12, weight: .medium))
                .frame(minWidth: 50)

            TimePickerButton(minuteOfDay: $period.startMinute, title: "Starts")
            Text("–").foregroundStyle(.secondary)
            TimePickerButton(minuteOfDay: $period.endMinute, title: "Ends")

            Toggle("", isOn: $period.isEnabled)
                .toggleStyle(.switch)
                .controlSize(.mini)
                .labelsHidden()

            Button(action: onDelete) {
                Image(systemName: "trash")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.borderless)
            .help("Remove break")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .opacity(period.isEnabled ? 1 : 0.55)
    }
}

// MARK: - Chip

private struct ChipButton: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void
    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: isSelected ? .semibold : .regular))
                .monospacedDigit()
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .foregroundStyle(isSelected ? Color.white : Color.primary)
                .background(
                    Capsule()
                        .fill(isSelected ? Color.accentColor : Theme.cardFill)
                        .overlay(Capsule().stroke(isSelected ? Color.clear : Theme.cardStroke, lineWidth: 1))
                        .shadow(color: Theme.cardShadow.opacity(isHovering ? 1.6 : 1), radius: isHovering ? 8 : 5, x: 0, y: 2)
                )
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .animation(.easeOut(duration: 0.15), value: isHovering)
    }
}

// MARK: - Theme & background

private enum Theme {
    /// A colour that adapts to Light / Dark mode.
    static func adaptive(light: NSColor, dark: NSColor) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
        })
    }

    static let backgroundTop = adaptive(
        light: NSColor(srgbRed: 1.00, green: 1.00, blue: 1.00, alpha: 1),
        dark: NSColor(srgbRed: 0.11, green: 0.11, blue: 0.13, alpha: 1)
    )
    static let backgroundMid = adaptive(
        light: NSColor(srgbRed: 0.97, green: 0.98, blue: 1.00, alpha: 1),
        dark: NSColor(srgbRed: 0.10, green: 0.11, blue: 0.15, alpha: 1)
    )
    static let backgroundBottom = adaptive(
        light: NSColor(srgbRed: 0.86, green: 0.92, blue: 1.00, alpha: 1),
        dark: NSColor(srgbRed: 0.09, green: 0.13, blue: 0.22, alpha: 1)
    )
    static let warmGlow = adaptive(
        light: NSColor(srgbRed: 1.00, green: 0.78, blue: 0.62, alpha: 0.35),
        dark: NSColor(srgbRed: 1.00, green: 0.45, blue: 0.30, alpha: 0.12)
    )
    static let coolGlow = adaptive(
        light: NSColor(srgbRed: 0.72, green: 0.80, blue: 1.00, alpha: 0.45),
        dark: NSColor(srgbRed: 0.30, green: 0.45, blue: 1.00, alpha: 0.15)
    )
    static let cardFill = adaptive(
        light: .white,
        dark: NSColor(white: 1, alpha: 0.07)
    )
    static let cardStroke = adaptive(
        light: NSColor(white: 0, alpha: 0.05),
        dark: NSColor(white: 1, alpha: 0.08)
    )
    static let cardShadow = adaptive(
        light: NSColor(srgbRed: 0.20, green: 0.30, blue: 0.55, alpha: 0.08),
        dark: NSColor(white: 0, alpha: 0.35)
    )
}

/// Soft white-to-blue wash with gentle glows, in the spirit of modern assistant UIs.
private struct BackgroundView: View {
    var body: some View {
        ZStack {
            LinearGradient(
                stops: [
                    .init(color: Theme.backgroundTop, location: 0),
                    .init(color: Theme.backgroundMid, location: 0.45),
                    .init(color: Theme.backgroundBottom, location: 1),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            RadialGradient(
                colors: [Theme.warmGlow, .clear],
                center: UnitPoint(x: 0.12, y: 0.02),
                startRadius: 0,
                endRadius: 220
            )
            RadialGradient(
                colors: [Theme.coolGlow, .clear],
                center: UnitPoint(x: 0.9, y: 1.0),
                startRadius: 0,
                endRadius: 320
            )
        }
    }
}
