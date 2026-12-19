import BeanlineKit
import SwiftUI

/// Three tabs plus a separate "+" in one glass container (REDESIGN § 4), on the light of the day.
///
/// The pages stay alive (scroll positions, expanded days) and only the visible one is
/// interactive and exposed to VoiceOver.
struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(SettingsStore.self) private var settings
    @Environment(\.colorScheme) private var systemColorScheme

    var body: some View {
        #if DEBUG
        if WidgetGallery.isRequested {
            WidgetGallery()
        } else {
            content
        }
        #else
        content
        #endif
    }

    @ViewBuilder
    private var content: some View {
        @Bindable var model = model
        // Reading `dataVersion` re-evaluates the content after every change, so a drink logged
        // mid-minute is counted at once (the timeline date would still be the minute's start).
        let _ = model.dataVersion
        TimelineView(.everyMinute) { timeline in
            let now = AppClock.shifted(max(timeline.date, Date.now))
            let atmosphere = Atmosphere(at: now, bedtime: settings.bedtime, colorScheme: systemColorScheme)
            ZStack {
                page(.now) { NowView(now: now) }
                page(.history) { HistoryView(now: now) }
                page(.drinks) { DrinksView() }
            }
            // The content ends at the bar, so the toast floats just above it without
            // pushing anything up.
            .overlay(alignment: .bottom) {
                if let toast = model.toast {
                    UndoToast(toast: toast)
                        .padding(.horizontal, 20)
                        .padding(.bottom, 12)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                BottomBar()
                    .padding(.horizontal, 20)
                    .padding(.bottom, 4)
            }
            .atmosphere(atmosphere)
            .sheet(item: $model.pour) { request in
                PourSheet(request: request, now: now)
                    .sheetChrome(atmosphere)
            }
            .sheet(isPresented: $model.showsSettings) {
                SettingsSheet()
                    .sheetChrome(atmosphere)
            }
            .fullScreenCover(isPresented: .constant(!settings.hasCompletedOnboarding)) {
                OnboardingView()
                    .atmosphere(Atmosphere(phase: .morning, colorScheme: systemColorScheme))
            }
        }
    }

    private func page(_ tab: AppTab, @ViewBuilder content: () -> some View) -> some View {
        let isVisible = model.selectedTab == tab
        return content()
            .opacity(isVisible ? 1 : 0)
            .allowsHitTesting(isVisible)
            .accessibilityHidden(!isVisible)
    }
}

extension View {
    /// Sheets sit on an opaque surface matching the atmosphere's brightness.
    func sheetChrome(_ atmosphere: Atmosphere) -> some View {
        self
            .environment(\.atmosphere, atmosphere)
            .environment(\.colorScheme, atmosphere.palette.isDark ? .dark : .light)
            .foregroundStyle(atmosphere.palette.ink)
            .presentationBackground(atmosphere.palette.sheet)
            .presentationCornerRadius(38)
    }
}

/// Tabs on the left, "+" on the right: clear glass, one container so they read as one bar.
private struct BottomBar: View {
    @Environment(AppModel.self) private var model
    @Environment(\.atmosphere) private var atmosphere

    var body: some View {
        GlassEffectContainer(spacing: 12) {
            HStack(spacing: 12) {
                HStack(spacing: 0) {
                    tab(.now, glyph: .now, title: "Now")
                    tab(.history, glyph: .history, title: "History")
                    tab(.drinks, glyph: .drinks, title: "Drinks")
                }
                .padding(6)
                .frame(height: 60)
                .glassEffect(.regular.interactive(), in: .capsule)

                Button {
                    model.pour = AppModel.PourRequest()
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 22, weight: .medium))
                        .foregroundStyle(atmosphere.palette.ink)
                        .glassCircle(60)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("Add a drink"))
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private func tab(_ tab: AppTab, glyph: Glyph, title: LocalizedStringKey) -> some View {
        let isSelected = model.selectedTab == tab
        return Button {
            if model.selectedTab != tab { Haptics.selection() }
            model.selectedTab = tab
        } label: {
            VStack(spacing: 1) {
                glyph.shape
                    .stroke(style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
                    .frame(width: 24, height: 20)
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(isSelected ? atmosphere.palette.ink : atmosphere.palette.ink2)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background {
                if isSelected { Capsule().fill(atmosphere.palette.tabSelection) }
            }
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

/// "Espresso · 80 mg   Rückgängig" above the bar.
private struct UndoToast: View {
    let toast: AppModel.Toast
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack {
            Text(toast.text)
                .font(.system(size: 15, weight: .semibold))
                .lineLimit(1)
            Spacer(minLength: 8)
            Button("Undo") { model.undo(toast) }
                .font(.system(size: 15, weight: .semibold))
                .underline()
                .padding(.horizontal, 16)
                .frame(minHeight: 44)
                .buttonStyle(.plain)
        }
        .padding(.leading, 20)
        .padding(.trailing, 6)
        .frame(minHeight: 50)
        .glassEffect(.regular.interactive(), in: .capsule)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isStaticText)
    }
}
