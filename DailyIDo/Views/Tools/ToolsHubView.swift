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
    }

    @StateObject private var subscriptionService = SubscriptionService.shared
    @ObservedObject private var store = TimelineStore.shared
    @AppStorage("tools.selectedTool") private var selectedTool: Tool = .timeline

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

/// Same look as the Checklist / Favorites toggle.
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
                    Text(tool.title)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundColor(selected == tool ? Color(hex: Constants.Colors.primaryText) : Color(hex: Constants.Colors.secondaryText))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(selected == tool ? Color.white : Color.clear)
                                .shadow(color: selected == tool ? .black.opacity(0.06) : .clear, radius: 4, x: 0, y: 2)
                        )
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
        .padding(4)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color(hex: Constants.Colors.cardBackground))
        )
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
