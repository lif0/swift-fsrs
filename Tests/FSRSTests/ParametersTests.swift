import Foundation
import FSRS
import Testing

@Test func defaultWeightsRoundTripAsAnArray() throws {
    let weights = Parameters.default
    let data = try JSONEncoder().encode(weights)
    #expect(try JSONDecoder().decode([Float].self, from: data).count == 34)
    #expect(try JSONDecoder().decode(Parameters.self, from: data) == weights)
}

@Test func malformedParameters() {
    #expect(throws: Parameters.ValidationError.wrongCount(21)) {
        try Parameters(Array(repeating: 1, count: 21))
    }
    #expect(throws: Parameters.ValidationError.wrongCount(0)) {
        try JSONDecoder().decode(Parameters.self, from: Data("[]".utf8))
    }
    for value in [Float.nan, .infinity, -.infinity] {
        var weights = Parameters.default.values
        weights[33] = value
        #expect(throws: Parameters.ValidationError.nonFinite(index: 33)) {
            try Parameters(weights)
        }
    }
}

@Test func dependentParameterBounds() throws {
    var weights = Parameters.default.values
    weights[0] = 90
    weights[25] = 1
    weights[26] = 0
    weights[33] = -1
    let clipped = try Parameters(weights).values
    #expect(Array(clipped.prefix(4)) == [50, 50, 50, 50])
    #expect(clipped[25] == 0.85)
    #expect(clipped[26] == clipped[25])
    #expect(clipped[33] == 0)
}
