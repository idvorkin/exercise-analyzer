//  Story 078 (ea-91u, #452/#453): Trim end aborted the app in Health with "Authorization for HKWorkoutTypeIdentifier
//  should also be requested when requesting authorization to share HKWorkoutRouteTypeIdentifier". The oracle is
//  that rule: every share set naming workout routes names workouts too.

import XCTest

@testable import ExerciseCore

#if canImport(HealthKit)
  import HealthKit
#endif

final class HealthAccessTests: XCTestCase {
  func testEveryAskThatSharesRoutesSharesWorkouts() {
    for request in HealthAccessRequest.all {
      XCTAssertTrue(request.isValid, "shares routes without workouts: \(request)")
      if request.share.contains(.routes) { XCTAssertTrue(request.share.contains(.workouts), "\(request)") }
    }
  }

  func testTheRouteCheckIsThePagesEditAsk() {
    XCTAssertEqual(HealthAccessRequest.routeCheck, .edit)
    XCTAssertEqual(HealthAccessRequest.edit.share, [.workouts, .routes])
    XCTAssertEqual(HealthAccessRequest.edit.read, [.workouts, .heartRate, .routes])
  }

  func testTheWatchSharesRoutesOnlyForARoutedSession() {
    XCTAssertEqual(HealthAccessRequest.watchWorkout(routed: false).share, [.workouts])
    XCTAssertEqual(HealthAccessRequest.watchWorkout(routed: true).share, [.workouts, .routes])
  }

  func testTheRuleItself() {
    XCTAssertFalse(HealthAccessRequest(share: [.routes], read: [.routes]).isValid)
    XCTAssertTrue(HealthAccessRequest(share: [], read: [.routes]).isValid)
  }

  #if canImport(HealthKit)
    /// The HealthKit sets the app hands to Health, checked as Health checks them.
    func testHealthKitShareSetsWithTheRouteHoldTheWorkoutType() {
      for request in HealthAccessRequest.all where request.shareTypes.contains(HKSeriesType.workoutRoute()) {
        XCTAssertTrue(request.shareTypes.contains(HKObjectType.workoutType()), "\(request)")
      }
      XCTAssertEqual(
        HealthAccessRequest.edit.shareTypes, [HKObjectType.workoutType(), HKSeriesType.workoutRoute()])
    }
  #endif
}
