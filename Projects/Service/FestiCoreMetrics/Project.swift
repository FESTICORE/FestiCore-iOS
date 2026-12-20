//
//  Project.swift
//  FestiCoreMetrics
//
//  Created by FestiCore on 12/20/26.
//

import ProjectDescription
import ProjectTemplatePlugin
import DependencyPlugin
import DependencyPackagePlugin

let project = Project.makeModule(
  name: "FestiCoreMetrics",
  product: .framework,
  dependencies: [
    .core(
      .network,
      .interface
    ),
    .service(
      .device,
      .interface
    ),
    .SPM.alamofire
  ],
  hasTests: true,
  hasInterface: true,
  interfaceDependencies: [
    .SPM.dependencies
  ]
)
