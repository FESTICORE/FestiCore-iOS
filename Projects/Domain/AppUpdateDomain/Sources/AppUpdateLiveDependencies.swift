//
//  AppUpdateLiveDependencies.swift
//  AppUpdateDomain
//
//  Created by FestiCore on 12/4/26.
//

import AppUpdateDomainInterface
import Dependencies

extension AppUpdateRepositoryDependency: DependencyKey {
  public static var liveValue: any AppUpdateRepositoryInterface { return AppUpdateRepositoryImpl() }
}

extension AppUpdateUseCaseDependency: DependencyKey {
  public static var liveValue: any AppUpdateUseCaseInterface { return AppUpdateUseCaseImpl() }
}
