//
//  AppUpdateResponseDTO.swift
//  AppUpdateDomain
//
//  Created by FestiCore on 12/4/26.
//

/// iTunes Lookup API(`https://itunes.apple.com/lookup`) 응답.
struct AppUpdateResponseDTO: Decodable, Sendable {
  let resultCount: Int
  let results: [AppStoreInfoDTO]
}

struct AppStoreInfoDTO: Decodable, Sendable {
  let version: String
  let releaseNotes: String?
  let trackViewUrl: String
}
