import SwiftUI
import HidrataCore

/// Forma em coordenadas de uma caixa 120 x 130, escalada para o tamanho real.
struct DesignShape: Shape {
    let build: @Sendable (inout Path) -> Void
    func path(in rect: CGRect) -> Path {
        var p = Path()
        build(&p)
        return p.applying(CGAffineTransform(scaleX: rect.width / 120, y: rect.height / 130))
    }
}

/// O corpo da gota (mesmo desenho da previa: ponta no topo, base semicircular).
struct DropShape: Shape {
    func path(in rect: CGRect) -> Path {
        DesignShape { p in
            let k = 0.5523 * 42.0   // constante para aproximar semicirculo com curvas de Bezier
            p.move(to: CGPoint(x: 60, y: 6))
            p.addCurve(to: CGPoint(x: 18, y: 86), control1: CGPoint(x: 60, y: 6), control2: CGPoint(x: 18, y: 56))
            p.addCurve(to: CGPoint(x: 60, y: 128), control1: CGPoint(x: 18, y: 86 + k), control2: CGPoint(x: 60 - k, y: 128))
            p.addCurve(to: CGPoint(x: 102, y: 86), control1: CGPoint(x: 60 + k, y: 128), control2: CGPoint(x: 102, y: 86 + k))
            p.addCurve(to: CGPoint(x: 60, y: 6), control1: CGPoint(x: 102, y: 56), control2: CGPoint(x: 60, y: 6))
            p.closeSubpath()
        }.path(in: rect)
    }
}

/// Mascote. Tudo desenhado em codigo; `skinId` escolhe o acessorio.
struct GotinhaView: View {
    @Environment(\.palette) private var palette
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var skinId: String = ShopCatalog.defaultSkinId
    var cheering = false
    @State private var bob = false

    var body: some View {
        GeometryReader { geo in
            let s = geo.size.width / 120
            ZStack {
                DropShape().fill(palette.water)
                // olhos
                Circle().fill(.white).frame(width: 12 * s, height: 12 * s).position(x: 46 * s, y: 82 * s)
                Circle().fill(.white).frame(width: 12 * s, height: 12 * s).position(x: 74 * s, y: 82 * s)
                // sorriso (aberto quando comemora)
                if cheering {
                    DesignShape { p in
                        p.move(to: CGPoint(x: 42, y: 96))
                        p.addQuadCurve(to: CGPoint(x: 78, y: 96), control: CGPoint(x: 60, y: 122))
                        p.closeSubpath()
                    }.fill(.white)
                } else {
                    DesignShape { p in
                        p.move(to: CGPoint(x: 46, y: 98))
                        p.addQuadCurve(to: CGPoint(x: 74, y: 98), control: CGPoint(x: 60, y: 112))
                    }.stroke(.white, style: StrokeStyle(lineWidth: 5 * s, lineCap: .round))
                }
                accessory(scale: s)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .aspectRatio(120.0 / 130.0, contentMode: .fit)
        .offset(y: bob ? -3 : 0)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) { bob = true }
        }
        .accessibilityHidden(true)   // decorativa; o texto ao lado diz o que importa
    }

    @ViewBuilder private func accessory(scale s: CGFloat) -> some View {
        switch skinId {
        case "skin_glasses":
            ZStack {
                Circle().stroke(Color(hex: 0x0F2740), lineWidth: 3.5 * s).frame(width: 22 * s, height: 22 * s).position(x: 46 * s, y: 82 * s)
                Circle().stroke(Color(hex: 0x0F2740), lineWidth: 3.5 * s).frame(width: 22 * s, height: 22 * s).position(x: 74 * s, y: 82 * s)
                DesignShape { p in
                    p.move(to: CGPoint(x: 57, y: 80)); p.addLine(to: CGPoint(x: 63, y: 80))
                }.stroke(Color(hex: 0x0F2740), style: StrokeStyle(lineWidth: 3.5 * s, lineCap: .round))
            }
        case "skin_cap":
            ZStack {
                DesignShape { p in   // cupula + aba
                    p.move(to: CGPoint(x: 38, y: 56))
                    p.addCurve(to: CGPoint(x: 82, y: 56), control1: CGPoint(x: 38, y: 20), control2: CGPoint(x: 82, y: 20))
                    p.closeSubpath()
                }.fill(palette.coral)
                DesignShape { p in
                    p.addRoundedRect(in: CGRect(x: 70, y: 52, width: 34, height: 8), cornerSize: CGSize(width: 4, height: 4))
                }.fill(palette.coral)
            }
        case "skin_crown":
            DesignShape { p in
                p.move(to: CGPoint(x: 42, y: 30))
                p.addLine(to: CGPoint(x: 36, y: 4)); p.addLine(to: CGPoint(x: 50, y: 16))
                p.addLine(to: CGPoint(x: 60, y: 0)); p.addLine(to: CGPoint(x: 70, y: 16))
                p.addLine(to: CGPoint(x: 84, y: 4)); p.addLine(to: CGPoint(x: 78, y: 30))
                p.closeSubpath()
            }.fill(palette.gold)
        default:
            EmptyView()
        }
    }
}
