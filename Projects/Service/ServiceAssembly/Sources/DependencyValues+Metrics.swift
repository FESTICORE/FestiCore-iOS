//
//  DependencyValues+Metrics.swift
//  ServiceAssembly
//
//  Created by FestiCore on 12/20/26.
//

import Dependencies
import FestiCoreMetricsInterface

extension MetricsRecorderDependency: DependencyKey {
  public static var liveValue: any MetricsRecorder {
    return NetworkContainer.metricsRecorder
  }
}
