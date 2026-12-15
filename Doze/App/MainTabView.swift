//
//  MainTabView.swift
//  Doze
//
//  Created by Gadiel Uicab on 02/11/26.
//

import Foundation
import SwiftUI

enum Tabs: Equatable, Hashable, Identifiable, CaseIterable {
    case wakeUp
    case bedTime
    case logs
    case energyRegister
    case settings

    var id: Int { self.hashValue }

    var title: String {
        switch self {
        case .wakeUp: return "Wake up"
        case .bedTime: return "Bedtime"
        case .logs: return "Logs"
        case .energyRegister: return "Energy"
        case .settings: return "Settings"
        }
    }

    var iconName: String {
        switch self {
        case .wakeUp: return "icon_wakeup"
        case .bedTime: return "icon_bedtime"
        case .logs: return "icon_logs"
        case .energyRegister: return "icon_energy"
        case .settings: return "icon_settings"
        }
    }

    /// How far a hidden page waits beside the selected one. Small on purpose:
    /// it reads as direction, not as a carousel (tabs are peers).
    static let pageShift: CGFloat = DozeSpacing.s

    /// Where this page rests while `selected` is on screen: pages to the right
    /// of it wait `pageShift` to the right, the left ones to the left. Animating
    /// between these offsets makes the incoming page arrive from the side of the
    /// tab you tapped and the outgoing one leave the other way.
    /// Wake-up and Bedtime are twins with the cycle arc in the same place, so
    /// between them nothing shifts: the arc stays put and transforms (sun to
    /// moon) instead of showing two arcs side by side.
    func restingOffset(selected: Tabs) -> CGFloat {
        guard self != selected else { return 0 }
        if sharesCycleLayout && selected.sharesCycleLayout { return 0 }
        return position > selected.position ? Self.pageShift : -Self.pageShift
    }

    /// The two screens built around the cycle arc.
    private var sharesCycleLayout: Bool { self == .wakeUp || self == .bedTime }

    private var position: Int { Tabs.allCases.firstIndex(of: self) ?? 0 }

    /// Reads `-initialTab <case>` from the launch arguments (Debug only).
    /// Used by scripts/capture_tabs.sh to open the app on a specific tab.
    static func fromLaunchArgument() -> Tabs? {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-initialTab"), i + 1 < args.count else { return nil }
        return Tabs.allCases.first { "\($0)" == args[i + 1] }
        #else
        return nil
        #endif
    }
}

/// A tab icon: gold when selected, tertiary otherwise. The selected one also
/// carries the gold mark that stands on the bar's horizon.
struct TabBarButton: View {
    let tab: Tabs
    var isSelected: Bool
    var namespace: Namespace.ID

    var body: some View {
        Image(tab.iconName)
            .resizable()
            .frame(width: 28, height: 28)
            .foregroundStyle(isSelected ? .dozeAccent : .dozeTextTertiary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, DozeSpacing.l)
            .overlay(alignment: .top) {
                if isSelected {
                    Rectangle()
                        .fill(.dozeAccent)
                        .frame(width: 20, height: 2)
                        .matchedGeometryEffect(id: "selectedTabMark", in: namespace)
                }
            }
            .contentShape(Rectangle())
    }
}

struct MainTabView: View {
    @State private var selectedTab: Tabs = Tabs.fromLaunchArgument() ?? .wakeUp
    /// Measured height of the custom bar. Each page reserves this space itself.
    @State private var tabBarHeight: CGFloat = 0
    @Namespace private var tabNamespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        // Every page stays alive (a note half written in Energy, the night picked
        // in Logs); the hidden ones are transparent, untouchable and paused.
        ZStack {
            ForEach(Tabs.allCases) { tab in
                let isSelected = selectedTab == tab
                page(for: tab)
                    .safeAreaInset(edge: .bottom, spacing: 0) {
                        Color.clear.frame(height: tabBarHeight)
                    }
                    .opacity(isSelected ? 1 : 0)
                    .offset(x: reduceMotion ? 0 : tab.restingOffset(selected: selectedTab))
                    .allowsHitTesting(isSelected)
                    .accessibilityHidden(!isSelected)
                    .environment(\.isPageVisible, isSelected)
            }
        }
        .animation(reduceMotion ? .dozeReduced : .dozeSmooth, value: selectedTab)
        .background { Color.dozeCanvas.ignoresSafeArea() }
        .overlay(alignment: .bottom) { tabBar }
        .onPreferenceChange(TabBarHeightKey.self) { tabBarHeight = $0 }
        .sensoryFeedback(.selection, trigger: selectedTab)
        // "I'm up" on the alarm logged the night: open Energy to rate it.
        .onChange(of: AlarmState.shared.confirmationCount) { selectedTab = .energyRegister }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { AlarmState.shared.refresh() }
        }
    }

    @ViewBuilder
    private func page(for tab: Tabs) -> some View {
        switch tab {
        case .wakeUp: WakeUpView()
        case .bedTime: BedTimeView()
        case .logs: LogsView(onRateEnergy: { selectedTab = .energyRegister })
        case .energyRegister: EnergyRegisterView()
        case .settings: SettingsView()
        }
    }

    private var tabBar: some View {
        HStack(spacing: 0) {
            ForEach(Tabs.allCases) { tab in
                let isSelected = selectedTab == tab
                Button {
                    selectedTab = tab
                } label: {
                    TabBarButton(tab: tab, isSelected: isSelected, namespace: tabNamespace)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.title)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .animation(reduceMotion ? .dozeReduced : .dozeSnappy, value: selectedTab)
        .padding(.horizontal, DozeSpacing.s)
        // The horizon: a hairline the selected mark stands on.
        .background(alignment: .top) {
            Rectangle()
                .fill(.dozeStroke)
                .frame(height: 1)
        }
        .background(.dozeBackground)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isTabBar)
        .background {
            GeometryReader { proxy in
                Color.clear.preference(key: TabBarHeightKey.self, value: proxy.size.height)
            }
        }
    }
}

private struct TabBarHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

#Preview {
    MainTabView()
        .preferredColorScheme(.dark)
}