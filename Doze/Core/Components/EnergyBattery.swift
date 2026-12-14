//
//  EnergyBattery.swift
//  Doze
//

import SwiftUI

/// Engraved line battery (from the illustration vocabulary): a thin outline, a small cap and
/// `cells` slots, the first `filled` of them in gold. Used by the energy selector and, later,
/// the energy column of the logs.
struct EnergyBattery: View {
    enum Orientation {
        /// Cap on the right; cells fill left to right.
        case horizontal
        /// Cap on top; cells fill bottom to top.
        case vertical
    }

    var cells = 5
    var filled: Int
    var orientation: Orientation = .horizontal
    /// Outline and cap.
    var outline: Color = .dozeStroke
    var fill: Color = .dozeAccent
    /// Empty slots, so every level still reads as a place you can tap.
    var empty: Color = .dozeSurface
    /// Outline width; 1.8 like the `icon_*` set.
    var lineWidth: CGFloat = 1.8
    /// Space between the outline and the cells, and between cells.
    var inset: CGFloat = DozeSpacing.s
    var gap: CGFloat = DozeSpacing.xs
    /// Outer corner radius; the cells follow it concentrically.
    var cornerRadius: CGFloat = DozeRadius.s

    /// Length of the cap along the battery's axis, for laying out things that line up with the cells.
    static func capLength(lineWidth: CGFloat = 1.8) -> CGFloat { lineWidth * 2.5 }

    var body: some View {
        let layout = orientation == .horizontal
            ? AnyLayout(HStackLayout(spacing: 0))
            : AnyLayout(VStackLayout(spacing: 0))

        layout {
            if orientation == .vertical { cap }
            bodyShape
            if orientation == .horizontal { cap }
        }
    }

    private var bodyShape: some View {
        let cellLayout = orientation == .horizontal
            ? AnyLayout(HStackLayout(spacing: gap))
            : AnyLayout(VStackLayout(spacing: gap))
        // Concentric corners: inner radius = outer radius − inset (never below 2).
        let cellRadius = max(1, cornerRadius - inset)

        return cellLayout {
            ForEach(cellOrder, id: \.self) { index in
                RoundedRectangle(cornerRadius: cellRadius, style: .continuous)
                    .fill(index < filled ? fill : empty)
            }
        }
        .padding(inset)
        .overlay {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(outline, lineWidth: lineWidth)
        }
    }

    /// Small cap: a third of the body's cross size, a short stub along the axis.
    private var cap: some View {
        GeometryReader { proxy in
            let cross = orientation == .horizontal ? proxy.size.height : proxy.size.width
            let length = cross / 3
            UnevenRoundedRectangle(
                cornerRadii: orientation == .horizontal
                    ? .init(topLeading: 0, bottomLeading: 0, bottomTrailing: 2, topTrailing: 2)
                    : .init(topLeading: 2, bottomLeading: 0, bottomTrailing: 0, topTrailing: 2),
                style: .continuous
            )
            .fill(outline)
            .frame(
                width: orientation == .horizontal ? proxy.size.width : length,
                height: orientation == .horizontal ? length : proxy.size.height
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(
            width: orientation == .horizontal ? Self.capLength(lineWidth: lineWidth) : nil,
            height: orientation == .vertical ? Self.capLength(lineWidth: lineWidth) : nil
        )
    }

    /// Horizontal batteries fill from the left; vertical ones from the bottom.
    private var cellOrder: [Int] {
        orientation == .horizontal ? Array(0..<cells) : Array((0..<cells).reversed())
    }
}

#Preview {
    VStack(spacing: DozeSpacing.xxl) {
        EnergyBattery(filled: 4, outline: .dozeGoldMuted)
            .frame(width: 220, height: 96)
        HStack(spacing: DozeSpacing.l) {
            ForEach(1...5, id: \.self) { level in
                EnergyBattery(cells: level, filled: level == 4 ? level : 0, orientation: .vertical, inset: DozeSpacing.xs, gap: 3)
                    .frame(width: 36, height: 64)
            }
        }
    }
    .padding()
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(.dozeCanvas)
    .preferredColorScheme(.dark)
}
