//
//  Project.swift
//  AppUpdateDomain
//
//  Created by FestiCore on 12/4/26.
//

import DependencyPackagePlugin
import DependencyPlugin
import ProjectDescription
import ProjectTemplatePlugin

let project = Project.makeModule(
  name: "AppUpdateDomain",
  product: .framework,
  dependencies: [
    .core(.logger),
    .SPM.dependencies
  ],
  hasTests: true,
  hasInterface: true,
  interfaceDependencies: [
    .SPM.dependencies,
    .external(name: "IssueReporting")
  ]
)
