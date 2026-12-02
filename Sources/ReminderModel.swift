import AppKit
import Foundation

/// A daily time window (e.g. lunch) during which the countdown is frozen.
struct BreakPeriod: Codable, Identifiable, Equatable {
    static let maxNameLength = 40

    var id = UUID()
    var name: String
    var startMinute: Int // minutes since midnight, 0..<1440
    var endMinute: Int
    var isEnabled: Bool = true

    /// Handles windows that cross midnight (e.g. 23:00 to 01:00).
    func contains(minuteOfDay m: Int) -> Bool {
        guard isEnabled, startMinute != endMinute else { return false }
        return startMinute < endMinute
            ? (m >= startMinute && m < endMinute)
            : (m >= startMinute || m < endMinute)
    }

    var sanitized: BreakPeriod {
        var copy = self
        copy.name = String(name.prefix(Self.maxNameLength))
        copy.startMinute = min(max(startMinute, 0), 1439)
        copy.endMinute = min(max(endMinute, 0), 1439)
        return copy
    }
}

/// Holds the reminder settings, persists them, and fires the popup on schedule.
@MainActor
final class ReminderModel: ObservableObject {
    static let maxMessageLength = 2000
    static let intervalRange = 1...1440 // 1 minute to 24 hours
    static let snoozeMinutes = 5
    static let maxBreaks = 8
    /// How long the popup's buttons stay disabled so the message must be read (0 = off).
    static let readLockRange = 0...120
    static let defaultReadLockSeconds = 10

    private enum Key {
        static let message = "message"
        static let interval = "intervalMinutes"
        static let running = "isRunning"
        static let breaks = "breaks"
        static let readLock = "readLockSeconds"
    }

    private let defaults = UserDefaults.standard

    @Published var message: String {
        didSet {
            if message.count > Self.maxMessageLength {
                message = String(message.prefix(Self.maxMessageLength))
            }
            defaults.set(message, forKey: Key.message)
        }
    }

    @Published var intervalMinutes: Int {
        didSet {
            let clamped = min(max(intervalMinutes, Self.intervalRange.lowerBound), Self.intervalRange.upperBound)
            if clamped != intervalMinutes {
                intervalMinutes = clamped
            }
            defaults.set(intervalMinutes, forKey: Key.interval)
            if isRunning && oldValue != intervalMinutes {
                schedule(minutes: intervalMinutes)
            }
        }
    }

    @Published var breaks: [BreakPeriod] {
        didSet {
            let clean = breaks.prefix(Self.maxBreaks).map(\.sanitized)
            if clean != breaks {
                breaks = Array(clean)
            }
            if let data = try? JSONEncoder().encode(breaks) {
                defaults.set(data, forKey: Key.breaks)
            }
            tick()
        }
    }

    @Published var readLockSeconds: Int {
        didSet {
            let clamped = min(max(readLockSeconds, Self.readLockRange.lowerBound), Self.readLockRange.upperBound)
            if clamped != readLockSeconds {
                readLockSeconds = clamped
            }
            defaults.set(readLockSeconds, forKey: Key.readLock)
        }
    }

    @Published private(set) var isRunning: Bool = false
    @Published private(set) var nextFire: Date?
    @Published private(set) var cycleDuration: TimeInterval = 0
    @Published private(set) var now = Date()
    /// The break currently in effect, if any.
    @Published private(set) var activeBreak: BreakPeriod?

    /// Time left in the cycle, frozen while a break is active.
    private var frozenRemaining: TimeInterval?
    private var ticker: Timer?
    private var isShowingAlert = false

    var canStart: Bool {
        !message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var isOnBreak: Bool { isRunning && activeBreak != nil }

    init() {
        message = defaults.string(forKey: Key.message)
            ?? "Happy always • shoulder up head down • curve back in chair • stretch head left right • Sit softly • Never lean • Eye blink • No furious, backbite, arrogant"
        let storedInterval = defaults.integer(forKey: Key.interval)
        intervalMinutes = Self.intervalRange.contains(storedInterval) ? storedInterval : 30
        if defaults.object(forKey: Key.readLock) != nil,
           Self.readLockRange.contains(defaults.integer(forKey: Key.readLock)) {
            readLockSeconds = defaults.integer(forKey: Key.readLock)
        } else {
            readLockSeconds = Self.defaultReadLockSeconds
        }

        if let data = defaults.data(forKey: Key.breaks),
           let stored = try? JSONDecoder().decode([BreakPeriod].self, from: data) {
            breaks = Array(stored.prefix(Self.maxBreaks).map(\.sanitized))
        } else {
            breaks = [BreakPeriod(name: "Lunch", startMinute: 13 * 60 + 40, endMinute: 14 * 60 + 40)]
        }

        startTicker()
        if defaults.bool(forKey: Key.running) && canStart {
            start()
        }
    }

    // MARK: - Controls

    func start() {
        guard canStart else { return }
        isRunning = true
        defaults.set(true, forKey: Key.running)
        schedule(minutes: intervalMinutes)
        tick()
    }

    func pause() {
        isRunning = false
        nextFire = nil
        frozenRemaining = nil
        defaults.set(false, forKey: Key.running)
    }

    func showNow() {
        presentReminder()
    }

    func addBreak() {
        guard breaks.count < Self.maxBreaks else { return }
        breaks.append(BreakPeriod(name: "Break", startMinute: 16 * 60, endMinute: 16 * 60 + 15))
    }

    func removeBreak(id: UUID) {
        breaks.removeAll { $0.id == id }
    }

    // MARK: - Countdown

    private var remainingSeconds: TimeInterval? {
        guard isRunning else { return nil }
        if let frozenRemaining { return frozenRemaining }
        guard let nextFire else { return nil }
        return max(0, nextFire.timeIntervalSince(now))
    }

    var remainingText: String {
        guard let remaining = remainingSeconds else { return "Paused" }
        let seconds = Int(remaining.rounded(.up))
        let h = seconds / 3600, m = (seconds % 3600) / 60, s = seconds % 60
        return h > 0
            ? String(format: "%d:%02d:%02d", h, m, s)
            : String(format: "%02d:%02d", m, s)
    }

    /// Fraction of the current cycle still remaining (1 = just started, 0 = due).
    var progressRemaining: Double {
        guard let remaining = remainingSeconds, cycleDuration > 0 else { return 0 }
        return min(1, max(0, remaining / cycleDuration))
    }

    var nextFireClockText: String? {
        guard isRunning, !isOnBreak, let nextFire else { return nil }
        return nextFire.formatted(date: .omitted, time: .shortened)
    }

    var breakEndClockText: String? {
        guard let activeBreak else { return nil }
        return Self.clockText(minuteOfDay: activeBreak.endMinute)
    }

    static func clockText(minuteOfDay: Int) -> String {
        let date = Calendar.current.date(
            bySettingHour: minuteOfDay / 60, minute: minuteOfDay % 60, second: 0, of: Date()
        ) ?? Date()
        return date.formatted(date: .omitted, time: .shortened)
    }

    // MARK: - Private

    private func schedule(minutes: Int) {
        cycleDuration = TimeInterval(minutes * 60)
        nextFire = Date().addingTimeInterval(cycleDuration)
        // If a break is active, the next tick freezes this fresh cycle.
        frozenRemaining = nil
    }

    private func startTicker() {
        // Checks once per second; comparing against a wall-clock date keeps it
        // correct after the Mac wakes from sleep.
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        timer.tolerance = 0.2
        RunLoop.main.add(timer, forMode: .common)
        ticker = timer
    }

    private func currentMinuteOfDay() -> Int {
        let c = Calendar.current.dateComponents([.hour, .minute], from: now)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }

    private func tick() {
        now = Date()
        let minute = currentMinuteOfDay()
        let current = breaks.first { $0.contains(minuteOfDay: minute) }
        if activeBreak != current { activeBreak = current }

        guard isRunning, !isShowingAlert else { return }

        if current != nil {
            // Freeze the countdown for the duration of the break.
            if frozenRemaining == nil, let nextFire {
                frozenRemaining = max(1, nextFire.timeIntervalSince(now))
            }
            return
        }

        if let remaining = frozenRemaining {
            // Break is over: resume from where we left off.
            nextFire = now.addingTimeInterval(remaining)
            frozenRemaining = nil
        }

        guard let nextFire, now >= nextFire else { return }
        presentReminder()
    }

    private func presentReminder() {
        guard !isShowingAlert else { return }
        isShowingAlert = true
        defer { isShowingAlert = false }

        let alert = NSAlert()
        alert.messageText = "Reminder"
        alert.informativeText = message
        alert.alertStyle = .informational
        // Use the app's own icon (from AppIcon.icns) in the popup.
        if let appIcon = NSApp.applicationIconImage {
            alert.icon = appIcon
        }
        let okButton = alert.addButton(withTitle: "OK")
        let snoozeButton = alert.addButton(withTitle: "Snooze \(Self.snoozeMinutes) min")

        // Keep the popup open for a minimum read time: both buttons (and their
        // Return key equivalent) stay disabled until the countdown ends.
        var lockTimer: Timer?
        if readLockSeconds > 0 {
            let unlockAt = Date().addingTimeInterval(TimeInterval(readLockSeconds))
            okButton.isEnabled = false
            snoozeButton.isEnabled = false
            okButton.title = "OK (\(readLockSeconds))"

            let timer = Timer(timeInterval: 0.25, repeats: true) { timer in
                MainActor.assumeIsolated {
                    let left = Int(unlockAt.timeIntervalSinceNow.rounded(.up))
                    if left <= 0 {
                        okButton.title = "OK"
                        okButton.isEnabled = true
                        snoozeButton.isEnabled = true
                        timer.invalidate()
                    } else {
                        okButton.title = "OK (\(left))"
                    }
                }
            }
            // .common includes the modal panel mode used by runModal().
            RunLoop.main.add(timer, forMode: .common)
            lockTimer = timer
        }
        defer { lockTimer?.invalidate() }

        NSApp.activate(ignoringOtherApps: true)
        alert.window.level = .floating
        let response = alert.runModal()

        // The next countdown starts after the popup is dismissed.
        if isRunning {
            let snoozed = response == .alertSecondButtonReturn
            schedule(minutes: snoozed ? Self.snoozeMinutes : intervalMinutes)
        }
    }
}
