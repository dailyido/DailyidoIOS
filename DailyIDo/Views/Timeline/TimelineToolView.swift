import SwiftUI

/// The Timeline side of the Tools tab: intro → questionnaire (full screen) →
/// generated timeline.
struct TimelineToolView: View {
    @ObservedObject var store: TimelineStore
    /// Free users see the intro with an unlock button.
    let isLocked: Bool
    let onUnlock: () -> Void

    @State private var showQuestionnaire = false
    @State private var questionnaireStart = 0
    @AppStorage("timeline.lastQuestionnairePage") private var lastPage = 0

    var body: some View {
        Group {
            if isLocked {
                TimelineIntroView(store: store, isLocked: true, onStart: onUnlock, onBuild: {})
            } else if !store.isLoaded {
                LoadingSpinner()
            } else if store.isBuilt {
                TimelineDayView(store: store) {
                    openQuestionnaire(at: 0)
                }
            } else {
                TimelineIntroView(store: store, onStart: start, onBuild: build)
            }
        }
        .fullScreenCover(isPresented: $showQuestionnaire) {
            TimelineQuestionnaireScreen(store: store, startPage: questionnaireStart, onBuild: build)
        }
    }

    private func start() {
        if !store.hasStarted {
            AnalyticsService.shared.logTimelineQuestionnaireStarted()
            lastPage = 0
        }
        openQuestionnaire(at: lastPage)
    }

    private func openQuestionnaire(at page: Int) {
        lastPage = page
        questionnaireStart = page
        showQuestionnaire = true
    }

    private func build() {
        HapticManager.shared.success()
        store.markBuilt()
        showQuestionnaire = false
    }
}

/// The questionnaire, full screen over the Tools tab. Answers save as they're
/// made, so closing never loses anything.
private struct TimelineQuestionnaireScreen: View {
    @ObservedObject var store: TimelineStore
    let startPage: Int
    let onBuild: () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            TimelineQuestionnaireView(store: store, startPage: startPage, onBuild: onBuild)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .navigationBarLeading) {
                        Button(action: {
                            HapticManager.shared.buttonTap()
                            dismiss()
                        }) {
                            if store.isBuilt {
                                HStack(spacing: 4) {
                                    Image(systemName: "chevron.left")
                                        .font(.system(size: 16, weight: .semibold))
                                    Text("Timeline")
                                        .font(.system(size: 16))
                                }
                                .foregroundColor(TimelineStyle.ink)
                            } else {
                                Image(systemName: "xmark")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundColor(TimelineStyle.ink)
                            }
                        }
                    }
                    ToolbarItem(placement: .principal) {
                        Text("Timeline Builder")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(TimelineStyle.ink)
                    }
                }
        }
    }
}

struct TimelineIntroView: View {
    @ObservedObject var store: TimelineStore
    var isLocked = false
    let onStart: () -> Void
    let onBuild: () -> Void

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                Image("champagne-glasses")
                    .resizable()
                    .scaledToFit()
                    .frame(height: 72)
                    .padding(.top, 4)

                VStack(spacing: 10) {
                    Text("Build your wedding\nweekend timeline")
                        .font(TimelineStyle.title(36))
                        .foregroundColor(TimelineStyle.ink)
                        .multilineTextAlignment(.center)

                    Text("Answer some simple questions and have your wedding timeline tailored to your big day, with the same expert guidance Jamie and Heather bring to every wedding they plan.")
                        .font(.system(size: 16))
                        .foregroundColor(TimelineStyle.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }

                VStack(alignment: .leading, spacing: 14) {
                    feature("clock.fill", "Hair & makeup through the last dance")
                    feature("sun.horizon.fill", "Sunset photos timed to your venue")
                    feature("arrow.left.arrow.right", "Undecided on a first look? See your day both ways")
                    feature("hand.tap.fill", "Adjust any time, and everything after it follows")
                }
                .padding(18)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 18).fill(TimelineStyle.cream))
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 24)
        }
        // The buttons stay pinned to the bottom so they're never below the fold.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 12) {
                PrimaryButton(title: startTitle, action: onStart)
                if !isLocked && store.hasStarted && store.questionnaire.isReadyToBuild {
                    SecondaryButton(title: "Build with what I've answered", action: onBuild)
                }
                Text("This will take 5–10 minutes")
                    .font(.system(size: 13))
                    .foregroundColor(TimelineStyle.secondary)
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 12)
            .background(
                Color(hex: Constants.Colors.background)
                    .shadow(color: .black.opacity(0.06), radius: 8, x: 0, y: -4)
                    .ignoresSafeArea(edges: .bottom)
            )
        }
        .background(Color(hex: Constants.Colors.background).ignoresSafeArea())
    }

    private var startTitle: String {
        if isLocked { return "Unlock with Pro" }
        return store.hasStarted ? "Continue" : "Get started"
    }

    private func feature(_ icon: String, _ text: String) -> some View {
        ToolFeatureRow(icon: icon, text: text)
    }
}

#Preview {
    TimelineToolView(store: TimelineStore.shared, isLocked: false, onUnlock: {})
}
