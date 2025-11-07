import Charts
import SwiftUI

// MARK: - App Data View Model
@MainActor
@Observable
class AppDataViewModel {
    @ObservationIgnored
    @AppStorage("studySets") private var setsJSON: String = ""
    var sets: [StudySet] = [] {
        didSet { saveSets() }
    }
    
    @ObservationIgnored
    @AppStorage("studySessions") private var sessionsJSON: String = ""
    var sessions: [StudySessionRecord] = [] {
        didSet { saveSessions() }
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
    
    var currentStreak: Int { streakCount }
    var totalCards: Int { sets.reduce(0) { $0 + $1.cards.count } }

    init() {
        loadSets()
        loadSessions()
    }
    
    func addSet(_ set: StudySet) { sets.append(set) }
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
}

// MARK: - Main Content View
struct ContentView: View {
    @State private var selectedTab = 0
    @State private var showingNewSet = false
    @State private var appData = AppDataViewModel()
    
    var body: some View {
        ZStack(alignment: .bottom) {
            TabView(selection: $selectedTab) {
                Tab("Study", systemImage: "brain.fill", value: 0) {
                    StudyTabView()
                }
                
                Tab("Sets", systemImage: "square.stack.3d.up.fill", value: 1) {
                    SetsTabView()
                }
                
                Tab("Progress", systemImage: "chart.line.uptrend.xyaxis", value: 2) {
                    ProgressTabView()
                }
                
                Tab("Profile", systemImage: "person.circle.fill", value: 3) {
                    ProfileTabView()
                }
            }
            .tabBarMinimizeBehavior(.onScrollDown)
            
            Button(action: { showingNewSet = true }) {
                Image(systemName: "plus")
                    .font(.title2)
                    .bold()
                    .foregroundStyle(.white)
                    .frame(width: 56, height: 56)
                    .background(Circle().fill(Color.purple))
                    .shadow(color: .purple.opacity(0.5), radius: 15, x: 0, y: 5)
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

// MARK: - Study Tab
struct StudyTabView: View {
    @Environment(AppDataViewModel.self) var appData
    
    var body: some View {
        NavigationStack {
            ZStack {
                LinearGradient(colors: [Color.appBackground, Color.purple.opacity(0.05)], startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()
                
                ScrollView {
                    VStack(spacing: 20) {
                        StreakCard(streak: appData.currentStreak)
                            .padding(.horizontal)
                        
                        HStack(spacing: 12) {
                            QuickStatCard(icon: "clock.fill", value: "\(appData.totalStudyTime / 60)", label: "Minutes", color: .blue)
                            QuickStatCard(icon: "chart.bar.fill", value: "\(Int(appData.averageScore))%", label: "Avg Score", color: .green)
                            QuickStatCard(icon: "square.stack.3d.up.fill", value: "\(appData.totalCards)", label: "Cards", color: .orange)
                        }
                        .padding(.horizontal)
                        
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Select a Set")
                                .font(.title2)
                                .bold()
                                .padding(.horizontal)
                            
                            if appData.sets.isEmpty {
                                VStack(spacing: 16) {
                                    Image(systemName: "square.stack.3d.up.slash")
                                        .font(.system(size: 60))
                                        .foregroundStyle(.gray.opacity(0.3))
                                    Text("No sets yet")
                                        .font(.headline)
                                        .foregroundStyle(.secondary)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(40)
                            } else {
                                ScrollView {
                                    VStack(spacing: 12) {
                                        ForEach(appData.sets) { set in
                                            NavigationLink(destination: StudyModeSelectionView(set: set)) {
                                                HStack(spacing: 12) {
                                                    Text(set.emoji)
                                                        .font(.title2)
                                                        .frame(width: 50, height: 50)
                                                        .background(RoundedRectangle(cornerRadius: 12).fill(Color.purple.opacity(0.1)))
                                                    
                                                    VStack(alignment: .leading, spacing: 4) {
                                                        Text(set.name)
                                                            .font(.headline)
                                                            .foregroundStyle(.primary)
                                                        Text("\(set.cards.count) cards")
                                                            .font(.caption)
                                                            .foregroundStyle(.secondary)
                                                    }
                                                    Spacer()
                                                    Image(systemName: "chevron.right")
                                                        .foregroundStyle(.secondary)
                                                }
                                                .padding()
                                                .background(RoundedRectangle(cornerRadius: 12).fill(Color(.systemGray6)))
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                    .padding()
                                }
                            }
                        }
                        
                        Spacer()
                    }
                    .padding(.top, 20)
                    .padding(.bottom, 100)
                }
            }
            .navigationTitle("Study")
            .navigationBarHidden(true)
        }
    }
}

// MARK: - Study Mode Selection Screen
struct StudyModeSelectionView: View {
    @Environment(\.dismiss) var dismiss
    let set: StudySet
    
    var body: some View {
        ZStack {
            Color(UIColor.systemBackground).ignoresSafeArea()
            
            VStack(spacing: 20) {
                HStack {
                    Button(action: { dismiss() }) {
                        HStack {
                            Image(systemName: "chevron.left")
                            Text("Back")
                        }
                        .foregroundStyle(.purple)
                    }
                    Spacer()
                }
                .padding()
                
                Text("Choose Study Mode")
                    .font(.title2)
                    .bold()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal)
                
                VStack(spacing: 16) {
                    NavigationLink(destination: FlashcardStudyView(set: set)) {
                        ModeCard(
                            title: "Flashcards",
                            description: "Swipe through cards to study",
                            icon: "square.and.pencil",
                            color: .blue
                        )
                    }
                    .buttonStyle(.plain)
                    
                    NavigationLink(destination: QuizSessionView(set: set)) {
                        ModeCard(
                            title: "Quiz Mode",
                            description: "Answer multiple choice questions",
                            icon: "questionmark.circle.fill",
                            color: .green
                        )
                    }
                    .buttonStyle(.plain)
                }
                .padding()
                
                Spacer()
            }
        }
        .navigationBarHidden(true)
    }
}

struct ModeCard: View {
    let title: String
    let description: String
    let icon: String
    let color: Color
    
    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .font(.title)
                .foregroundStyle(.white)
                .frame(width: 60, height: 60)
                .background(Circle().fill(color))
            
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(.primary)
                Text(description)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            
            Spacer()
            
            Image(systemName: "chevron.right")
                .foregroundStyle(.secondary)
        }
        .padding()
        .background(RoundedRectangle(cornerRadius: 12).fill(Color(.systemGray6)))
    }
}

// MARK: - Flashcard Study View (FIXED)
struct FlashcardStudyView: View {
    @Environment(\.dismiss) var dismiss
    @Environment(AppDataViewModel.self) var appData
    let set: StudySet
    
    @State private var cards: [Flashcard]
    @State private var currentIndex = 0
    @State private var correctCount = 0
    @State private var incorrectCount = 0
    @State private var sessionStartTime: Date = Date()
    
    init(set: StudySet) {
        self.set = set
        self._cards = State(initialValue: set.cards.shuffled())
    }
    
    var body: some View {
        ZStack {
            Color(UIColor.systemBackground).ignoresSafeArea()
            
            if currentIndex >= cards.count {
                SessionResultView(correct: correctCount, incorrect: incorrectCount) {
                    let duration = Date().timeIntervalSince(sessionStartTime)
                    let record = StudySessionRecord(date: Date(), setId: set.id, setName: set.name, correctCount: correctCount, totalCount: cards.count, duration: duration)
                    appData.addSession(record)
                    dismiss()
                }
            } else if currentIndex < cards.count {
                VStack(spacing: 20) {
                    HStack {
                        Button(action: { dismiss() }) {
                            Image(systemName: "xmark")
                                .foregroundStyle(.secondary)
                        }
                        ProgressView(value: Double(currentIndex), total: Double(cards.count))
                            .tint(.purple)
                        Text("\(currentIndex + 1)/\(cards.count)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding()
                    
                    Spacer()
                    
                    // FIXED: Single visible flashcard
                    FlashcardView(card: cards[currentIndex])
                    
                    Spacer()
                    
                    HStack(spacing: 40) {
                        Button(action: { nextCard(correct: false) }) {
                            VStack(spacing: 8) {
                                Image(systemName: "xmark")
                                    .font(.title).bold()
                                    .frame(width: 70, height: 70)
                                    .background(Circle().fill(Color.red.opacity(0.2)))
                                    .foregroundStyle(.red)
                                Text("Incorrect")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        
                        Spacer()
                        
                        Button(action: { nextCard(correct: true) }) {
                            VStack(spacing: 8) {
                                Image(systemName: "checkmark")
                                    .font(.title).bold()
                                    .frame(width: 70, height: 70)
                                    .background(Circle().fill(Color.green.opacity(0.2)))
                                    .foregroundStyle(.green)
                                Text("Correct")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .padding(.horizontal)
                    
                    Spacer()
                }
                .padding()
            }
        }
        .navigationBarHidden(true)
        .onAppear { sessionStartTime = Date() }
    }
    
    func nextCard(correct: Bool) {
        if correct { correctCount += 1 } else { incorrectCount += 1 }
        if currentIndex + 1 < cards.count {
            currentIndex += 1
        }
    }
}

// FIXED: Single opaque flashcard
struct FlashcardView: View {
    let card: Flashcard
    @State private var isFlipped = false
    
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 20)
                .fill(isFlipped ? Color.purple.opacity(0.15) : Color(.systemGray5))
                .shadow(radius: 8)
            
            VStack(spacing: 16) {
                Text(isFlipped ? "Definition" : "Term")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .opacity(0.7)
                
                Spacer()
                
                Text(isFlipped ? card.definition : card.term)
                    .font(.title)
                    .bold()
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.primary)
                    .lineLimit(10)
                
                Spacer()
                
                Text("Tap to flip")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(40)
        }
        .frame(height: 380)
        .onTapGesture {
            withAnimation(.easeInOut(duration: 0.4)) {
                isFlipped.toggle()
            }
        }
    }
}

// MARK: - Quiz Session View (FIXED)
struct QuizSessionView: View {
    @Environment(\.dismiss) var dismiss
    @Environment(AppDataViewModel.self) var appData
    let set: StudySet
    
    @State private var questions: [QuizQuestion] = []
    @State private var currentIndex = 0
    @State private var score = 0
    @State private var selectedAnswer: String?
    @State private var showFeedback = false
    @State private var sessionStartTime: Date = Date()
    
    var body: some View {
        ZStack {
            Color(UIColor.systemBackground).ignoresSafeArea()
            
            if currentIndex >= questions.count {
                SessionResultView(correct: score, incorrect: questions.count - score) {
                    let duration = Date().timeIntervalSince(sessionStartTime)
                    let record = StudySessionRecord(date: Date(), setId: set.id, setName: set.name, correctCount: score, totalCount: questions.count, duration: duration)
                    appData.addSession(record)
                    dismiss()
                }
            } else if !questions.isEmpty {
                VStack(spacing: 16) {
                    HStack {
                        Button(action: { dismiss() }) {
                            Image(systemName: "xmark")
                                .foregroundStyle(.secondary)
                        }
                        ProgressView(value: Double(currentIndex), total: Double(questions.count))
                            .tint(.purple)
                        Text("\(currentIndex + 1)/\(questions.count)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding()
                    
                    ScrollView {
                        VStack(spacing: 20) {
                            Text(questions[currentIndex].question)
                                .font(.headline)
                                .bold()
                                .padding()
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(RoundedRectangle(cornerRadius: 12).fill(Color.blue.opacity(0.1)))
                            
                            VStack(spacing: 12) {
                                ForEach(questions[currentIndex].options, id: \.self) { option in
                                    Button(action: {
                                        selectedAnswer = option
                                        showFeedback = true
                                        if option == questions[currentIndex].correctAnswer {
                                            score += 1
                                        }
                                    }) {
                                        HStack {
                                            Text(option)
                                                .foregroundStyle(.primary)
                                            Spacer()
                                            if showFeedback {
                                                if option == questions[currentIndex].correctAnswer {
                                                    Image(systemName: "checkmark.circle.fill")
                                                        .foregroundStyle(.green)
                                                } else if selectedAnswer == option {
                                                    Image(systemName: "xmark.circle.fill")
                                                        .foregroundStyle(.red)
                                                }
                                            }
                                        }
                                        .padding()
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .background(RoundedRectangle(cornerRadius: 12).fill(
                                            showFeedback && option == questions[currentIndex].correctAnswer ? Color.green.opacity(0.1) :
                                            showFeedback && selectedAnswer == option ? Color.red.opacity(0.1) : Color(.systemGray6)
                                        ))
                                    }
                                    .disabled(showFeedback)
                                }
                            }
                            
                            if showFeedback {
                                Button(action: {
                                    currentIndex += 1
                                    selectedAnswer = nil
                                    showFeedback = false
                                }) {
                                    Text(currentIndex + 1 < questions.count ? "Next Question" : "See Results")
                                        .frame(maxWidth: .infinity)
                                        .padding()
                                        .background(RoundedRectangle(cornerRadius: 12).fill(Color.blue))
                                        .foregroundStyle(.white)
                                }
                            }
                        }
                        .padding()
                    }
                }
            } else {
                ProgressView()
                    .onAppear {
                        questions = generateQuestions()
                        sessionStartTime = Date()
                    }
            }
        }
        .navigationBarHidden(true)
    }
    
    func generateQuestions() -> [QuizQuestion] {
        set.cards.map { card in
            var options = [card.definition]
            let others = set.cards.filter { $0.id != card.id }.shuffled().prefix(3)
            options.append(contentsOf: others.map { $0.definition })
            return QuizQuestion(question: card.term, options: options.shuffled(), correctAnswer: card.definition)
        }.shuffled()
    }
}

struct QuizQuestion: Identifiable {
    let id = UUID()
    let question: String
    let options: [String]
    let correctAnswer: String
}

// MARK: - Progress Tab (FIXED - Clean Graph)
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
                LinearGradient(colors: [Color.appBackground, Color.purple.opacity(0.05)], startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()
                
                if appData.sessions.isEmpty {
                    VStack(spacing: 16) {
                        Image(systemName: "chart.line.uptrend.xyaxis.circle")
                            .font(.system(size: 60))
                            .foregroundStyle(.gray.opacity(0.3))
                        Text("No Progress Yet")
                            .font(.headline)
                        Text("Complete a study session to see your progress")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxHeight: .infinity)
                } else {
                    ScrollView {
                        VStack(spacing: 20) {
                            Picker("Time Range", selection: $timeRange) {
                                ForEach(TimeRange.allCases, id: \.self) { range in
                                    Text(range.rawValue).tag(range)
                                }
                            }
                            .pickerStyle(.segmented)
                            .padding()
                            
                            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                                StatCard(icon: "flame.fill", value: "\(appData.currentStreak)", label: "Streak", color: .orange)
                                StatCard(icon: "clock.fill", value: "\(appData.totalStudyTime / 60)", label: "Minutes", color: .blue)
                                StatCard(icon: "chart.bar.fill", value: "\(Int(appData.averageScore))%", label: "Avg Score", color: .green)
                                StatCard(icon: "checkmark.circle.fill", value: "\(appData.sessions.count)", label: "Sessions", color: .purple)
                            }
                            .padding(.horizontal)
                            
                            if !filteredSessions.isEmpty {
                                VStack(alignment: .leading, spacing: 12) {
                                    Text("Score Trend")
                                        .font(.headline)
                                        .bold()
                                        .padding(.horizontal)
                                    
                                    Chart(filteredSessions) { session in
                                        LineMark(
                                            x: .value("Date", session.date, unit: .day),
                                            y: .value("Score", session.percentage)
                                        )
                                        .foregroundStyle(.purple)
                                        .interpolationMethod(.monotone)
                                        .lineStyle(StrokeStyle(lineWidth: 3))
                                        
                                        AreaMark(
                                            x: .value("Date", session.date, unit: .day),
                                            y: .value("Score", session.percentage)
                                        )
                                        .foregroundStyle(LinearGradient(colors: [.purple.opacity(0.3), .purple.opacity(0.05)], startPoint: .top, endPoint: .bottom))
                                        .interpolationMethod(.monotone)
                                    }
                                    .chartYScale(domain: 0...100)
                                    .chartXAxis {
                                        AxisMarks(values: .stride(by: .day))
                                    }
                                    .chartYAxis {
                                        AxisMarks(values: .automatic(desiredCount: 5))
                                    }
                                    .frame(height: 280)
                                    .padding()
                                    .background(RoundedRectangle(cornerRadius: 12).fill(Color(.systemGray6)))
                                }
                                .padding(.horizontal)
                            }
                            
                            Spacer(minLength: 20)
                        }
                        .padding(.vertical)
                    }
                }
            }
            .navigationTitle("Progress")
            .navigationBarHidden(true)
        }
    }
}

struct StatCard: View {
    let icon: String
    let value: String
    let label: String
    let color: Color
    
    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.headline)
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .background(Circle().fill(color))
            Text(value)
                .font(.headline)
                .foregroundStyle(.primary)
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(RoundedRectangle(cornerRadius: 12).fill(Color(.systemGray6)))
    }
}

// MARK: - Session Result View
struct SessionResultView: View {
    let correct: Int
    let incorrect: Int
    let onFinish: () -> Void
    
    var percentage: Int {
        let total = correct + incorrect
        return total == 0 ? 0 : Int((Double(correct) / Double(total)) * 100)
    }
    
    var body: some View {
        VStack(spacing: 24) {
            Text("Session Complete!")
                .font(.title).bold()
            
            Image(systemName: percentage >= 75 ? "sparkles" : "star.fill")
                .font(.system(size: 60))
                .foregroundStyle(percentage >= 75 ? .yellow : .purple)
            
            HStack(spacing: 40) {
                VStack {
                    Text("\(correct)")
                        .font(.title).bold()
                        .foregroundStyle(.green)
                    Text("Correct")
                        .font(.caption)
                }
                VStack {
                    Text("\(incorrect)")
                        .font(.title).bold()
                        .foregroundStyle(.red)
                    Text("Incorrect")
                        .font(.caption)
                }
            }
            
            Text("You scored \(percentage)%")
                .font(.title2).bold()
            
            Button(action: onFinish) {
                Text("Finish")
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(RoundedRectangle(cornerRadius: 12).fill(Color.purple))
                    .foregroundStyle(.white)
            }
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(UIColor.systemBackground))
    }
}

// MARK: - Sets Tab
struct SetsTabView: View {
    @Environment(AppDataViewModel.self) var appData
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color(UIColor.systemBackground).ignoresSafeArea()
                
                VStack {
                    Text("Your Sets")
                        .font(.title2)
                        .bold()
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                    
                    if appData.sets.isEmpty {
                        VStack(spacing: 16) {
                            Image(systemName: "square.stack.3d.up.slash")
                                .font(.system(size: 60))
                                .foregroundStyle(.gray.opacity(0.3))
                            Text("No sets yet")
                                .font(.headline)
                        }
                        .frame
