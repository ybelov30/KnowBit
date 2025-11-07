// Coded by Yann Belov, Altara Corp.
// Enhanced with new features and dark mode support
import Charts
import SwiftUI

// MARK: - App Data View Model
@MainActor
@Observable
class AppDataViewModel {
    
    @ObservationIgnored
    @AppStorage("studySets") private var setsJSON: String = ""
    var sets: [StudySet] = [] {
        didSet {
            saveSets()
        }
    }
    
    @ObservationIgnored
    @AppStorage("studySessions") private var sessionsJSON: String = ""
    var sessions: [StudySessionRecord] = [] {
        didSet {
            saveSessions()
        }
    }
    
    @ObservationIgnored
    @AppStorage("streakCount") private var streakCount: Int = 0
    
    @ObservationIgnored
    @AppStorage("lastStudyDate") private var lastStudyDateString: String = ""
    
    @ObservationIgnored
    @AppStorage("totalStudyTime") var totalStudyTime: Int = 0
    
    @ObservationIgnored
    @AppStorage("favoriteSetIds") private var favoriteIdsJSON: String = "[]"
    
    @ObservationIgnored
    @AppStorage("darkMode") var darkMode: Bool = false
    
    var favoriteSetIds: Set<UUID> {
        get {
            if let data = favoriteIdsJSON.data(using: .utf8),
               let ids = try? JSONDecoder().decode([UUID].self, from: data) {
                return Set(ids)
            }
            return []
        }
        set {
            if let data = try? JSONEncoder().encode(Array(newValue)),
               let string = String(data: data, encoding: .utf8) {
                favoriteIdsJSON = string
            }
        }
    }
    
    var averageScore: Double {
        if sessions.isEmpty { return 0 }
        let totalPercentage = sessions.reduce(0) { $0 + $1.percentage }
        return totalPercentage / Double(sessions.count)
    }
    
    var currentStreak: Int {
        streakCount
    }
    
    var totalCards: Int {
        sets.reduce(0) { $0 + $1.cards.count }
    }

    init() {
        loadSets()
        loadSessions()
    }
    
    func addSet(_ set: StudySet) {
        sets.append(set)
    }
    
    func deleteSet(at offsets: IndexSet) {
        sets.remove(atOffsets: offsets)
        saveSets()
    }
    
    func toggleFavorite(_ setId: UUID) {
        var favorites = favoriteSetIds
        if favorites.contains(setId) {
            favorites.remove(setId)
        } else {
            favorites.insert(setId)
        }
        favoriteSetIds = favorites
    }
    
    func isFavorite(_ setId: UUID) -> Bool {
        favoriteSetIds.contains(setId)
    }
    
    private func saveSets() {
        if let encodedData = try? JSONEncoder().encode(sets) {
            setsJSON = String(data: encodedData, encoding: .utf8) ?? ""
        }
    }
    
    private func loadSets() {
        if let data = setsJSON.data(using: .utf8),
           let decodedSets = try? JSONDecoder().decode([StudySet].self, from: data) {
            self.sets = decodedSets
        }
    }
    
    func addSession(_ record: StudySessionRecord) {
        sessions.append(record)
        updateStreak()
        totalStudyTime += Int(record.duration)
    }
    
    private func updateStreak() {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        
        if let lastDateString = lastStudyDateString.isEmpty ? nil : lastStudyDateString,
           let lastDate = ISO8601DateFormatter().date(from: lastDateString) {
            let lastStudyDay = calendar.startOfDay(for: lastDate)
            let daysDifference = calendar.dateComponents([.day], from: lastStudyDay, to: today).day ?? 0
            
            if daysDifference == 0 {
                // Same day, don't increment
            } else if daysDifference == 1 {
                // Next day, increment streak
                streakCount += 1
            } else {
                // Streak broken
                streakCount = 1
            }
        } else {
            // First session ever
            streakCount = 1
        }
        
        lastStudyDateString = ISO8601DateFormatter().string(from: Date())
    }
    
    private func saveSessions() {
        if let encodedData = try? JSONEncoder().encode(sessions) {
            sessionsJSON = String(data: encodedData, encoding: .utf8) ?? ""
        }
    }
    
    private func loadSessions() {
        if let data = sessionsJSON.data(using: .utf8),
           let decodedSessions = try? JSONDecoder().decode([StudySessionRecord].self, from: data) {
            self.sessions = decodedSessions
        }
    }
    
    func getRecentSessions(limit: Int = 5) -> [StudySessionRecord] {
        Array(sessions.sorted(by: { $0.date > $1.date }).prefix(limit))
    }
}

// MARK: - Main Tab View
struct ContentView: View {
    @State private var selectedTab = 0
    @State private var showingNewSet = false
    
    @State private var appData = AppDataViewModel()
    @Environment(\.colorScheme) var colorScheme
    
    var body: some View {
        ZStack(alignment: .bottom) {
            TabView(selection: $selectedTab) {
                Tab("Study", systemImage: "brain.fill", value: 0) {
                    StudyTabView()
                }
                
                Tab("Sets", systemImage: "square.stack.3d.up.fill", value: 1) {
                    SetsTabView()
                }
                
                Tab("", systemImage: "", value: 2) {
                    EmptyView()
                }
                .disabled(true)
                
                Tab("Progress", systemImage: "chart.line.uptrend.xyaxis", value: 3) {
                    ProgressTabView()
                }
                
                Tab("Profile", systemImage: "person.circle.fill", value: 4) {
                    ProfileTabView()
                }
            }
            .tabBarMinimizeBehavior(.onScrollDown)
            
            Button(action: {
                showingNewSet = true
            }) {
                Image(systemName: "plus")
                    .font(.title2)
                    .bold()
                    .foregroundStyle(.white)
                    .frame(width: 56, height: 56)
                    .background(
                        ZStack {
                            Circle()
                                .fill(
                                    LinearGradient(
                                        colors: [.purple, .purple.opacity(0.8)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                            Circle()
                                .stroke(Color.appBackground, lineWidth: 4)
                        }
                    )
                    .shadow(color: .purple.opacity(0.5), radius: 15, x: 0, y: 5)
                    .overlay(
                        Circle()
                            .stroke(
                                LinearGradient(
                                    gradient: Gradient(colors: [.red, .orange, .yellow, .green, .blue, .purple, .pink, .red]),
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ),
                                lineWidth: 3
                            )
                            .opacity(0.4)
                    )
            }
            .offset(y: -30)
            .sheet(isPresented: $showingNewSet) {
                CreateSetSheet()
            }
        }
        .environment(appData)
        .preferredColorScheme(appData.darkMode ? .dark : .light)
    }
}

// MARK: - Study Tab (Enhanced)
struct StudyTabView: View {
    @Environment(AppDataViewModel.self) var appData
    
    var todaySets: [StudySet] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        return appData.sets.filter { set in
            guard let deadline = set.studyByDate else { return false }
            let deadlineDay = calendar.startOfDay(for: deadline)
            return deadlineDay <= today
        }
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient(
                    colors: [Color.appBackground, Color.purple.opacity(0.05)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 20) {
                        StreakCard(streak: appData.currentStreak)
                            .padding(.horizontal)
                        
                        HStack(spacing: 12) {
                            QuickStatCard(
                                icon: "clock.fill",
                                value: "\(appData.totalStudyTime / 60)",
                                label: "Minutes",
                                color: .blue
                            )
                            QuickStatCard(
                                icon: "chart.bar.fill",
                                value: "\(Int(appData.averageScore))%",
                                label: "Avg Score",
                                color: .green
                            )
                            QuickStatCard(
                                icon: "square.stack.3d.up.fill",
                                value: "\(appData.totalCards)",
                                label: "Cards",
                                color: .orange
                            )
                        }
                        .padding(.horizontal)
                        
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Study Modes")
                                .font(.title2)
                                .bold()
                                .padding(.horizontal)
                            
                            NavigationLink(destination: QuizModeView()) {
                                HStack(spacing: 16) {
                                    Image(systemName: "questionmark.circle.fill")
                                        .font(.title2)
                                        .foregroundStyle(.white)
                                        .frame(width: 50, height: 50)
                                        .background(
                                            LinearGradient(
                                                colors: [.blue, .cyan],
                                                startPoint: .topLeading,
                                                endPoint: .bottomTrailing
                                            )
                                        )
                                        .cornerRadius(12)
                                    
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text("Quiz Mode")
                                            .font(.headline)
                                            .foregroundStyle(.black)
                                        Text("Test yourself with randomized questions")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    
                                    Spacer()
                                    
                                    Image(systemName: "chevron.right")
                                        .foregroundStyle(.black.opacity(0.3))
                                }
                                .padding()
                                .background(
                                    RoundedRectangle(cornerRadius: 16)
                                        .fill(.white)
                                        .shadow(color: .black.opacity(0.06), radius: 8, x: 0, y: 3)
                                )
                            }
                            .buttonStyle(.plain)
                            .padding(.horizontal)
                        }
                        
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Due Today")
                                .font(.title2)
                                .bold()
                                .padding(.horizontal)
                            
                            if todaySets.isEmpty {
                                VStack(spacing: 12) {
                                    Image(systemName: "checkmark.circle.fill")
                                        .font(.system(size: 50))
                                        .foregroundStyle(.green.opacity(0.6))
                                    Text("All caught up!")
                                        .font(.headline)
                                    Text("No sets due today. Great job!")
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(40)
                                .background(.white)
                                .cornerRadius(20)
                                .shadow(color: .black.opacity(0.05), radius: 8)
                                .padding(.horizontal)
                            } else {
                                ForEach(todaySets) { set in
                                    NavigationLink(value: set) {
                                        DueSetCard(set: set)
                                    }
                                    .buttonStyle(.plain)
                                    .padding(.horizontal)
                                }
                            }
                        }
                        
                        if !appData.sessions.isEmpty {
                            VStack(alignment: .leading, spacing: 12) {
                                Text("Recent Activity")
                                    .font(.title2)
                                    .bold()
                                    .padding(.horizontal)
                                
                                ForEach(appData.getRecentSessions()) { session in
                                    RecentActivityCard(session: session)
                                        .padding(.horizontal)
                                }
                            }
                        }
                    }
                    .padding(.top, 20)
                    .padding(.bottom, 100)
                }
            }
            .navigationTitle("Study")
            .navigationBarHidden(true)
            .navigationDestination(for: StudySet.self) { set in
                StudySessionView(set: set)
            }
        }
    }
}

// MARK: - Enhanced UI Components
struct StreakCard: View {
    let streak: Int
    
    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [.orange, .red],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 60, height: 60)
                
                Image(systemName: "flame.fill")
                    .font(.title)
                    .foregroundStyle(.white)
            }
            
            VStack(alignment: .leading, spacing: 4) {
                Text("\(streak) Day Streak")
                    .font(.title2)
                    .bold()
                Text("Keep it up! Study daily to maintain your streak")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            
            Spacer()
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(.white)
                .shadow(color: .orange.opacity(0.2), radius: 10, x: 0, y: 5)
        )
    }
}

struct QuickStatCard: View {
    let icon: String
    let value: String
    let label: String
    let color: Color
    
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(color)
            Text(value)
                .font(.title3)
                .bold()
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(.white)
                .shadow(color: .black.opacity(0.05), radius: 5)
        )
    }
}

struct DueSetCard: View {
    let set: StudySet
    
    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(
                        LinearGradient(
                            colors: [.purple.opacity(0.3), .purple.opacity(0.1)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 50, height: 50)
                
                Text(set.emoji)
                    .font(.title2)
            }
            
            VStack(alignment: .leading, spacing: 4) {
                Text(set.name)
                    .font(.headline)
                    .foregroundStyle(.black)
                
                Text("\(set.cards.count) cards • Due today")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            
            Spacer()
            
            Image(systemName: "play.circle.fill")
                .font(.title)
                .foregroundStyle(.purple)
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(.white)
                .shadow(color: .black.opacity(0.08), radius: 8, x: 0, y: 4)
        )
    }
}

struct RecentActivityCard: View {
    let session: StudySessionRecord
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: session.percentage >= 75 ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                .font(.title2)
                .foregroundStyle(session.percentage >= 75 ? .green : .orange)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(session.setName)
                    .font(.subheadline)
                    .bold()
                Text(session.date.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            
            Spacer()
            
            Text("\(Int(session.percentage))%")
                .font(.headline)
                .foregroundStyle(.purple)
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(.white)
                .shadow(color: .black.opacity(0.05), radius: 5)
        )
    }
}

// MARK: - Sets Tab
struct SetsTabView: View {
    @Environment(AppDataViewModel.self) var appData
    @State private var searchText = ""
    @State private var filterOption: FilterOption = .all
    @State private var sortOption: SortOption = .dateCreated
    @State private var selectedTag: SetTag? = nil
    
    enum FilterOption: String, CaseIterable {
        case all = "All"
        case favorites = "Favorites"
        case dueToday = "Due Today"
    }
    
    enum SortOption: String, CaseIterable {
        case dateCreated = "Date Created"
        case name = "Name"
        case cardCount = "Card Count"
    }
    
    var filteredAndSortedSets: [StudySet] {
        var result = appData.sets
        
        switch filterOption {
        case .all:
            break
        case .favorites:
            result = result.filter { appData.isFavorite($0.id) }
        case .dueToday:
            let calendar = Calendar.current
            let today = calendar.startOfDay(for: Date())
            result = result.filter { set in
                guard let deadline = set.studyByDate else { return false }
                return calendar.startOfDay(for: deadline) <= today
            }
        }
        
        if !searchText.isEmpty {
            result = result.filter { $0.name.localizedCaseInsensitiveContains(searchText) }
        }
        
        if let selectedTag = selectedTag {
            result = result.filter { $0.tags.contains(selectedTag) }
        }
        
        switch sortOption {
        case .dateCreated:
            break
        case .name:
            result.sort { $0.name < $1.name }
        case .cardCount:
            result.sort { $0.cards.count > $1.cards.count }
        }
        
        return result
    }
    
    var allTags: [SetTag] {
        Array(Set(appData.sets.flatMap { $0.tags })).sorted { $0.rawValue < $1.rawValue }
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color.appBackground.ignoresSafeArea()
                
                VStack(spacing: 0) {
                    HStack {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(.secondary)
                        TextField("Search sets...", text: $searchText)
                    }
                    .padding()
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(.white)
                            .shadow(color: .black.opacity(0.05), radius: 5)
                    )
                    .padding()
                    
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(FilterOption.allCases, id: \.self) { option in
                                FilterPill(
                                    title: option.rawValue,
                                    isSelected: filterOption == option
                                ) {
                                    filterOption = option
                                }
                            }
                        }
                        .padding(.horizontal)
                    }
                    
                    if !allTags.isEmpty {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                Button(action: { selectedTag = nil }) {
                                    Text("All Tags")
                                        .font(.caption2)
                                        .foregroundStyle(selectedTag == nil ? .white : .black)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 6)
                                        .background(selectedTag == nil ? Color.purple : Color.white)
                                        .cornerRadius(8)
                                }
                                
                                ForEach(allTags, id: \.self) { tag in
                                    Button(action: { selectedTag = tag }) {
                                        Text(tag.rawValue)
                                            .font(.caption2)
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 6)
                                            .background(tag.color)
                                            .cornerRadius(8)
                                    }
                                    .opacity(selectedTag == tag ? 1 : 0.6)
                                }
                            }
                            .padding(.horizontal)
                        }
                        .padding(.vertical, 8)
                    }
                    
                    if filteredAndSortedSets.isEmpty {
                        VStack(spacing: 16) {
                            Image(systemName: searchText.isEmpty ? "square.stack.3d.up.slash" : "magnifyingglass")
                                .font(.system(size: 60))
                                .foregroundStyle(.black.opacity(0.2))
                            Text(searchText.isEmpty ? "No sets yet" : "No results found")
                                .font(.title2)
                                .foregroundStyle(.black.opacity(0.4))
                        }
                        .frame(maxHeight: .infinity)
                    } else {
                        ScrollView {
                            LazyVStack(spacing: 12) {
                                ForEach(filteredAndSortedSets) { set in
                                    NavigationLink(value: set) {
                                        EnhancedSetCard(set: set)
                                    }
                                    .buttonStyle(.plain)
                                    .contextMenu {
                                        Button {
                                            appData.toggleFavorite(set.id)
                                        } label: {
                                            Label(
                                                appData.isFavorite(set.id) ? "Remove from Favorites" : "Add to Favorites",
                                                systemImage: appData.isFavorite(set.id) ? "star.slash" : "star"
                                            )
                                        }
                                    }
                                }
                                .onDelete(perform: appData.deleteSet)
                            }
                            .padding()
                            .padding(.bottom, 80)
                        }
                    }
                }
            }
            .navigationTitle("Sets")
            .navigationDestination(for: StudySet.self) { set in
                StudySessionView(set: set)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Picker("Sort by", selection: $sortOption) {
                            ForEach(SortOption.allCases, id: \.self) { option in
                                Text(option.rawValue).tag(option)
                            }
                        }
                    } label: {
                        Image(systemName: "arrow.up.arrow.down")
                            .foregroundStyle(.purple)
                    }
                }
            }
        }
    }
}

struct FilterPill: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline)
                .fontWeight(isSelected ? .semibold : .regular)
                .foregroundStyle(isSelected ? .white : .black)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(
                    Capsule()
                        .fill(isSelected ? Color.purple : Color.white)
                )
                .overlay(
                    Capsule()
                        .stroke(Color.purple.opacity(0.3), lineWidth: isSelected ? 0 : 1)
                )
        }
    }
}

struct EnhancedSetCard: View {
    @Environment(AppDataViewModel.self) var appData
    let set: StudySet
    
    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(
                        LinearGradient(
                            colors: [.purple.opacity(0.2), .purple.opacity(0.05)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 60, height: 60)
                
                Text(set.emoji)
                    .font(.system(size: 32))
            }
            
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(set.name)
                        .font(.headline)
                        .foregroundStyle(.black)
                    
                    if appData.isFavorite(set.id) {
                        Image(systemName: "star.fill")
                            .font(.caption)
                            .foregroundStyle(.yellow)
                    }
                }
                
                HStack(spacing: 8) {
                    Label("\(set.cards.count)", systemImage: "square.stack.3d.up")
                        .font(.caption)
                        .foregroundStyle(.black.opacity(0.5))
                    
                    Text(set.studyMethod.rawValue)
                        .font(.caption)
                        .foregroundStyle(.purple)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(Color.purple.opacity(0.1))
                        .cornerRadius(6)
                }
                
                if !set.tags.isEmpty {
                    HStack(spacing: 4) {
                        ForEach(set.tags.prefix(2), id: \.self) { tag in
                            Text(tag.rawValue)
                                .font(.caption2)
                                .foregroundStyle(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(tag.color)
                                .cornerRadius(4)
                        }
                        if set.tags.count > 2 {
                            Text("+\(set.tags.count - 2)")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            
            Spacer()
            
            VStack(alignment: .trailing, spacing: 4) {
                if let date = set.studyByDate {
                    Text(date.formatted(date: .abbreviated, time: .omitted))
                        .font(.caption2)
                        .foregroundStyle(.purple)
                    
                    let daysUntil = Calendar.current.dateComponents([.day], from: Date(), to: date).day ?? 0
                    if daysUntil <= 0 {
                        Text("Due")
                            .font(.caption2)
                            .bold()
                            .foregroundStyle(.red)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.red.opacity(0.1))
                            .cornerRadius(4)
                    }
                }
                
                Image(systemName: "chevron.right")
                    .foregroundStyle(.black.opacity(0.3))
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(.white)
                .shadow(color: .black.opacity(0.06), radius: 8, x: 0, y: 3)
        )
    }
}

// MARK: - Progress Tab
struct ProgressTabView: View {
    @Environment(AppDataViewModel.self) var appData
    @State private var timeRange: TimeRange = .week
    
    enum TimeRange: String, CaseIterable {
        case week = "Week"
        case month = "Month"
        case all = "All Time"
    }
    
    var filteredSessions: [StudySessionRecord] {
        let calendar = Calendar.current
        let now = Date()
        
        switch timeRange {
        case .week:
            let weekAgo = calendar.date(byAdding: .day, value: -7, to: now)!
            return appData.sessions.filter { $0.date >= weekAgo }.sorted { $0.date < $1.date }
        case .month:
            let monthAgo = calendar.date(byAdding: .month, value: -1, to: now)!
            return appData.sessions.filter { $0.date >= monthAgo }.sorted { $0.date < $1.date }
        case .all:
            return appData.sessions.sorted { $0.date < $1.date }
        }
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient(
                    colors: [Color.appBackground, Color.purple.opacity(0.05)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
                
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        Text("Your Progress")
                            .font(.largeTitle)
                            .bold()
                            .padding(.horizontal)
                        
                        if appData.sessions.isEmpty {
                            ContentUnavailableView(
                                "No Progress Yet",
                                systemImage: "chart.line.uptrend.xyaxis.circle",
                                description: Text("Complete a study session to see your progress graph.")
                            )
                        } else {
                            Picker("Time Range", selection: $timeRange) {
                                ForEach(TimeRange.allCases, id: \.self) { range in
                                    Text(range.rawValue).tag(range)
                                }
                            }
                            .pickerStyle(.segmented)
                            .padding(.horizontal)
                            
                            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                                StatCard(
                                    icon: "figure.walk",
                                    title: "Streak",
                                    value: "\(appData.currentStreak)",
                                    subtitle: "days",
                                    color: .orange
                                )
                                StatCard(
                                    icon: "clock.fill",
                                    title: "Study Time",
                                    value: "\(appData.totalStudyTime / 60)",
                                    subtitle: "minutes",
                                    color: .blue
                                )
                                StatCard(
                                    icon: "chart.bar.fill",
                                    title: "Avg Score",
                                    value: "\(Int(appData.averageScore))%",
                                    subtitle: "accuracy",
                                    color: .green
                                )
                                StatCard(
                                    icon: "checkmark.circle.fill",
                                    title: "Sessions",
                                    value: "\(appData.sessions.count)",
                                    subtitle: "completed",
                                    color: .purple
                                )
                            }
                            .padding(.horizontal)
                            
                            if !filteredSessions.isEmpty {
                                VStack(alignment: .leading, spacing: 16) {
                                    Text("Score Trend")
                                        .font(.title2)
                                        .bold()
                                    
                                    Chart(filteredSessions) { session in
                                        LineMark(
                                            x: .value("Date", session.date, unit: .day),
                                            y: .value("Score", session.percentage)
                                        )
                                        .foregroundStyle(.purple)
                                        .interpolationMethod(.catmullRom)
                                        .lineStyle(StrokeStyle(lineWidth: 2.5))
                                        
                                        AreaMark(
                                            x: .value("Date", session.date, unit: .day),
                                            y: .value("Score", session.percentage)
                                        )
                                        .foregroundStyle(
                                            LinearGradient(
                                                colors: [.purple.opacity(0.3), .purple.opacity(0.0)],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            )
                                        )
                                        .interpolationMethod(.catmullRom)
                                    }
                                    .chartYScale(domain: 0...100)
                                    .chartXAxis {
                                        AxisMarks(values: .automatic(desiredCount: 5))
                                    }
                                    .frame(height: 250)
                                }
                                .padding()
                                .background(
                                    RoundedRectangle(cornerRadius: 20)
                                        .fill(.white)
                                        .shadow(color: .black.opacity(0.06), radius: 10)
                                )
                                .padding(.horizontal)
                            }
                            
                            VStack(alignment: .leading, spacing: 12) {
                                Text("Performance by Set")
                                    .font(.title2)
                                    .bold()
                                    .padding(.horizontal)
                                
                                ForEach(Array(Dictionary(grouping: appData.sessions, by: { $0.setId }).keys), id: \.self) { setId in
                                    if let set = appData.sets.first(where: { $0.id == setId }) {
                                        let setSessions = appData.sessions.filter { $0.setId == setId }
                                        let totalPercentage = setSessions.reduce(0.0) { $0 + $1.percentage }
                                        let average = totalPercentage / Double(setSessions.count)
                                        
                                        SetPerformanceRow(set: set, averageScore: average, sessionCount: setSessions.count)
                                            .padding(.horizontal)
                                    }
                                }
                            }
                            .padding(.bottom, 100)
                        }
                    }
                    .padding(.top, 20)
                }
            }
            .navigationTitle("Progress")
            .navigationBarHidden(true)
        }
    }
}

struct StatCard: View {
    let icon: String
    let title: String
    let value: String
    let subtitle: String
    let color: Color
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundStyle(.white)
                    .padding(8)
                    .background(color)
                    .clipShape(Circle())
                
                Spacer()
            }
            
            Text(value)
                .font(.title)
                .bold()
                .foregroundStyle(.black)
            
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            
            Text(subtitle)
                .font(.caption2)
                .foregroundStyle(color)
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(.white)
                .shadow(color: .black.opacity(0.05), radius: 5)
        )
    }
}

struct SetPerformanceRow: View {
    let set: StudySet
    let averageScore: Double
    let sessionCount: Int
    
    var body: some View {
        HStack(spacing: 12) {
            Text(set.emoji)
                .font(.title2)
                .frame(width: 40)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(set.name)
                    .font(.headline)
                    .lineLimit(1)
                
                Text("\(sessionCount) sessions")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            
            Spacer()
            
            VStack(alignment: .trailing) {
                Text("\(Int(averageScore))%")
                    .font(.title2)
                    .bold()
                    .foregroundStyle(.purple)
                
                ProgressView(value: averageScore, total: 100)
                    .progressViewStyle(LinearProgressViewStyle(tint: .purple))
                    .frame(width: 80)
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(.white)
                .shadow(color: .black.opacity(0.05), radius: 5)
        )
    }
}

// MARK: - Profile Tab (Enhanced)
struct ProfileTabView: View {
    @AppStorage("username") private var username = "Scholar\(Int.random(in: 1000...9999))"
    @State private var showingSettings = false
    @State private var showingEditUsername = false
    @Environment(AppDataViewModel.self) var appData
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color.appBackground.ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 24) {
                        VStack(spacing: 12) {
                            Image(systemName: "person.circle.fill")
                                .font(.system(size: 80))
                                .foregroundStyle(.purple)
                            
                            Button(action: { showingEditUsername = true }) {
                                HStack(spacing: 6) {
                                    Text(username)
                                        .font(.title2)
                                        .bold()
                                        .foregroundStyle(.black)
                                    Image(systemName: "pencil")
                                        .font(.caption)
                                        .foregroundStyle(.purple)
                                }
                            }
                            
                            Text("Member since Nov 2025")
                                .font(.caption)
                                .foregroundStyle(.black.opacity(0.4))
                        }
                        .padding(.top, 20)
                        
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                            ProfileStatCard(icon: "flame.fill", value: "\(appData.currentStreak)", label: "Day Streak", color: .orange)
                            ProfileStatCard(icon: "square.stack.3d.up.fill", value: "\(appData.sets.count)", label: "Sets", color: .purple)
                            ProfileStatCard(icon: "checkmark.circle.fill", value: "\(appData.sessions.count)", label: "Sessions", color: .green)
                            ProfileStatCard(icon: "clock.fill", value: "\(appData.totalStudyTime / 3600)", label: "Study Hours", color: .blue)
                        }
                        .padding(.horizontal)
                        
                        VStack(spacing: 0) {
                            SettingsRow(title: "Edit Username", systemImage: "pencil", color: .blue) {
                                showingEditUsername = true
                            }
                            Divider().padding(.leading, 50)
                            SettingsRow(title: "Settings", systemImage: "gearshape.fill", color: .gray) {
                                showingSettings = true
                            }
                            Divider().padding(.leading, 50)
                            SettingsRow(title: "Privacy Policy", systemImage: "lock.fill", color: .green) {
                                // Opens privacy policy
                            }
                            Divider().padding(.leading, 50)
                            SettingsRow(title: "Terms of Service", systemImage: "doc.text.fill", color: .indigo) {
                                // Opens terms
                            }
                        }
                        .background(.white)
                        .cornerRadius(12)
                        .shadow(color: .black.opacity(0.05), radius: 8, x: 0, y: 2)
                        .padding(.horizontal)
                        
                        Spacer(minLength: 100)
                    }
                }
            }
            .navigationTitle("Profile")
            .navigationBarHidden(true)
            .sheet(isPresented: $showingSettings) { SettingsSheet() }
            .sheet(isPresented: $showingEditUsername) { EditUsernameSheet(username: $username) }
        }
    }
}

struct ProfileStatCard: View {
    let icon: String
    let value: String
    let label: String
    let color: Color
    
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.title2)
                .foregroundStyle(color)
            Text(value)
                .font(.title3)
                .bold()
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(.white)
                .shadow(color: .black.opacity(0.05), radius: 5)
        )
    }
}

struct SettingsRow: View {
    let title: String
    let systemImage: String
    let color: Color
    var action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: systemImage)
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(width: 32, height: 32)
                    .background(color)
                    .cornerRadius(8)
                
                Text(title)
                    .foregroundStyle(.black)
                
                Spacer()
                
                Image(systemName: "chevron.right")
                    .foregroundStyle(.black.opacity(0.3))
            }
            .padding()
        }
    }
}

// MARK: - Create Set Sheet
struct CreateSetSheet: View {
    @Environment(\.dismiss) var dismiss
    @Environment(AppDataViewModel.self) var appData
    
    @State private var setName = ""
    @State private var selectedEmoji = "📚"
    @State private var studyMethod: StudyMethod = .cramEverything
    @State private var hasDeadline = false
    @State private var studyByDate = Date()
    @State private var showSuccess = false
    @State private var selectedTags: Set<SetTag> = []
    
    @State private var currentTerm = ""
    @State private var currentDefinition = ""
    @State private var cards: [Flashcard] = []
    
    let emojis = ["📚", "🧠", "✏️", "📝", "🎓", "💡", "🔬", "🌟", "📖", "🎯", "🚀", "⚡️"]
    let successFeedback = UINotificationFeedbackGenerator()
    
    var isCreateButtonDisabled: Bool {
        setName.trimmingCharacters(in: .whitespaces).isEmpty || cards.isEmpty
    }
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color.appBackground.ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 24) {
                        emojiPicker
                        setNameSection
                        addCardsSection
                        cardListSection
                        studyMethodSection
                        tagsSection
                        deadlineSection
                        createButton
                    }
                    .padding()
                }
                
                if showSuccess {
                    SuccessPopup(title: "Set Created!")
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .animation(.spring(response: 0.4, dampingFraction: 0.7), value: showSuccess)
            .animation(.default, value: hasDeadline)
            .navigationTitle("New Set")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(.purple)
                }
            }
        }
    }
    
    func deleteCard(at offsets: IndexSet) {
        cards.remove(atOffsets: offsets)
    }
    
    func addCard() {
        guard !currentTerm.isEmpty, !currentDefinition.isEmpty else { return }
        let newCard = Flashcard(term: currentTerm, definition: currentDefinition)
        cards.append(newCard)
        successFeedback.notificationOccurred(.success)
        currentTerm = ""
        currentDefinition = ""
    }
    
    func createSet() {
        let newSet = StudySet(
            name: setName,
            emoji: selectedEmoji,
            cards: cards,
            studyMethod: studyMethod,
            studyByDate: hasDeadline ? studyByDate : nil,
            tags: Array(selectedTags)
        )
        
        appData.addSet(newSet)
        successFeedback.notificationOccurred(.success)
        showSuccess = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            dismiss()
        }
    }
    
    private var emojiPicker: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Pick an emoji").formTitle()
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 60))], spacing: 12) {
                ForEach(emojis, id: \.self) { emoji in
                    Button(action: { selectedEmoji = emoji }) {
                        Text(emoji)
                            .font(.system(size: 32))
                            .frame(width: 60, height: 60)
                            .background(
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(selectedEmoji == emoji ? Color.purple.opacity(0.1) : Color.white)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 12)
                                            .stroke(selectedEmoji == emoji ? Color.purple : Color.clear, lineWidth: 2)
                                    )
                                    .shadow(color: .black.opacity(0.05), radius: 4, x: 0, y: 2)
                            )
                    }
                }
            }
        }
    }
    
    private var setNameSection: some View {
        FormSection(title: "Set name") {
            TextField("e.g. Biology Chapter 3", text: $setName).formTextField()
        }
    }
    
    private var addCardsSection: some View {
        FormSection(title: "Add Flashcards") {
            VStack(spacing: 12) {
                TextField("Term", text: $currentTerm).formTextField()
                TextField("Definition", text: $currentDefinition).formTextField()
                
                Button(action: addCard) {
                    Label("Add Card", systemImage: "plus.circle.fill")
                        .font(.headline)
                        .foregroundStyle(.purple)
                        .frame(maxWidth: .infinity, alignment: .center)
                }
                .disabled(currentTerm.isEmpty || currentDefinition.isEmpty)
                .padding(.top, 4)
            }
        }
    }
    
    @ViewBuilder
    private var cardListSection: some View {
        if !cards.isEmpty {
            FormSection(title: "Your Cards (\(cards.count))") {
                ForEach(cards) { card in
                    VStack(alignment: .leading) {
                        Text(card.term).bold()
                        Text(card.definition).font(.caption)
                    }
                    .padding(.vertical, 4)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .onDelete(perform: deleteCard)
                .padding()
                .background(Color.white.opacity(0.5))
                .cornerRadius(12)
            }
        }
    }
    
    private var studyMethodSection: some View {
        FormSection(title: "Study method") {
            VStack(spacing: 10) {
                MethodButton(method: .cramEverything, selected: studyMethod, action: { studyMethod = .cramEverything })
                MethodButton(method: .knowEverything, selected: studyMethod, action: { studyMethod = .knowEverything })
                MethodButton(method: .quickReview, selected: studyMethod, action: { studyMethod = .quickReview })
            }
        }
    }
    
    private var tagsSection: some View {
        FormSection(title: "Tags") {
            VStack(alignment: .leading, spacing: 12) {
                Text("Select tags for this set")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                    ForEach(SetTag.allCases, id: \.self) { tag in
                        Button(action: {
                            if selectedTags.contains(tag) {
                                selectedTags.remove(tag)
                            } else {
                                selectedTags.insert(tag)
                            }
                        }) {
                            Text(tag.rawValue)
                                .font(.caption2)
                                .foregroundStyle(.white)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .frame(maxWidth: .infinity)
                                .background(tag.color)
                                .opacity(selectedTags.contains(tag) ? 1 : 0.5)
                                .cornerRadius(8)
                        }
                    }
                }
            }
            .padding()
            .background(Color.white.opacity(0.5))
            .cornerRadius(12)
        }
    }
    
    private var deadlineSection: some View {
        FormSection(title: "Deadline") {
            Toggle(isOn: $hasDeadline.animation()) {
                Text("Study by date")
                    .font(.headline)
                    .foregroundStyle(.black.opacity(0.8))
            }
            .tint(.purple)
            
            if hasDeadline {
                DatePicker(
                    "Study By",
                    selection: $studyByDate,
                    in: Date()...,
                    displayedComponents: .date
                )
                .datePickerStyle(.graphical)
                .padding()
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(.white)
                        .shadow(color: .black.opacity(0.05), radius: 4, x: 0, y: 2)
                )
            }
        }
    }
    
    private var createButton: some View {
        Button(action: createSet) {
            Text("Create Set")
                .font(.headline)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding()
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(isCreateButtonDisabled ? Color.gray : Color.purple)
                )
        }
        .disabled(isCreateButtonDisabled)
        .padding(.top)
    }
}

struct FormSection<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).formTitle()
            content
        }
    }
}

extension Text {
    func formTitle() -> some View {
        self.font(.subheadline).foregroundStyle(.black.opacity(0.6))
    }
}

extension Color {
    static let appBackground = Color(red: 0.96, green: 0.95, blue: 0.93)
}

extension View {
    func formBox() -> some View {
        self.background(
            RoundedRectangle(cornerRadius: 12)
                .fill(.white)
                .shadow(color: .black.opacity(0.05), radius: 4, x: 0, y: 2)
        )
    }
    
    func formTextField() -> some View {
        self.modifier(FormTextFieldStyle())
    }
}

struct FormTextFieldStyle: ViewModifier {
    func body(content: Content) -> some View {
        content
            .textFieldStyle(.plain)
            .foregroundStyle(.black)
            .padding()
            .formBox()
    }
}

struct MethodButton: View {
    let method: StudyMethod
    let selected: StudyMethod
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: method.icon)
                    .font(.title3)
                VStack(alignment: .leading, spacing: 2) {
                    Text(method.rawValue)
                        .font(.headline)
                    Text(method.description)
                        .font(.caption)
                        .foregroundStyle(.black.opacity(0.5))
                }
                Spacer()
                if selected == method {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.purple)
                }
            }
            .foregroundStyle(selected == method ? .purple : .black)
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(selected == method ? Color.purple.opacity(0.1) : Color.white)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(selected == method ? Color.purple : Color.clear, lineWidth: 1.5)
                    )
                    .shadow(color: .black.opacity(0.05), radius: 4, x: 0, y: 2)
            )
        }
    }
}

struct EditUsernameSheet: View {
    @Environment(\.dismiss) var dismiss
    @Binding var username: String
    @State private var newUsername = ""
    @State private var showSuccess = false
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color.appBackground.ignoresSafeArea()
                
                VStack(spacing: 24) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("New username").formTitle()
                        
                        TextField("Enter username", text: $newUsername).formTextField()
                    }
                    .padding()
                    
                    Button(action: {
                        username = newUsername.isEmpty ? username : newUsername
                        showSuccess = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                            dismiss()
                        }
                    }) {
                        Text("Save")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(Color.purple)
                            )
                    }
                    .padding(.horizontal)
                    
                    Spacer()
                }
                .padding(.top, 40)
                
                if showSuccess {
                    SuccessPopup(title: "Username Changed!")
                        .transition(.scale.combined(with: .opacity))
                        .animation(.spring(response: 0.4, dampingFraction: 0.7), value: showSuccess)
                }
            }
            .navigationTitle("Edit Username")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(.purple)
                }
            }
        }
        .onAppear {
            newUsername = username
        }
    }
}

struct SuccessPopup: View {
    let title: String
    
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 50))
                .foregroundStyle(.green)
            Text(title)
                .font(.headline)
                .foregroundStyle(.black)
        }
        .padding(24)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(.white)
                .shadow(color: .black.opacity(0.2), radius: 20, x: 0, y: 10)
        )
    }
}

struct SettingsSheet: View {
    @Environment(\.dismiss) var dismiss
    @State private var notifications = true
    @State private var darkMode = false
    @State private var testMode = false
    @State private var dailyGoal = 20
    @State private var showPrivacy = false
    @State private var showTerms = false
    @State private var soundEnabled = true
    @State private var hapticFeedback = true
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color.appBackground.ignoresSafeArea()
                
                List {
                    Section {
                        Toggle("Notifications", isOn: $notifications)
                        Toggle("Dark Mode", isOn: $darkMode)
                        Toggle("Sound Effects", isOn: $soundEnabled)
                        Toggle("Haptic Feedback", isOn: $hapticFeedback)
                    }
                    .listRowBackground(Color.white)
                    
                    Section("Study Goals") {
                        Stepper("Daily goal: \(dailyGoal) cards", value: $dailyGoal, in: 5...100, step: 5)
                    }
                    .listRowBackground(Color.white)
                    
                    Section {
                        Button("About KnowBit") {}
                        Button(action: { showPrivacy = true }) {
                            Text("Privacy Policy")
                        }
                        Button(action: { showTerms = true }) {
                            Text("Terms of Service")
                        }
                    }
                    .listRowBackground(Color.white)
                }
                .scrollContentBackground(.hidden)
                .foregroundStyle(.black)
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(.purple)
                }
            }
            .sheet(isPresented: $showPrivacy) {
                PrivacyPolicyView()
            }
            .sheet(isPresented: $showTerms) {
                TermsOfServiceView()
            }
        }
    }
}

struct PrivacyPolicyView: View {
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color.appBackground.ignoresSafeArea()
                
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Privacy Policy")
                            .font(.title2)
                            .bold()
                        
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Last Updated: November 2025")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            
                            Group {
                                Text("1. Information We Collect")
                                    .font(.headline)
                                    .bold()
                                Text("We collect information you provide directly to us, such as your username and study data. This information is stored locally on your device.")
                                
                                Text("2. How We Use Your Information")
                                    .font(.headline)
                                    .bold()
                                Text("Your data is used solely to provide and improve the KnowBit app experience. We do not sell or share your personal information.")
                                
                                Text("3. Data Security")
                                    .font(.headline)
                                    .bold()
                                Text("We take reasonable measures to protect your data. All study information is stored locally on your device using iOS AppStorage.")
                                
                                Text("4. Third-Party Services")
                                    .font(.headline)
                                    .bold()
                                Text("KnowBit does not integrate with third-party analytics or tracking services.")
                                
                                Text("5. Contact Us")
                                    .font(.headline)
                                    .bold()
                                Text("For privacy concerns, please contact support@knowbit.app")
                            }
                            .font(.body)
                        }
                        .padding()
                        .background(Color.white)
                        .cornerRadius(12)
                    }
                    .padding()
                }
            }
            .navigationTitle("Privacy Policy")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(.purple)
                }
            }
        }
    }
}

struct TermsOfServiceView: View {
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color.appBackground.ignoresSafeArea()
                
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Terms of Service")
                            .font(.title2)
                            .bold()
                        
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Last Updated: November 2025")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            
                            Group {
                                Text("1. Acceptance of Terms")
                                    .font(.headline)
                                    .bold()
                                Text("By using KnowBit, you agree to these Terms of Service. If you do not agree, please do not use the app.")
                                
                                Text("2. License Grant")
                                    .font(.headline)
                                    .bold()
                                Text("We grant you a limited, non-exclusive, non-transferable license to use KnowBit for personal, non-commercial purposes.")
                                
                                Text("3. User Responsibilities")
                                    .font(.headline)
                                    .bold()
                                Text("You agree to use KnowBit only for lawful purposes and not to create, upload, or share any illegal or harmful content.")
                                
                                Text("4. Intellectual Property")
                                    .font(.headline)
                                    .bold()
                                Text("KnowBit and its content are protected by copyright and other intellectual property laws.")
                                
                                Text("5. Disclaimer")
                                    .font(.headline)
                                    .bold()
                                Text("KnowBit is provided 'as is' without any warranties. We are not liable for any damages arising from your use of the app.")
                                
                                Text("6. Changes to Terms")
                                    .font(.headline)
                                    .bold()
                                Text("We may update these terms at any time. Continued use of KnowBit constitutes acceptance of new terms.")
                            }
                            .font(.body)
                        }
                        .padding()
                        .background(Color.white)
                        .cornerRadius(12)
                    }
                    .padding()
                }
            }
            .navigationTitle("Terms of Service")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .foregroundStyle(.purple)
                }
            }
        }
    }
}

struct StudySessionView: View {
    @Environment(\.dismiss) var dismiss
    @Environment(AppDataViewModel.self) var appData
    
    let set: StudySet
    
    @State private var studyCards: [Flashcard]
    @State private var currentIndex = 0
    @State private var correctCount = 0
    @State private var incorrectCount = 0
    @State private var sessionStartTime: Date = Date()
    
    @State private var offset: CGSize = .zero
    @State private var rotation: Double = 0
    @State private var feedbackColor: Color = .clear
    
    @State private var feedbackGenerator = UINotificationFeedbackGenerator()

    init(set: StudySet) {
        self.set = set
        self._studyCards = State(initialValue: set.cards.shuffled())
    }
    
    var body: some View {
        ZStack {
            Color.appBackground.ignoresSafeArea()
            
            if currentIndex >= studyCards.count {
                SessionCompleteView(
                    correct: correctCount,
                    incorrect: incorrectCount,
                    onFinish: {
                        saveSession()
                        dismiss()
                    }
                )
                .transition(.scale)
            } else {
                VStack {
                    HStack {
                        Button(action: { dismiss() }) {
                            Image(systemName: "xmark")
                                .font(.headline)
                                .foregroundStyle(.black.opacity(0.4))
                        }
                        
                        ProgressView(value: Double(currentIndex), total: Double(studyCards.count))
                            .progressViewStyle(LinearProgressViewStyle(tint: .purple))
                            .padding(.horizontal)
                    }
                    .padding()
                    
                    ZStack {
                        if currentIndex + 1 < studyCards.count {
                            FlashcardView(card: studyCards[currentIndex + 1])
                                .scaleEffect(0.95)
                                .offset(y: -20)
                                .opacity(0.7)
                        }
                        
                        FlashcardView(card: studyCards[currentIndex])
                            .offset(offset)
                            .rotationEffect(.degrees(rotation))
                            .gesture(
                                DragGesture()
                                    .onChanged(onDragChanged)
                                    .onEnded(onDragEnded)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 20)
                                    .stroke(feedbackColor, lineWidth: 8)
                                    .opacity(abs(offset.width) / 100.0)
                            )
                    }
                    
                    HStack(spacing: 40) {
                        Button(action: { swipeCard(correct: false) }) {
                            Image(systemName: "xmark")
                                .font(.title)
                                .bold()
                                .frame(width: 80, height: 80)
                                .background(.red.opacity(0.1))
                                .foregroundStyle(.red)
                                .clipShape(Circle())
                        }
                        
                        Button(action: { swipeCard(correct: true) }) {
                            Image(systemName: "checkmark")
                                .font(.title)
                                .bold()
                                .frame(width: 80, height: 80)
                                .background(.green.opacity(0.1))
                                .foregroundStyle(.green)
                                .clipShape(Circle())
                        }
                    }
                    .padding(.top, 30)
                    
                    Spacer()
                }
                .padding()
                .animation(.spring, value: offset)
                .animation(.spring, value: currentIndex)
            }
        }
        .navigationBarHidden(true)
        .onAppear {
            feedbackGenerator.prepare()
            sessionStartTime = Date()
        }
    }
    
    func onDragChanged(_ gesture: DragGesture.Value) {
        offset = gesture.translation
        rotation = gesture.translation.width / 20.0
        feedbackColor = gesture.translation.width > 0 ? .green : .red
    }
    
    func onDragEnded(_ gesture: DragGesture.Value) {
        if gesture.translation.width > 100 {
            swipeCard(correct: true)
        } else if gesture.translation.width < -100 {
            swipeCard(correct: false)
        } else {
            offset = .zero
            rotation = 0
            feedbackColor = .clear
        }
    }
    
    func swipeCard(correct: Bool) {
        withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) {
            let swipeAmount: CGFloat = 500
            if correct {
                offset = .init(width: swipeAmount, height: 0)
                rotation = 20
                correctCount += 1
                feedbackGenerator.notificationOccurred(.success)
            } else {
                offset = .init(width: -swipeAmount, height: 0)
                rotation = -20
                incorrectCount += 1
                feedbackGenerator.notificationOccurred(.error)
            }
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            currentIndex += 1
            offset = .zero
            rotation = 0
            feedbackColor = .clear
        }
    }
    
    func saveSession() {
        let duration = Date().timeIntervalSince(sessionStartTime)
        
        let record = StudySessionRecord(
            date: Date(),
            setId: set.id,
            setName: set.name,
            correctCount: correctCount,
            totalCount: set.cards.count,
            duration: duration
        )
        appData.addSession(record)
    }
}

struct FlashcardView: View {
    let card: Flashcard
    @State private var isFlipped = false
    
    var body: some View {
        ZStack {
            CardFace(text: card.term, color: .white)
                .rotation3DEffect(
                    .degrees(isFlipped ? 180 : 0),
                    axis: (x: 0.0, y: 1.0, z: 0.0)
                )
                .opacity(isFlipped ? 0 : 1)
            
            CardFace(text: card.definition, color: .purple.opacity(0.1))
                .rotation3DEffect(
                    .degrees(isFlipped ? 0 : -180),
                    axis: (x: 0.0, y: 1.0, z: 0.0)
                )
                .opacity(isFlipped ? 1 : 0)
        }
        .frame(width: 320, height: 400)
        .onTapGesture {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.6)) {
                isFlipped.toggle()
            }
        }
    }
}

struct CardFace: View {
    let text: String
    let color: Color
    
    var body: some View {
        RoundedRectangle(cornerRadius: 20)
            .fill(color)
            .shadow(color: .black.opacity(0.1), radius: 10, x: 0, y: 5)
            .overlay(
                Text(text)
                    .font(.largeTitle)
                    .bold()
                    .foregroundStyle(.black)
                    .padding()
                    .multilineTextAlignment(.center)
            )
    }
}

struct SessionCompleteView: View {
    let correct: Int
    let incorrect: Int
    var onFinish: () -> Void
    
    var total: Int { correct + incorrect }
    var percentage: Int {
        total == 0 ? 0 : Int((Double(correct) / Double(total)) * 100)
    }
    
    var body: some View {
        VStack(spacing: 24) {
            Text("Session Complete!")
                .font(.largeTitle)
                .bold()
            
            Image(systemName: percentage > 75 ? "sparkles" : "star.fill")
                .font(.system(size: 60))
                .foregroundStyle(percentage > 75 ? .yellow : .purple)
            
            HStack(spacing: 40) {
                VStack {
                    Text("\(correct)")
                        .font(.title)
                        .bold()
                        .foregroundStyle(.green)
                    Text("Correct")
                        .font(.caption)
                }
                VStack {
                    Text("\(incorrect)")
                        .font(.title)
                        .bold()
                        .foregroundStyle(.red)
                    Text("Incorrect")
                        .font(.caption)
                }
            }
            
            Text("You scored \(percentage)%")
                .font(.title2)
                .bold()
            
            Button(action: onFinish) {
                Text("Finish")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(Color.purple)
                    )
            }
            .padding(.top)
        }
        .padding(40)
        .background(.white)
        .cornerRadius(20)
        .shadow(color: .black.opacity(0.1), radius: 15, x: 0, y: 5)
        .padding()
    }
}

// MARK: - Quiz Mode
struct QuizModeView: View {
    @Environment(\.dismiss) var dismiss
    @Environment(AppDataViewModel.self) var appData
    @State private var selectedSetId: UUID?
    
    var body: some View {
        ZStack {
            Color.appBackground.ignoresSafeArea()
            
            VStack {
                HStack {
                    Button(action: { dismiss() }) {
                        Image(systemName: "chevron.left")
                            .foregroundStyle(.black)
                    }
                    Text("Quiz Mode")
                        .font(.title2)
                        .bold()
                    Spacer()
                }
                .padding()
                
                ScrollView {
                    VStack(spacing: 12) {
                        if appData.sets.isEmpty {
                            VStack(spacing: 16) {
                                Image(systemName: "questionmark.circle")
                                    .font(.system(size: 60))
                                    .foregroundStyle(.purple.opacity(0.3))
                                Text("No sets available")
                                    .font(.headline)
                                    .foregroundStyle(.black.opacity(0.5))
                            }
                            .frame(maxHeight: .infinity)
                            .padding()
                        } else {
                            ForEach(appData.sets) { set in
                                NavigationLink(destination: QuizSessionView(set: set)) {
                                    HStack(spacing: 12) {
                                        Text(set.emoji)
                                            .font(.title2)
                                            .frame(width: 40)
                                        
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(set.name)
                                                .font(.headline)
                                                .foregroundStyle(.black)
                                            Text("\(set.cards.count) cards")
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                        
                                        Spacer()
                                        
                                        Image(systemName: "play.circle.fill")
                                            .foregroundStyle(.blue)
                                    }
                                    .padding()
                                    .background(
                                        RoundedRectangle(cornerRadius: 12)
                                            .fill(.white)
                                            .shadow(color: .black.opacity(0.05), radius: 5)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding()
                }
            }
        }
        .navigationBarHidden(true)
    }
}

struct QuizSessionView: View {
    @Environment(\.dismiss) var dismiss
    @Environment(AppDataViewModel.self) var appData
    let set: StudySet
    
    @State private var questions: [QuizQuestion] = []
    @State private var currentIndex = 0
    @State private var score = 0
    @State private var sessionComplete = false
    
    var body: some View {
        ZStack {
            Color.appBackground.ignoresSafeArea()
            
            if sessionComplete {
                QuizResultsView(score: score, total: questions.count, onDismiss: {
                    dismiss()
                })
            } else if !questions.isEmpty {
                VStack {
                    HStack {
                        Button(action: { dismiss() }) {
                            Image(systemName: "xmark")
                                .foregroundStyle(.black.opacity(0.5))
                        }
                        
                        ProgressView(value: Double(currentIndex), total: Double(questions.count))
                            .tint(.blue)
                        
                        Text("\(currentIndex + 1)/\(questions.count)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding()
                    
                    ScrollView {
                        VStack(spacing: 24) {
                            Text(questions[currentIndex].question)
                                .font(.title2)
                                .bold()
                                .padding()
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(
                                    RoundedRectangle(cornerRadius: 12)
                                        .fill(.white)
                                        .shadow(color: .black.opacity(0.05), radius: 5)
                                )
                            
                            VStack(spacing: 12) {
                                ForEach(Array(questions[currentIndex].options.enumerated()), id: \.offset) { index, option in
                                    Button(action: {
                                        if option == questions[currentIndex].correctAnswer {
                                            score += 1
                                        }
                                        
                                        if currentIndex < questions.count - 1 {
                                            currentIndex += 1
                                        } else {
                                            sessionComplete = true
                                        }
                                    }) {
                                        HStack {
                                            Text(option)
                                                .foregroundStyle(.black)
                                            Spacer()
                                            Image(systemName: "checkmark")
                                                .opacity(option == questions[currentIndex].correctAnswer ? 1 : 0)
                                        }
                                        .padding()
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .background(
                                            RoundedRectangle(cornerRadius: 12)
                                                .fill(option == questions[currentIndex].correctAnswer ? Color.green.opacity(0.1) : Color.white)
                                        )
                                    }
                                }
                            }
                            .padding()
                        }
                    }
                    
                    Spacer()
                }
                .padding()
            } else {
                ProgressView()
                    .onAppear {
                        questions = generateQuestions()
                    }
            }
        }
        .navigationBarHidden(true)
    }
    
    func generateQuestions() -> [QuizQuestion] {
        set.cards.map { card in
            var options = [card.definition]
            let otherCards = set.cards.filter { $0.id != card.id }
            let shuffledOthers = otherCards.shuffled().prefix(3).map { $0.definition }
            options.append(contentsOf: shuffledOthers)
            
            return QuizQuestion(
                question: card.term,
                options: options.shuffled(),
                correctAnswer: card.definition
            )
        }.shuffled()
    }
}

struct QuizQuestion: Identifiable {
    let id = UUID()
    let question: String
    let options: [String]
    let correctAnswer: String
}

struct QuizResultsView: View {
    let score: Int
    let total: Int
    let onDismiss: () -> Void
    
    var percentage: Int {
        total == 0 ? 0 : Int((Double(score) / Double(total)) * 100)
    }
    
    var body: some View {
        VStack(spacing: 24) {
            Text("Quiz Complete!")
                .font(.title)
                .bold()
            
            Image(systemName: percentage >= 70 ? "star.fill" : "checkmark.circle.fill")
                .font(.system(size: 60))
                .foregroundStyle(percentage >= 70 ? .yellow : .blue)
            
            VStack(spacing: 8) {
                Text("Score")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text("\(percentage)%")
                    .font(.largeTitle)
                    .bold()
                    .foregroundStyle(.blue)
            }
            
            HStack(spacing: 40) {
                VStack {
                    Text("\(score)")
                        .font(.title2)
                        .bold()
                        .foregroundStyle(.green)
                    Text("Correct")
                        .font(.caption)
                }
                VStack {
                    Text("\(total - score)")
                        .font(.title2)
                        .bold()
                        .foregroundStyle(.red)
                    Text("Incorrect")
                        .font(.caption)
                }
            }
            
            Button(action: onDismiss) {
                Text("Continue")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .fill(.blue)
                    )
            }
            
            Spacer()
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.appBackground)
    }
}

// MARK: - Data Models

enum SetTag: String, Codable, Hashable, CaseIterable {
    case math = "Math"
    case science = "Science"
    case history = "History"
    case language = "Language"
    case art = "Art"
    case technology = "Tech"
    case business = "Business"
    case health = "Health"
    
    var color: Color {
        switch self {
        case .math: return .blue
        case .science: return .green
        case .history: return .orange
        case .language: return .purple
        case .art: return .pink
        case .technology: return .cyan
        case .business: return .indigo
        case .health: return .red
        }
    }
}

struct Flashcard: Identifiable, Codable, Hashable {
    let id: UUID
    let term: String
    let definition: String
    
    init(id: UUID = UUID(), term: String, definition: String) {
        self.id = id
        self.term = term
        self.definition = definition
    }
}

struct StudySet: Identifiable, Codable, Hashable {
    let id: UUID
    let name: String
    let emoji: String
    var cards: [Flashcard]
    let studyMethod: StudyMethod
    let studyByDate: Date?
    var tags: [SetTag]
    
    init(id: UUID = UUID(), name: String, emoji: String, cards: [Flashcard], studyMethod: StudyMethod, studyByDate: Date?, tags: [SetTag] = []) {
        self.id = id
        self.name = name
        self.emoji = emoji
        self.cards = cards
        self.studyMethod = studyMethod
        self.studyByDate = studyByDate
        self.tags = tags
    }
}

enum StudyMethod: String, Codable, Hashable {
    case cramEverything = "Cram Everything"
    case knowEverything = "Know Everything"
    case quickReview = "Quick Review"
    
    var icon: String {
        switch self {
        case .cramEverything: return "bolt.fill"
        case .knowEverything: return "brain.head.profile"
        case .quickReview: return "timer"
        }
    }
    
    var description: String {
        switch self {
        case .cramEverything: return "Fast-paced, last minute study"
        case .knowEverything: return "Deep learning, spaced repetition"
        case .quickReview: return "Light refresh of material"
        }
    }
}

struct StudySessionRecord: Identifiable, Codable, Hashable {
    let id: UUID
    let date: Date
    let setId: UUID
    let setName: String
    let correctCount: Int
    let totalCount: Int
    let duration: TimeInterval
    
    var percentage: Double {
        totalCount == 0 ? 0 : (Double(correctCount) / Double(totalCount)) * 100
    }
    
    init(id: UUID = UUID(), date: Date, setId: UUID, setName: String, correctCount: Int, totalCount: Int, duration: TimeInterval = 0) {
        self.id = id
        self.date = date
        self.setId = setId
        self.setName = setName
        self.correctCount = correctCount
        self.totalCount = totalCount
        self.duration = duration
    }
}

#Preview {
    ContentView()
}
