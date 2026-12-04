//
//  Project.swift
//  FestiCoreAds
//
//  Created by FestiCore on 12/4/26.
//

import ProjectDescription
import ProjectTemplatePlugin
import DependencyPlugin
import DependencyPackagePlugin

// 광고를 빼는 빌드(AdMobBuild.includesAds == false)는 SDK 없이 빈 ViewModifier만 컴파일한다.
let project = Project.makeModule(
  name: "FestiCoreAds",
  dependencies: [
    .ui(.designSystem),
    .core(
      .network,
      .interface
    )
  ] + AdMobBuild.dependencies,
  targetSettings: AdMobBuild.compilationSettings,
  hasTests: true
)
