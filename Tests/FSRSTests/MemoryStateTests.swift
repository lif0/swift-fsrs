import Foundation
import FSRS
import Testing

@Test func initialStates() {
    let model = FSRS()
    let difficulties: [Float] = [6.1686, 5.261278, 3.5307243, 1]
    for (index, rating) in Rating.allCases.enumerated() {
        let state = model.initialState(after: rating)
        #expect(state.stability == Parameters.default.values[index])
        #expect(state.shortTermStability == state.stability * 0.8)
        #expect(abs(state.difficulty - difficulties[index]) < 0.00001)
    }
}

@Test func persistedStatesAreValidated() throws {
    let state = FSRS().initialState(after: .again)
    let data = try JSONEncoder().encode(state)
    #expect(try JSONDecoder().decode(MemoryState.self, from: data) == state)
    let invalid = Data(#"{"stability":1,"shortTermStability":0,"difficulty":5}"#.utf8)
    #expect(throws: FSRSError.invalidMemoryState) {
        try JSONDecoder().decode(MemoryState.self, from: invalid)
    }
    #expect(throws: FSRSError.invalidMemoryState) {
        try MemoryState(stability: .nan, shortTermStability: 1, difficulty: 4)
    }
}
