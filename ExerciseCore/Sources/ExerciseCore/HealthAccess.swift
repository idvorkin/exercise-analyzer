//  Every Health permission the phone and the watch ask for or check, in one place (ea-91u, #452/#453): Health
//  aborts the app, an exception no `try` catches, when a share set names workout routes without workouts.

import Foundation

#if canImport(HealthKit)
  import HealthKit
#endif

/// One Health data type the app asks about.
public enum HealthAccess: Hashable, Sendable {
  case workouts, routes, heartRate, activeEnergy, restingHeartRate
}

/// One ask (or status check): what to share, what to read.
public struct HealthAccessRequest: Sendable {
  public let share: Set<HealthAccess>
  public let read: Set<HealthAccess>

  /// The phone, when a mirrored workout first arrives (or a page asks to read, #239).
  public static let mirror = HealthAccessRequest(share: [.workouts], read: [.heartRate])
  /// The phone's edit ask, as Workouts or a saved workout's page opens (#349), routes included (094, ea-err).
  public static let edit = HealthAccessRequest(
    share: [.workouts, .routes], read: [.workouts, .heartRate, .routes])
  /// Inside Delete, Trim end and Change type: finding the wrist's records (asks nothing once `edit` was answered).
  public static let findRecords = HealthAccessRequest(share: [.workouts], read: [.workouts, .heartRate])
  /// The watch's workout: routes only for a session that records one (094).
  public static func watchWorkout(routed: Bool) -> HealthAccessRequest {
    HealthAccessRequest(
      share: routed ? [.workouts, .routes] : [.workouts], read: [.heartRate, .activeEnergy, .restingHeartRate])
  }

  /// Every ask and check the app makes, for the test of Health's rule.
  static let all: [HealthAccessRequest] = [
    mirror, edit, findRecords, watchWorkout(routed: false), watchWorkout(routed: true),
  ]
}

#if canImport(HealthKit)
  extension HealthAccess {
    public var sampleType: HKSampleType {
      switch self {
      case .workouts: HKObjectType.workoutType()
      case .routes: HKSeriesType.workoutRoute()
      case .heartRate: HKQuantityType(.heartRate)
      case .activeEnergy: HKQuantityType(.activeEnergyBurned)
      case .restingHeartRate: HKQuantityType(.restingHeartRate)
      }
    }
  }

  extension HealthAccessRequest {
    public var shareTypes: Set<HKSampleType> { Set(share.map(\.sampleType)) }
    public var readTypes: Set<HKObjectType> { Set(read.map { $0.sampleType as HKObjectType }) }
  }
#endif
