import SwiftUI

/// The center tab: the couple's planning tools, one switch apart. Both are Pro;
/// free users see what each tool does with an unlock button.
struct ToolsHubView: View {
    enum Tool: String, CaseIterable {
        case timeline = "timeline_builder"
        case budget = "budget_tracker"

        var title: String {
            switch self {
            case .timeline: return "Timeline"
            case .budget: return "Budget"
            }
        }

        var icon: String {
            switch self {
            case .timeline: return "clock"
            case .budget: return "dollarsign.circle"
            }
        }
    }

    @StateObject private var subscriptionService = SubscriptionService.shared
    @ObservedObject private var store = TimelineStore.shared
    @AppStorage("tools.selectedTool") private var selectedTool: Tool = .timeline
    @State private var showSettings = false

    var onRestartTutorial: (() -> Void)?

    private var isLocked: Bool { !subscriptionService.isSubscribed }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ToolSwitcher(selected: $selectedTool)
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                    .padding(.bottom, 8)

                Group {
                    switch selectedTool {
                    case .timeline:
                        TimelineToolView(store: store, isLocked: isLocked, onUnlock: unlock)
                    case .budget:
                        if isLocked {
                            BudgetLockedView(onUnlock: unlock)
                        } else if !store.isLoaded {
                            LoadingSpinner()
                        } else {
                            BudgetTrackerView(store: store)
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .background(Color(hex: Constants.Colors.background).ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(action: {
                        HapticManager.shared.buttonTap()
                        AnalyticsService.shared.logSettingsOpened()
                        showSettings = true
                    }) {
                        Image(systemName: "gearshape")
                            .font(.system(size: 18, weight: .medium))
                            .foregroundColor(Color(hex: Constants.Colors.buttonPrimary))
                    }
                    .accessibilityLabel("Settings")
                }
            }
        }
        .sheet(isPresented: $showSettings) {
            SettingsView(onDone: {
                showSettings = false
            }, onRestartTutorial: {
                showSettings = false
                // Let the sheet finish closing before switching tabs.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    onRestartTutorial?()
                }
            })
        }
        .task {
            await store.load()
        }
        .onAppear {
            AnalyticsService.shared.logToolOpened(selectedTool.rawValue)
        }
        .onChange(of: selectedTool) { tool in
            AnalyticsService.shared.logToolOpened(tool.rawValue)
        }
    }

    private func unlock() {
        Task { await subscriptionService.showProBadgePaywall() }
    }
}

/// The selected tool is filled in so it's clear which one you're in.
private struct ToolSwitcher: View {
    @Binding var selected: ToolsHubView.Tool

    var body: some View {
        HStack(spacing: 0) {
            ForEach(ToolsHubView.Tool.allCases, id: \.self) { tool in
                Button(action: {
                    HapticManager.shared.buttonTap()
                    withAnimation(.easeInOut(duration: 0.2)) {
                        selected = tool
                    }
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: tool.icon)
                            .font(.system(size: 13, weight: .semibold))
                        Text(tool.title)
                            .font(.system(size: 15, weight: .semibold))
                    }
                    .foregroundColor(selected == tool ? .white : TimelineStyle.ink)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(
                        RoundedRectangle(cornerRadius: 9)
                            .fill(selected == tool ? TimelineStyle.ink : Color.clear)
                            .shadow(color: selected == tool ? .black.opacity(0.12) : .clear, radius: 4, x: 0, y: 2)
                    )
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
        .padding(4)
        .background(RoundedRectangle(cornerRadius: 12).fill(TimelineStyle.cream))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(TimelineStyle.border, lineWidth: 1))
    }
}

/// One line of a tool's "what you get" list.
struct ToolFeatureRow: View {
    let icon: String
    let text: String

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 16))
                .foregroundColor(TimelineStyle.rose)
                .frame(width: 24)
            Text(text)
                .font(.system(size: 15, weight: .medium))
                .foregroundColor(TimelineStyle.text)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

#Preview {
    ToolsHubView()
}
