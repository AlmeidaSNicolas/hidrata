import Foundation

/// Perfil do usuario ja validado.
public struct Profile: Codable, Equatable {
    public let name: String
    public let heightMeters: Double
    public let bottleMl: Int
    public let wake: TimeOfDay
    public let sleep: TimeOfDay

    public static let defaultWake = TimeOfDay(hour: 8, minute: 0)
    public static let defaultSleep = TimeOfDay(hour: 22, minute: 0)

    public init(name: String, heightMeters: Double, bottleMl: Int,
                wake: TimeOfDay = Profile.defaultWake, sleep: TimeOfDay = Profile.defaultSleep) {
        self.name = name
        self.heightMeters = heightMeters
        self.bottleMl = bottleMl
        self.wake = wake
        self.sleep = sleep
    }

    // Perfis salvos antes dos horarios existirem nao tem wake/sleep: usa os padroes.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decode(String.self, forKey: .name)
        heightMeters = try c.decode(Double.self, forKey: .heightMeters)
        bottleMl = try c.decode(Int.self, forKey: .bottleMl)
        wake = try c.decodeIfPresent(TimeOfDay.self, forKey: .wake) ?? Profile.defaultWake
        sleep = try c.decodeIfPresent(TimeOfDay.self, forKey: .sleep) ?? Profile.defaultSleep
    }
}

public enum ProfileError: Error, Equatable {
    case emptyName
    case invalidHeightFormat
    case heightOutOfRange
    case invalidBottleFormat
    case bottleOutOfRange
    case invalidSchedule   // horarios invalidos ou janela acordado curta demais
}

public enum ProfileValidator {
    public static let heightRange: ClosedRange<Double> = 1.00...2.50
    public static let bottleRange: ClosedRange<Int> = 100...2000
    /// Tempo minimo acordado por dia: abaixo disso nao ha como espalhar os lembretes.
    public static let minAwakeMinutes = 4 * 60

    /// Aceita "1,89" e "1.89". Rejeita "1,8,9", "abc", "nan", "inf", vazio.
    public static func parseDecimal(_ text: String) -> Double? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let normalized = trimmed.replacingOccurrences(of: ",", with: ".")
        // so digitos e no maximo um ponto
        guard normalized.filter({ $0 == "." }).count <= 1,
              normalized.allSatisfy({ $0.isASCII && ($0.isNumber || $0 == ".") }),
              normalized.contains(where: { $0.isNumber }),
              let value = Double(normalized), value.isFinite else { return nil }
        return value
    }

    /// O nome so e aparado nas pontas; acentos e cedilha sao preservados.
    public static func validate(name: String, heightText: String, bottleText: String,
                                wake: TimeOfDay = Profile.defaultWake,
                                sleep: TimeOfDay = Profile.defaultSleep) throws -> Profile {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty else { throw ProfileError.emptyName }

        guard let height = parseDecimal(heightText) else { throw ProfileError.invalidHeightFormat }
        guard heightRange.contains(height) else { throw ProfileError.heightOutOfRange }

        let bottleTrimmed = bottleText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let bottle = Int(bottleTrimmed) else { throw ProfileError.invalidBottleFormat }
        guard bottleRange.contains(bottle) else { throw ProfileError.bottleOutOfRange }

        guard wake.isValid, sleep.isValid,
              awakeMinutes(wake: wake, sleep: sleep) >= minAwakeMinutes else { throw ProfileError.invalidSchedule }

        return Profile(name: cleanName, heightMeters: height, bottleMl: bottle, wake: wake, sleep: sleep)
    }

    /// Minutos acordado entre acordar e dormir (dormir "antes" de acordar = depois da meia-noite).
    public static func awakeMinutes(wake: TimeOfDay, sleep: TimeOfDay) -> Int {
        ((sleep.minutesSinceMidnight - wake.minutesSinceMidnight) % 1440 + 1440) % 1440
    }
}
