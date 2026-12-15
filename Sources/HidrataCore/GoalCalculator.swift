import Foundation

/// Troque a formula implementando este protocolo.
public protocol GoalCalculator {
    /// Meta diaria em ml. `weightKg` opcional.
    func dailyGoalMl(heightMeters: Double, weightKg: Double?) -> Int
}

/// ~35 ml por kg. Sem peso, usa o peso ideal por IMC 22 (22 * altura^2).
/// Resultado arredondado para multiplos de 50 ml.
public struct WeightBasedGoalCalculator: GoalCalculator {
    public static let mlPerKg = 35.0
    public static let referenceBMI = 22.0
    public static let roundingStepMl = 50

    public init() {}

    public func dailyGoalMl(heightMeters: Double, weightKg: Double?) -> Int {
        let weight: Double
        if let w = weightKg, w.isFinite, w > 0 {
            weight = w
        } else {
            weight = Self.referenceBMI * heightMeters * heightMeters
        }
        let raw = weight * Self.mlPerKg
        let step = Double(Self.roundingStepMl)
        return Int((raw / step).rounded()) * Self.roundingStepMl
    }
}
