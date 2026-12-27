import CoreHaptics

/// Kanaf's success: felt, not heard. Three taps rising in strength and sharpness, then a short soft swell,
/// like a little rising tune played on the Taptic Engine. Written with Apple's Core Haptics.
/// Falls back to the standard success haptic on a phone without Core Haptics.
enum SuccessHaptic {
    /// Everything that touches the engine runs here, never on the main thread: starting the engine
    /// waits on the haptic server, and two buzzes in a row (adding a habit to quit: the explosion, then
    /// the leaving moment) used to freeze the screen while it did.
    private static let queue = DispatchQueue(label: "kanaf.haptics", qos: .userInitiated)
    nonisolated(unsafe) private static var engine: CHHapticEngine?

    static let supported: Bool = CHHapticEngine.capabilitiesForHardware().supportsHaptics

    static func play() { run(pattern) }

    /// Logging or adding a habit: an explosion. One big hit, a deep rumble that fades,
    /// then a crackle of small taps scattering out, like fireworks.
    static func explode() { run(explosion) }

    private static func run(_ pattern: CHHapticPattern) {
        guard supported else { return }
        queue.async {
            do {
                if engine == nil {
                    let made = try CHHapticEngine()
                    made.isAutoShutdownEnabled = true                 // sleeps between buzzes, saves battery
                    made.resetHandler = { queue.async { try? made.start() } }
                    made.stoppedHandler = { _ in }                    // auto-shutdown: started again on the next buzz
                    engine = made
                }
                try engine?.start()
                let player = try engine?.makePlayer(with: pattern)
                try player?.start(atTime: CHHapticTimeImmediate)
            } catch {}
        }
    }

    private static let explosion: CHHapticPattern = {
        func tap(_ time: TimeInterval, _ intensity: Float, _ sharpness: Float) -> CHHapticEvent {
            CHHapticEvent(eventType: .hapticTransient, parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness),
            ], relativeTime: time)
        }
        let boom = tap(0, 1.0, 0.35)
        let rumble = CHHapticEvent(eventType: .hapticContinuous, parameters: [
            CHHapticEventParameter(parameterID: .hapticIntensity, value: 1.0),
            CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.1),
        ], relativeTime: 0.01, duration: 0.55)
        let fade = CHHapticParameterCurve(parameterID: .hapticIntensityControl, controlPoints: [
            .init(relativeTime: 0, value: 0.9), .init(relativeTime: 0.15, value: 0.55), .init(relativeTime: 0.55, value: 0),
        ], relativeTime: 0.01)
        // The crackle: quick, bright, scattered, getting softer.
        let sparks: [(TimeInterval, Float)] = [(0.22, 0.8), (0.29, 0.6), (0.34, 0.75), (0.41, 0.5), (0.47, 0.55),
                                               (0.55, 0.4), (0.62, 0.35), (0.71, 0.25), (0.80, 0.2)]
        let crackle = sparks.map { tap($0.0, $0.1, 0.9) }
        return try! CHHapticPattern(events: [boom, rumble] + crackle, parameterCurves: [fade])
    }()

    private static let pattern: CHHapticPattern = {
        func tap(_ time: TimeInterval, _ intensity: Float, _ sharpness: Float) -> CHHapticEvent {
            CHHapticEvent(eventType: .hapticTransient, parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness),
            ], relativeTime: time)
        }
        let swell = CHHapticEvent(eventType: .hapticContinuous, parameters: [
            CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.45),
            CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.2),
        ], relativeTime: 0.24, duration: 0.22)
        let fade = CHHapticParameterCurve(parameterID: .hapticIntensityControl, controlPoints: [
            .init(relativeTime: 0, value: 1), .init(relativeTime: 0.22, value: 0),
        ], relativeTime: 0.24)
        return try! CHHapticPattern(events: [tap(0, 0.55, 0.4), tap(0.09, 0.75, 0.6), tap(0.18, 1.0, 0.85), swell],
                                    parameterCurves: [fade])
    }()
}
