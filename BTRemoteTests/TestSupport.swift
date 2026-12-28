@testable import BTRemote
import Foundation
import Testing

/// The app's strings for one language, whatever language the test host runs in.
func appBundle(for language: String) throws -> Bundle {
    let path = try #require(Bundle.main.path(forResource: language, ofType: "lproj"))
    return try #require(Bundle(path: path))
}
