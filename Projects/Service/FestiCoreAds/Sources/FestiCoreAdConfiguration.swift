//
//  FestiCoreAdConfiguration.swift
//  FestiCoreAds
//
//  Created by FestiCore on 12/2/26.
//

import FestiCoreDesignKit
import FestiCoreNetworkInterface
import Foundation

struct FestiCoreAdConfiguration: Decodable, Sendable {
  let provider: String
  let enabled: Bool
  let placements: [String]

  var enabledPlacements: Set<FCNativeAdCard.Placement> {
    guard provider == "admob", enabled else { return [] }
    let parsed = placements.compactMap(FCNativeAdCard.Placement.init(rawValue:))
    guard parsed.count == placements.count else { return [] }
    return Set(parsed)
  }

  static func fetch() async throws -> Set<FCNativeAdCard.Placement> {
    guard let host = Bundle.main.object(forInfoDictionaryKey: "FestiCoreAPIHost") as? String,
          let url = endpoint(host: host) else { return [] }
    var request = URLRequest(
      url: url,
      cachePolicy: .reloadIgnoringLocalCacheData,
      timeoutInterval: 5
    )
    request.httpShouldHandleCookies = false
    let result = try await URLSession.shared.data(
      for: request,
      delegate: nil
    )
    let data = result.0
    guard let response = result.1 as? HTTPURLResponse,
          response.url == url,
          response.statusCode == 200,
          response.value(forHTTPHeaderField: "Cache-Control")?.lowercased()
            .split(separator: ",").contains(where: {
              $0.trimmingCharacters(in: .whitespaces) == "no-store"
            }) == true,
          data.count <= 4096 else { return [] }
    return try permittedPlacements(in: data)
  }

  static func endpoint(host: String) -> URL? {
    guard !host.isEmpty else { return nil }
    var components = URLComponents()
    components.scheme = "https"
    components.host = host
    components.path = "/api/v1/config/ads"
    return components.url
  }

  static func permittedPlacements(in data: Data) throws -> Set<FCNativeAdCard.Placement> {
    let envelope = try JSONDecoder().decode(
      BaseResponseDTO<Self>.self,
      from: data
    )
    return envelope.code == "SUCCESS" ? envelope.data.enabledPlacements : []
  }
}
