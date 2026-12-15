import SwiftUI
import WatchKit

@main
struct TrainingTrackerWatchApp: App {
    var body: some Scene {
        WindowGroup {
            WatchWorkoutView()
        }
    }
}

struct WatchWorkoutView: View {
    @Environment(\.scenePhase) private var scenePhase

    @State private var restDuration: Int = WorkoutStore.shared.loadRestSeconds()
    @State private var restEndDate: Date? = nil

    private let timer = Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { timeline in
            let remaining = remainingSeconds(at: timeline.date)
            let isTimerRunning = restEndDate != nil && remaining > 0

            VStack(spacing: 10) {
                Text(isTimerRunning ? "\(remaining) с" : "Отдых \(restDuration) с")
                    .font(.title2.bold().monospacedDigit())

                Button {
                    WKInterfaceDevice.current().play(.click)
                    if isTimerRunning {
                        restEndDate = nil
                    } else {
                        restEndDate = Date().addingTimeInterval(TimeInterval(restDuration))
                    }
                } label: {
                    Text(isTimerRunning ? "Стоп" : "Начать отдых")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(isTimerRunning ? .gray : .cyan)

                if isTimerRunning, let end = restEndDate {
                    Button("+15 с") {
                        WKInterfaceDevice.current().play(.click)
                        restEndDate = max(Date(), end).addingTimeInterval(15)
                    }
                    .buttonStyle(.bordered)
                }
            }
            .padding(.horizontal, 6)
        }
        .onReceive(timer) { _ in
            checkTimerCompletion()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                restDuration = WorkoutStore.shared.loadRestSeconds()
                checkTimerCompletion()
            }
        }
    }

    private func remainingSeconds(at now: Date) -> Int {
        guard let end = restEndDate else { return restDuration }
        return max(0, Int(ceil(end.timeIntervalSince(now))))
    }

    private func checkTimerCompletion() {
        guard let end = restEndDate else { return }
        if Date() >= end {
            restEndDate = nil
            playTripleNotificationHaptic()
        }
    }

    private func playTripleNotificationHaptic() {
        for pulse in 0..<3 {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(pulse) * 0.45) {
                WKInterfaceDevice.current().play(.notification)
            }
        }
    }
}
