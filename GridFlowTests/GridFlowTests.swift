//
//  GridFlowTests.swift
//  GridFlowTests
//
//  Created by Bryan on 1/1/26.
//

import Foundation
import Testing
@testable import Streaksy

struct GridFlowTests {
    @MainActor
    @Test func storeStateDecodesLegacyPayloadWithoutEvents() throws {
        let json = """
        {
          "habits": [],
          "routines": []
        }
        """

        let decoder = JSONDecoder()
        let state = try decoder.decode(GFStoreState.self, from: Data(json.utf8))

        #expect(state.habits.isEmpty)
        #expect(state.routines.isEmpty)
        #expect(state.events.isEmpty)
    }

    @Test func sharedURLsUseExpectedFilenames() {
        #expect(GFShared.storeURL().lastPathComponent == GFShared.storeFilename)
        #expect(GFShared.snapshotURL().lastPathComponent == GFShared.snapshotFilename)
    }

    @Test func seededStateIncludesSampleDataForAllSections() {
        let seeded = GFStoreState.seeded()

        #expect(!seeded.habits.isEmpty)
        #expect(!seeded.routines.isEmpty)
        #expect(!seeded.events.isEmpty)
    }
}
