//
//  ContentView.swift
//  TriviaGame
//
//  Created by Claudia Espinosa on 11/17/25.
//

import SwiftUI

struct ContentView: View {
    @State private var numberOfQuestions = 10
    @State private var selectedCategory = 0
    @State private var selectedDifficulty = "Any Difficulty"
    let difficulties = ["Any Difficulty", "Easy", "Medium", "Hard"]
    
    @State private var selectedType = "Any Type"
    let types = ["Any Type", "Multiple Choice", "True / False"]

    @State private var categories: [TriviaCategory] = []
    @State private var apiService = TriviaAPIService()

    var body: some View {
        NavigationStack {
            Form {
                Section(header: Text("Quiz Setup")) {
                    
                    TextField("Number of Questions", value: $numberOfQuestions, format: .number)
                        .keyboardType(.numberPad)
                    
                    Picker("Category", selection: $selectedCategory) {
                        ForEach(categories) { category in
                            Text(category.name).tag(category.id)
                        }
                    }
                    
                    Picker("Difficulty", selection: $selectedDifficulty) {
                        ForEach(difficulties, id: \.self) {
                            Text($0).tag($0)
                        }
                    }
                    
                    Picker("Question Type", selection: $selectedType) {
                        ForEach(types, id: \.self) {
                            Text($0).tag($0)
                        }
                    }
                }
                
                NavigationLink {
                    QuizView(settings: createQuizSettings())
                } label: {
                    Text("Start Trivia")
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding()
                        .background(Color.blue)
                        .foregroundColor(.white)
                        .cornerRadius(10)
                }
                .listRowBackground(Color.clear)
                
            }
            .navigationTitle("Trivia Game")
            .task {
                await loadCategories()
            }
        }
    }
    
    
    func loadCategories() async {
        do {
            var fetchedCategories = try await apiService.fetchCategories()
            fetchedCategories.insert(TriviaCategory(id: 0, name: "Any Category"), at: 0)
            self.categories = fetchedCategories
        } catch {
            print("Error loading categories: \(error)")
            self.categories = [TriviaCategory(id: 0, name: "Any Category")]
        }
    }
    
    func createQuizSettings() -> QuizSettings {
        
        let difficulty = selectedDifficulty == "Any Difficulty" ? "" : selectedDifficulty.lowercased()
        
        let type: String
        if selectedType == "Multiple Choice" {
            type = "multiple"
        } else if selectedType == "True / False" {
            type = "boolean"
        } else {
            type = ""
        }
        
        return QuizSettings(
            amount: numberOfQuestions,
            category: selectedCategory,
            difficulty: difficulty,
            type: type
        )
    }
}


struct QuizSettings {
    let amount: Int
    let category: Int
    let difficulty: String
    let type: String
}


struct QuizView: View {
    let settings: QuizSettings
    
    @State private var questions: [TriviaQuestion] = []
    @State private var isLoading = true
    @State private var error: Error?
    
    @State private var currentQuestionIndex = 0
    @State private var selectedAnswers: [UUID?] = []
    
    @State private var showScoreAlert = false
    @State private var score = 0
    
    private let apiService = TriviaAPIService()

    var body: some View {
        VStack {
            if isLoading {
                ProgressView()
                    .navigationTitle("Loading...")
            } else if let error = error {
                Text("Error: \(error.localizedDescription)")
                    .padding()
            } else if questions.isEmpty {
                Text("No questions found for these settings.")
            } else {
                        VStack {
                                Text("Question \(currentQuestionIndex + 1) of \(questions.count)")
                                    .font(.headline)
                                    .padding(.top)

                                QuestionCardView(
                                    question: questions[currentQuestionIndex],
                                    selectedAnswer: $selectedAnswers[currentQuestionIndex]
                                )
                                
                                Spacer()
                                
                                Button(action: nextOrSubmit) {
                                    Text(currentQuestionIndex == questions.count - 1 ? "Submit" : "Next")
                                        .padding()
                                        .frame(maxWidth: .infinity)
                                        .background(Color.blue)
                                        .foregroundColor(.white)
                                        .cornerRadius(10)
                                }
                                .padding()
                            }
                            .padding(.horizontal)
            }
        }
        .navigationTitle("Trivia")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await loadQuestions()
        }
        .alert("Quiz Complete!", isPresented: $showScoreAlert) {
            Button("Play Again") {
            }
        } message: {
            Text("Your score is \(score) out of \(questions.count)")
        }
    }
    
    
    func loadQuestions() async {
        isLoading = true
        do {
            questions = try await apiService.fetchTriviaQuestions(settings: settings)
            selectedAnswers = Array(repeating: nil, count: questions.count)
        } catch {
            self.error = error
        }
        isLoading = false
    }
    
    func nextOrSubmit() {
        if currentQuestionIndex < questions.count - 1 {
            currentQuestionIndex += 1
            return
        }
        
        score = 0
        for (index, question) in questions.enumerated() {
            let selectedAnswerID = selectedAnswers[index]
            let selectedAnswerText = question.allAnswers.first(where: { $0.id == selectedAnswerID })?.text
            
            if selectedAnswerText == question.correctAnswer {
                score += 1
            }
        }
        showScoreAlert = true
    }
}

                struct QuestionCardView: View {
                    let question: TriviaQuestion
                    @Binding var selectedAnswer: UUID?
                    
                    var body: some View {
                        VStack(alignment: .leading, spacing: 20) {
                            Text(question.question.decoded())
                                .font(.title2)
                                .fontWeight(.bold)
                            
                                
                                        ForEach(question.allAnswers) { answer in
                                            Text(answer.text.decoded())
                                                .frame(maxWidth: .infinity, alignment: .leading)
                                                .foregroundColor(.primary)
                                                .padding()
                                                .background(
                                                    selectedAnswer == answer.id ? Color.blue.opacity(0.3) : Color.gray.opacity(0.1)
                                                )
                                                .cornerRadius(8)
                                                .contentShape(Rectangle())
                                                .onTapGesture {
                                                    selectedAnswer = answer.id
                                                }
                                        }
                            
                            Spacer()
                            
                        }
                        .padding()
                        
                    }
                }

class TriviaAPIService {
    
    func fetchTriviaQuestions(settings: QuizSettings) async throws -> [TriviaQuestion] {
        
        var urlString = "https://opentdb.com/api.php?amount=\(settings.amount)"
        
        if settings.category != 0 {
            urlString += "&category=\(settings.category)"
        }
        if !settings.difficulty.isEmpty {
            urlString += "&difficulty=\(settings.difficulty)"
        }
        if !settings.type.isEmpty {
            urlString += "&type=\(settings.type)"
        }
        
        guard let url = URL(string: urlString) else {
            throw URLError(.badURL)
        }
        
        let (data, response) = try await URLSession.shared.data(from: url)
        
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        
        let decoder = JSONDecoder()
        let triviaResponse = try decoder.decode(TriviaResponse.self, from: data)
        
        return triviaResponse.results
    }
    
    func fetchCategories() async throws -> [TriviaCategory] {
        guard let url = URL(string: "https://opentdb.com/api_category.php") else {
            throw URLError(.badURL)
        }
        
        let (data, _) = try await URLSession.shared.data(from: url)
        
        let decoder = JSONDecoder()
        let categoryResponse = try decoder.decode(CategoryResponse.self, from: data)
        
        return categoryResponse.triviaCategories
    }
}


struct Answer: Identifiable, Hashable {
    let id = UUID()
    let text: String
}


struct TriviaResponse: Decodable {
    let responseCode: Int
    let results: [TriviaQuestion]

    enum CodingKeys: String, CodingKey {
        case responseCode = "response_code"
        case results
    }
}


struct TriviaQuestion: Decodable, Identifiable {
    var id: String { question }
    
    let category: String
    let type: String
    let difficulty: String
    let question: String
    let correctAnswer: String
    
    let allAnswers: [Answer]

    enum CodingKeys: String, CodingKey {
        case category, type, difficulty, question
        case correctAnswer = "correct_answer"
        case incorrectAnswers = "incorrect_answers"
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        
        self.category = try container.decode(String.self, forKey: .category)
        self.type = try container.decode(String.self, forKey: .type)
        self.difficulty = try container.decode(String.self, forKey: .difficulty)
        self.question = try container.decode(String.self, forKey: .question)
        self.correctAnswer = try container.decode(String.self, forKey: .correctAnswer)
        
        let incorrectAnswers = try container.decode([String].self, forKey: .incorrectAnswers)
        
        let answerStrings = incorrectAnswers + [self.correctAnswer]
        
        self.allAnswers = answerStrings.map { Answer(text: $0) }.shuffled()
    }
}


struct CategoryResponse: Codable {
    let triviaCategories: [TriviaCategory]
    
    enum CodingKeys: String, CodingKey {
        case triviaCategories = "trivia_categories"
    }
}

struct TriviaCategory: Codable, Identifiable, Hashable {
    let id: Int
    let name: String
}


extension String {
    func decoded() -> String {
        var newString = self
        
        let replacements = [
            "&quot;": "\"",
            "&apos;": "'",
            "&#039;": "'",
            "&amp;": "&"
        ]
        
        replacements.forEach { (key, value) in
            newString = newString.replacingOccurrences(of: key, with: value)
        }
        
        return newString
    }
}


#Preview {
    ContentView()
}
