import XCTest
import SwiftUI
import WidgetKit
import HidrataCore

/// Desenha cada tamanho de widget (claro, escuro, sem dados, meta batida) para PNG e confere que renderiza.
/// Nao testa o WidgetKit em si (galeria, timeline): isso so se ve no aparelho.
@MainActor
final class WidgetRenderTests: XCTestCase {
    private let sizes: [(WidgetFamily, String, CGSize)] = [
        (.systemSmall, "pequeno", CGSize(width: 155, height: 155)),
        (.systemMedium, "medio", CGSize(width: 329, height: 155)),
        (.accessoryCircular, "bloqueio-circular", CGSize(width: 76, height: 76)),
        (.accessoryRectangular, "bloqueio-retangular", CGSize(width: 172, height: 76)),
    ]
    private let now = Date()

    private func render(_ snapshot: WidgetSnapshot?, family: WidgetFamily, size: CGSize, dark: Bool, name: String) throws {
        let bg = dark ? Color(red: 0.043, green: 0.086, blue: 0.133) : Color(red: 0.957, green: 0.980, blue: 1)
        let view = HidrataWidgetView(snapshot: snapshot, date: now, family: family) { style in
            AddBottleLabel(style: style)
        }
            .environment(\.colorScheme, dark ? .dark : .light)
            .padding(family.isAccessory ? 0 : 11)   // margem interna que o sistema poe nos widgets da tela inicial
            .frame(width: size.width, height: size.height)
            .background(family.isAccessory ? (dark ? Color.black : Color.gray.opacity(0.35)) : bg)
            .clipShape(RoundedRectangle(cornerRadius: family.isAccessory ? 18 : 22))
        let renderer = ImageRenderer(content: view)
        renderer.scale = 3
        let image = try XCTUnwrap(renderer.uiImage, "nao renderizou \(name)")
        XCTAssertEqual(image.size.width, size.width, accuracy: 1)
        // SHOTS_DIR nem sempre chega ao processo do app; sem ele grava na pasta temporaria do teste.
        let dir = ProcessInfo.processInfo.environment["SHOTS_DIR"] ?? NSTemporaryDirectory()
        if let png = image.pngData() {
            try png.write(to: URL(fileURLWithPath: dir).appendingPathComponent("80-widget-\(name).png"))
        }
    }

    func testEveryFamilyRendersInEveryState() throws {
        let partial = WidgetSnapshot(day: now, goalMl: 2750, bottleMl: 500, bottles: 3, streak: 5, name: "Nicolas")
        let done = WidgetSnapshot(day: now, goalMl: 2750, bottleMl: 500, bottles: 6, streak: 16, name: "Nicolas")
        for (family, label, size) in sizes {
            try render(partial, family: family, size: size, dark: false, name: "\(label)-parcial-claro")
            try render(partial, family: family, size: size, dark: true, name: "\(label)-parcial-escuro")
            try render(done, family: family, size: size, dark: false, name: "\(label)-meta-batida")
            try render(nil, family: family, size: size, dark: false, name: "\(label)-sem-dados")
        }
    }
}

private extension WidgetFamily {
    var isAccessory: Bool { self == .accessoryCircular || self == .accessoryRectangular }
}
