import SwiftUI

struct MainTabView: View {

    enum Tab: CaseIterable {
        case map
        case nearby
        case groups
        case profile

        var icon: String {
            switch self {
            case .map: return "map.fill"
            case .nearby: return "location.magnifyingglass"
            case .groups: return "person.3.fill"
            case .profile: return "person.fill"
            }
        }

        var title: LocalizedStringKey {
            switch self {
            case .map: return "Map"
            case .nearby: return "Discover"
            case .groups: return "Group"
            case .profile: return "Me"
            }
        }
    }

    @EnvironmentObject private var userSession: UserSession
    @EnvironmentObject private var barRepository: BarRepository
    @EnvironmentObject private var toastCenter: ToastCenter
    @EnvironmentObject private var deepLinkRouter: DeepLinkRouter
    @EnvironmentObject private var locationService: LocationService

    @State private var selectedTab: Tab = .map
    @State private var showingOnboarding = false
    @State private var firstPriceBar: Bar? = nil

    @Namespace private var tabNamespace

    private var adminBadgeCount: Int {
        guard userSession.currentUser?.isAdmin == true else { return 0 }
        return barRepository.pendingBrandRequestCount
    }

    private var tabCount: Int { Tab.allCases.count }

    var body: some View {

        VStack(spacing: 0) {

            Group {
                switch selectedTab {

                case .map:
                    MapView()

                case .nearby:
                    NearbyView()

                case .groups:
                    NavigationStack {
                        GroupPlanningView()
                    }

                case .profile:
                    ProfileView()
                }
            }
            .id(selectedTab)
            .transition(.asymmetric(
                insertion: .move(edge: .trailing).combined(with: .opacity),
                removal: .move(edge: .leading).combined(with: .opacity)
            ))
            .frame(
                maxWidth: .infinity,
                maxHeight: .infinity
            )

            tabBar
        }
        .background(
            Color.BartapBackground
                .ignoresSafeArea()
        )
        .onAppear {
            if !UserDefaults.standard.bool(forKey: "hasCompletedOnboarding") {
                showingOnboarding = true
            }
        }
        .sheet(isPresented: $showingOnboarding) {
            OnboardingView()
                .environmentObject(userSession)
                .environmentObject(locationService)
                .environmentObject(toastCenter)
                .environmentObject(barRepository)
        }
        .onChange(of: barRepository.bars.map(\.id)) { _ in
            guard firstPriceBar == nil else { return }
            guard let idString = UserDefaults.standard.string(forKey: "pendingFirstPriceBarID"),
                  let id = UUID(uuidString: idString),
                  let bar = barRepository.getBar(id: id) else { return }
            firstPriceBar = bar
            UserDefaults.standard.removeObject(forKey: "pendingFirstPriceBarID")
        }
        .sheet(item: $firstPriceBar) { bar in
            NavigationStack {
                AddPriceView(bar: bar)
                    .environmentObject(barRepository)
                    .environmentObject(userSession)
                    .environmentObject(toastCenter)
            }
        }
        .sheet(item: $deepLinkRouter.destination) { destination in
            switch destination {
            case .bar(let id):
                DeepLinkBarView(barID: id)
                    .environmentObject(barRepository)
                    .environmentObject(userSession)
                    .environmentObject(toastCenter)
            case .group(let id):
                DeepLinkGroupView(groupID: id)
                    .environmentObject(barRepository)
                    .environmentObject(userSession)
                    .environmentObject(toastCenter)
            }
        }
    }

    // MARK: - Tab bar

    private var tabBar: some View {
        HStack(spacing: 2) {
            ForEach(Tab.allCases, id: \.self) { tab in
                Button {
                    selectTab(tab, haptic: .lightTap)
                } label: {
                    tabLabel(tab: tab, isSelected: tab == selectedTab)
                }
                .buttonStyle(BartapPressableStyle(scale: 0.92))
                .accessibilityAddTraits(tab == selectedTab ? .isSelected : [])
            }
        }
        .padding(6)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color.BartapCardBorder, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.14), radius: 20, x: 0, y: 8)
        .padding(.horizontal, 18)
        .padding(.bottom, 6)
        .simultaneousGesture(tabBarSwipeGesture)
    }

    private var tabBarSwipeGesture: some Gesture {
        DragGesture(minimumDistance: 24, coordinateSpace: .local)
            .onEnded { value in
                guard abs(value.translation.width) > abs(value.translation.height),
                      abs(value.translation.width) > 30 else { return }

                let current = Tab.allCases.firstIndex(of: selectedTab) ?? 0
                let step = value.translation.width < 0 ? 1 : -1
                let target = min(max(current + step, 0), tabCount - 1)
                guard target != current else { return }
                selectTab(Tab.allCases[target], haptic: .selection)
            }
    }

    private func selectTab(_ tab: Tab, haptic: Haptic) {
        if haptic == .lightTap {
            HapticEngine.lightTap()
        } else {
            HapticEngine.selection()
        }

        withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) {
            selectedTab = tab
        }
    }

    private enum Haptic {
        case lightTap
        case selection
    }

    private func tabLabel(
        tab: Tab,
        isSelected: Bool
    ) -> some View {

        let badge = (tab == .profile) ? adminBadgeCount : 0

        return VStack(spacing: 3) {

            Image(systemName: tab.icon)
                .font(.system(size: 18, weight: .semibold))
                .overlay(alignment: .topTrailing) {
                    if badge > 0 {
                        Text("\(badge)")
                            .font(.BartapBadge)
                            .foregroundColor(.white)
                            .frame(width: 15, height: 15)
                            .background(Color.BartapDanger)
                            .clipShape(Circle())
                            .overlay(Circle().stroke(Color.BartapCardFill, lineWidth: 1.5))
                            .offset(x: 9, y: -7)
                    }
                }

            Text(tab.title)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .foregroundColor(isSelected ? .BartapPrimary : .BartapSecondary)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background {
            if isSelected {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.BartapPrimary.opacity(0.12))
                    .matchedGeometryEffect(id: "tabSelection", in: tabNamespace)
            }
        }
        .contentShape(Rectangle())
        .accessibilityLabel(Text(tab.title))
    }
}

struct MainTabView_Previews: PreviewProvider {

    static var previews: some View {

        MainTabView()
            .environmentObject(
                BarRepository()
            )
            .environmentObject(
                UserSession()
            )
            .environmentObject(
                ToastCenter()
            )
            .environmentObject(
                DeepLinkRouter()
            )
    }
}

// MARK: - Deep link destination views

private struct DeepLinkBarView: View {

    let barID: UUID

    @EnvironmentObject private var barRepository: BarRepository
    @EnvironmentObject private var userSession: UserSession
    @EnvironmentObject private var toastCenter: ToastCenter
    @Environment(\.dismiss) private var dismiss

    @State private var didTryFetch = false

    var body: some View {
        NavigationStack {
            if let bar = barRepository.getBar(id: barID) {
                BarView(bar: bar, allowsDismissal: true)
                    .environmentObject(barRepository)
                    .environmentObject(userSession)
                    .environmentObject(toastCenter)
            } else if !didTryFetch {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .task {
                        await barRepository.fetchAllData()
                        didTryFetch = true
                    }
            } else {
                unavailableView(
                    icon: "mappin.slash",
                    title: String(localized: "Bar not found"),
                    message: String(localized: "This bar may have been removed.")
                )
            }
        }
    }

    @ViewBuilder
    private func unavailableView(
        icon: String,
        title: String,
        message: String
    ) -> some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.BartapEmptyIcon)
                .foregroundColor(.BartapPrimary)
            Text(title)
                .font(.BartapHeading)
            Text(message)
                .font(.BartapBody)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
            Button(String(localized: "Close")) { dismiss() }
                .buttonStyle(.bordered)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct DeepLinkGroupView: View {

    let groupID: UUID

    @EnvironmentObject private var barRepository: BarRepository
    @EnvironmentObject private var userSession: UserSession
    @EnvironmentObject private var toastCenter: ToastCenter
    @Environment(\.dismiss) private var dismiss

    @State private var group: BarGroup?
    @State private var didTryFetch = false

    var body: some View {
        NavigationStack {
            if let group {
                GroupDetailView(group: group)
                    .environmentObject(barRepository)
                    .environmentObject(userSession)
                    .environmentObject(toastCenter)
            } else if !didTryFetch {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .task {
                        group = try? await SupabaseClient.shared.fetchGroup(id: groupID)
                        didTryFetch = true
                    }
            } else {
                VStack(spacing: 12) {
                    Image(systemName: "person.3.fill")
                        .font(.BartapEmptyIcon)
                        .foregroundColor(.BartapPrimary)
                    Text(String(localized: "Group not found"))
                        .font(.BartapHeading)
                    Text(String(localized: "You may not be a member of this group."))
                        .font(.BartapBody)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                    Button(String(localized: "Close")) { dismiss() }
                        .buttonStyle(.bordered)
                }
                .padding()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
    }
}
