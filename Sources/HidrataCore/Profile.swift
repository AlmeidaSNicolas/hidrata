import Foundation

/// Perfil do usuario ja validado.
public struct Profile: Codable, Equatable {
    public let name: String
    public let heightMeters: Double
    public let bottleMl: Int

    public init(name: String, heightMeters: Double, bottleMl: Int) {
        self.name = name
        self.heightMeters = heightMeters
        self.bottleMl = bottleMl
    }
}

public enum ProfileError: Error, Equatable {
    case emptyName
    case invalidHeightFormat
    case heightOutOfRange
    case invalidBottleFormat
    case bottleOutOfRange
}

public enum ProfileValidator {
    public static let heightRange: ClosedRange<Double> = 1.00...2.50
    public static let bottleRange: ClosedRange<Int> = 100...2000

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
    public static func validate(name: String, heightText: String, bottleText: String) throws -> Profile {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty else { throw ProfileError.emptyName }

        guard let height = parseDecimal(heightText) else { throw ProfileError.invalidHeightFormat }
        guard heightRange.contains(height) else { throw ProfileError.heightOutOfRange }

        let bottleTrimmed = bottleText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let bottle = Int(bottleTrimmed) else { throw ProfileError.invalidBottleFormat }
        guard bottleRange.contains(bottle) else { throw ProfileError.bottleOutOfRange }

        return Profile(name: cleanName, heightMeters: height, bottleMl: bottle)
    }
}
