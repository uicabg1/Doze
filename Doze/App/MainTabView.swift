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
        case .wakeUp: return "WakeUpTime"
        case .bedTime: return "BedTime"
        case .logs: return "Logs"
        case .energyRegister: return "EnergyRegister"
        case .settings: return "settings"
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

struct TabBarButton: View {
    let tab: Tabs
    var isSelected: Bool = true
    
    var body: some View {
        Image(tab.iconName)
            .resizable()
            .frame(width: 28, height: 28)
            .foregroundStyle(isSelected ? .dozeOnAccent : .white.opacity(0.35))
            .padding(12)
            .background {
                if isSelected {
                    Circle()
                        .fill(.dozeAccent)
                        .shadow(color: .dozeAccent.opacity(0.30), radius: 8, x: 0, y: 3)
                }
            }
    }
}

struct MainTabView: View {
    @State private var selectedTab: Tabs = Tabs.fromLaunchArgument() ?? .wakeUp
    /// Measured height of the custom bar. TabView pages don't inherit an outer
    /// `safeAreaInset`, so each page reserves this space itself.
    @State private var tabBarHeight: CGFloat = 0
    
    var body: some View {
        TabView(selection: $selectedTab) {
            ForEach(Tabs.allCases) { tab in
                Group {
                    switch tab {
                    case .wakeUp: WakeUpView()
                    case .bedTime: BedTimeView()
                    case .logs: LogsView(onRateEnergy: { selectedTab = .energyRegister })
                    case .energyRegister: EnergyRegisterView()
                    case .settings: SettingsView()
                    }
                }
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    Color.clear.frame(height: tabBarHeight)
                }
                .tag(tab)
                .toolbar(.hidden, for: .tabBar)
            }
        }
        .background { Color.dozeCanvas.ignoresSafeArea() }
        .overlay(alignment: .bottom) {
            HStack {
                ForEach(Tabs.allCases) { tab in
                    Button {
                        selectedTab = tab
                    } label: {
                        TabBarButton(tab: tab, isSelected: selectedTab == tab)
                    }
                    .frame(maxWidth: .infinity)
                    .animation(.spring(response: 0.3, dampingFraction: 0.7), value: selectedTab)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 15)
            .background(.dozeBackground)
            .overlay(alignment: .top) {
                Rectangle()
                    .fill(Color.white.opacity(0.08))
                    .frame(height: 1.25)
            }
            .background {
                GeometryReader { proxy in
                    Color.clear.preference(key: TabBarHeightKey.self, value: proxy.size.height)
                }
            }
        }
        .onPreferenceChange(TabBarHeightKey.self) { tabBarHeight = $0 }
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
