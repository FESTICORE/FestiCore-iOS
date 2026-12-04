import APIEndpoint
import FestiCoreNetworkInterface
import Foundation
import Testing

@Suite("크루 생성 요청 계약")
struct CrewRequestTests {
  @Test func createUsesAuthenticatedPostAndOmitsAbsentNickname() throws {
    let sessionID = UUID()
    let endpoint = CrewRequest.create(
      body: CrewCreateBody(
        festivalId: "fst_1",
        name: "친구들"
      ),
      sessionID: sessionID
    )
    let request = try endpoint.asURLRequest(baseURL: URL(string: "https://festicore.test")!)
    let data = try #require(request.httpBody)
    let body = try #require(JSONSerialization.jsonObject(with: data) as? [String: String])

    #expect(request.url?.path == "/api/v1/crews")
    #expect(request.httpMethod == "POST")
    #expect(endpoint.authorization == .sessionBound(sessionID))
    #expect(endpoint.maxRetryAttempts == 0)
    #expect(body == ["festivalId": "fst_1", "name": "친구들"])
  }

  @Test func createIncludesProvidedNickname() throws {
    let endpoint = CrewRequest.create(
      body: CrewCreateBody(
        festivalId: "fst_1",
        name: "친구들",
        nickname: "로이"
      ),
      sessionID: UUID()
    )
    let request = try endpoint.asURLRequest(baseURL: URL(string: "https://festicore.test")!)
    let data = try #require(request.httpBody)
    let body = try #require(JSONSerialization.jsonObject(with: data) as? [String: String])
    #expect(body["nickname"] == "로이")
  }

  @Test func gatherResponsePostsResponseWithoutRetry() throws {
    let sessionID = UUID()
    let endpoint = CrewGatherResponseRequest(
      crewID: "crw_1",
      gatherID: "gth_1",
      body: CrewGatherResponseBody(response: "going"),
      sessionID: sessionID
    )
    let request = try endpoint.asURLRequest(baseURL: URL(string: "https://festicore.test")!)
    let data = try #require(request.httpBody)
    let body = try #require(JSONSerialization.jsonObject(with: data) as? [String: String])

    #expect(request.url?.path == "/api/v1/crews/crw_1/gather/gth_1/response")
    #expect(request.httpMethod == "POST")
    #expect(endpoint.authorization == .sessionBound(sessionID))
    #expect(endpoint.maxRetryAttempts == 0)
    #expect(body == ["response": "going"])
  }

  @Test func leaveDeletesMyMembershipWithoutBody() throws {
    let sessionID = UUID()
    let endpoint = CrewRequest.removeMember(
      crewID: "crw_1",
      userID: "usr_me",
      sessionID: sessionID
    )
    let request = try endpoint.asURLRequest(baseURL: URL(string: "https://festicore.test")!)

    #expect(request.url?.path == "/api/v1/crews/crw_1/members/usr_me")
    #expect(request.httpMethod == "DELETE")
    #expect(endpoint.authorization == .sessionBound(sessionID))
    #expect(request.httpBody == nil)
  }

  @Test func memberReportSendsReasonAndNoteWithBoundSession() throws {
    let sessionID = UUID()
    let endpoint = CrewRequest.reportMember(
      crewID: "crw_1",
      userID: "usr_2",
      body: CrewMemberReportBody(
        reason: "harassment",
        note: "신고 메모"
      ),
      sessionID: sessionID
    )
    let request = try endpoint.asURLRequest(baseURL: URL(string: "https://festicore.test")!)
    let data = try #require(request.httpBody)
    let body = try #require(JSONSerialization.jsonObject(with: data) as? [String: String])
    #expect(request.url?.path == "/api/v1/crews/crw_1/members/usr_2/report")
    #expect(request.httpMethod == "POST")
    #expect(endpoint.authorization == .sessionBound(sessionID))
    #expect(endpoint.maxRetryAttempts == 0)
    #expect(body == ["reason": "harassment", "note": "신고 메모"])
  }

  @Test func memberBlockAndUnblockUseBoundSessionWithoutBodyOrRetry() throws {
    let sessionID = UUID()
    let block = CrewRequest.blockMember(
      crewID: "crw_1",
      userID: "usr_2",
      sessionID: sessionID
    )
    let unblock = CrewRequest.unblockMember(
      userID: "usr_2",
      sessionID: sessionID
    )
    let examples = [
      (block, "/api/v1/crews/crw_1/members/usr_2/block", "POST"),
      (unblock, "/api/v1/crews/blocked/usr_2", "DELETE")
    ]
    for example in examples {
      let endpoint = example.0
      let path = example.1
      let verb = example.2
      let request = try endpoint.asURLRequest(baseURL: URL(string: "https://festicore.test")!)
      #expect(request.url?.path == path)
      #expect(request.httpMethod == verb)
      #expect(endpoint.authorization == .sessionBound(sessionID))
      #expect(endpoint.maxRetryAttempts == 0)
      #expect(request.httpBody == nil)
    }
  }

  @Test func blockedFlagManagementUsesBoundSessionWithoutBodyOrRetry() throws {
    let sessionID = UUID()
    let list = FlagUserRequest.blockedList(sessionID: sessionID)
    let unblock = FlagUserRequest.unblock(
      flagID: "flg_1",
      sessionID: sessionID
    )
    let examples = [
      (list, "/api/v1/flags/blocked/list", "GET"),
      (unblock, "/api/v1/flags/blocked/flg_1", "DELETE")
    ]
    for example in examples {
      let endpoint = example.0
      let path = example.1
      let verb = example.2
      let request = try endpoint.asURLRequest(baseURL: URL(string: "https://festicore.test")!)
      #expect(request.url?.path == path)
      #expect(request.httpMethod == verb)
      #expect(endpoint.authorization == .sessionBound(sessionID))
      #expect(endpoint.maxRetryAttempts == 0)
      #expect(request.httpBody == nil)
    }
  }
}
