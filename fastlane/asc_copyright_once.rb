require "digest"
require "json"
require "net/http"
require "spaceship"

module CopyrightOnce
  class GuardError < StandardError; end

  API = Spaceship::ConnectAPI
  APP_ID = "6825643987"
  BUNDLE_ID = "io.festiCore.co"
  PLATFORM = "IOS"
  VERSION = "1.0.0"
  HOST = "api.appstoreconnect.apple.com"
  EXPECTED = { "copyright" => "@FestiCore", "build" => "2611301531",
               "version_state" => "WAITING_FOR_REVIEW", "release_type" => "MANUAL",
               "submission_state" => "WAITING_FOR_REVIEW" }.freeze
  DESIRED = "2026 FestiCore"
  ACTIVE_STATES = %w[WAITING_FOR_REVIEW IN_REVIEW UNRESOLVED_ISSUES READY_FOR_REVIEW CANCELING].freeze

  module_function

  def guard(condition, message)
    raise GuardError, message unless condition
  end

  def authenticate
    guard(Gem.loaded_specs.fetch("fastlane").version.to_s == "2.231.1", "Fastlane version mismatch")
    key = ENV.values_at("APP_STORE_CONNECT_API_KEY_ID", "APP_STORE_CONNECT_ISSUER_ID", "APP_STORE_CONNECT_API_KEY_CONTENT")
    guard(key.none? { |part| part.to_s.empty? }, "ASC credentials unavailable")
    API.token = API::Token.create(key_id: key[0], issuer_id: key[1], key: key[2], is_key_content_base64: true, duration: 900)
    guard(!API.token.in_house, "Unexpected ASC token audience")
  end

  def observe(errors, stage)
    yield
  rescue StandardError => error
    errors[stage] = error.class.name
    nil
  end

  def linked_version(submission)
    return submission.app_store_version_for_review.id if submission.app_store_version_for_review

    items = API::ReviewSubmissionItem.all(review_submission_id: submission.id, includes: "appStoreVersion")
    ids = items.filter_map { |item| item.app_store_version&.id }.uniq
    ids.first if ids.one?
  end

  def snapshot(previous = nil)
    app = API::App.get(app_id: APP_ID)
    guard(app&.id == APP_ID && app.bundle_id == BUNDLE_ID && app.name == "FESTICORE", "ASC app identity mismatch")
    errors = {}
    versions = observe(errors, "version_discovery") { app.get_app_store_versions(filter: { platform: PLATFORM }, includes: nil) }
    matches = Array(versions).select { |version| version.version_string == VERSION && version.platform == PLATFORM }
    version_id = previous&.fetch("version_id") || (matches.first.id if matches.one?)
    guard(version_id.to_s.match?(/\A[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}\z/i), "Missing or invalid version ID")

    record = API.get_app_store_version(app_store_version_id: version_id, includes: "build").body.fetch("data")
    attributes = record.fetch("attributes")
    guard(record["id"] == version_id && record["type"] == "appStoreVersions" &&
          attributes.values_at("platform", "versionString") == [PLATFORM, VERSION], "Direct version GET mismatch")
    build = observe(errors, "build") { API.get_build(app_store_version_id: version_id).first }
    build_link = record.dig("relationships", "build", "data", "id")

    candidates = observe(errors, "active_submissions") do
      app.get_review_submissions(filter: { platform: PLATFORM, state: ACTIVE_STATES.join(",") },
                                 includes: "appStoreVersionForReview")
    end
    submissions = Array(candidates).map do |candidate|
      submission_snapshot(candidate, errors)
    end.sort_by { |entry| entry.fetch("id") }
    prior_submission_id = previous&.fetch("submission_id")
    submission = if prior_submission_id
                   submissions.find { |entry| entry.fetch("id") == prior_submission_id } ||
                     observe(errors, "previous_submission") do
                       requested = API::ReviewSubmission.get(review_submission_id: prior_submission_id, includes: "appStoreVersionForReview")
                       submission_snapshot(requested, errors) if requested
                     end
                 elsif submissions.one?
                   submissions.first
                 end

    relationships = record.fetch("relationships", {}).filter_map do |key, value|
      [key, value["data"]] if value.key?("data")
    end.to_h
    other_fields = [attributes.reject { |key, _| key == "copyright" }, relationships]
    {
      "app_id" => APP_ID, "bundle_id" => BUNDLE_ID, "platform" => PLATFORM, "version" => VERSION,
      "version_id" => version_id, "matching_version_ids" => matches.map(&:id).sort,
      "copyright" => attributes.fetch("copyright"), "version_state" => attributes.fetch("appVersionState"),
      "legacy_version_state" => attributes["appStoreState"], "release_type" => attributes.fetch("releaseType"),
      "build" => build&.version, "build_id" => build&.id, "version_build_link_id" => build_link,
      "submission_id" => submission&.fetch("id"), "submission_state" => submission&.fetch("state"),
      "active_submissions" => submissions, "observation_errors" => errors,
      "other_version_fields_sha256" => Digest::SHA256.hexdigest(JSON.generate(canonical(other_fields)))
    }
  end

  def submission_snapshot(submission, errors)
    {
      "id" => submission.id, "platform" => submission.platform, "state" => submission.state,
      "linked_version_id" => observe(errors, "submission_link") { linked_version(submission) }
    }
  end

  def require_complete_snapshot(snapshot)
    id = snapshot.fetch("version_id")
    guard(snapshot.fetch("matching_version_ids") == [id], "Expected one matching iOS version")
    build_id = snapshot.fetch("build_id")
    guard(build_id && build_id == snapshot.fetch("version_build_link_id"), "Selected build linkage missing or inconsistent")
    submissions = snapshot.fetch("active_submissions")
    guard(submissions.one? && submissions.first.values_at("platform", "linked_version_id") == [PLATFORM, id],
          "Expected one active iOS review submission linked to target version")
    guard(snapshot.fetch("observation_errors").empty?, "One or more ASC observations failed")
  end

  def canonical(value)
    case value
    when Hash then value.sort.to_h.transform_values { |item| canonical(item) }
    when Array then value.map { |item| canonical(item) }
    else value
    end
  end

  def save(name, data)
    File.write(File.join(ENV.fetch("COPYRIGHT_RECEIPT_DIR"), name), JSON.pretty_generate(data) + "\n", mode: "wx")
  end

  def read(name)
    path = File.join(ENV.fetch("COPYRIGHT_RECEIPT_DIR"), name)
    JSON.parse(File.read(path)) if File.file?(path)
  end

  def baseline_matches?(snapshot)
    EXPECTED.all? do |key, expected|
      snapshot.fetch(key) == expected || (key == "copyright" && snapshot.fetch(key) == DESIRED)
    end
  end

  def patch_once(version_id, payload)
    http = Net::HTTP.new(HOST, 443, nil)
    http.use_ssl = true
    http.verify_mode = OpenSSL::SSL::VERIFY_PEER
    http.open_timeout = 15
    http.read_timeout = 25
    http.write_timeout = 15
    http.max_retries = 0
    request = Net::HTTP::Patch.new("/v1/appStoreVersions/#{version_id}",
                                   { "Accept" => "application/json", "Content-Type" => "application/json" })
    request["Authorization"] = "Bearer #{API.token.text}"
    request.body = JSON.generate(payload)
    http.request(request)
  end

  def apple_error(response)
    errors = JSON.parse(response.body.to_s).fetch("errors", [])
    return [] unless errors.is_a?(Array)

    errors.take(5).filter_map do |error|
      next unless error.is_a?(Hash)
      code = error["code"].to_s
      detail = error.values_at("title", "detail").map do |part|
        text = part.to_s
        next unless text.match?(/copyright|app.?store version|review state/i)
        text.gsub(/[^\p{Print}]/, " ").gsub(/[^\s]+@[^\s]+|[A-Za-z0-9+_=\/.\-]{32,}/, "[redacted]")[0, 300]
      end.compact
      { "code" => (code if code.match?(/\A[A-Z0-9_.-]{1,100}\z/)), "description" => detail }
    end
  rescue JSON::ParserError, TypeError, NoMethodError
    []
  end

  def apply
    before = snapshot
    save("before.json", before)
    if before["copyright"] == DESIRED
      save("attempt.json", "patch_calls" => 0, "outcome" => "already_matched")
      return
    end
    require_complete_snapshot(before)
    guard(baseline_matches?(before), "ASC state differs from read-only baseline")
    current = snapshot(before)
    save("prepatch.json", current)
    guard(current == before, "ASC state changed before PATCH")
    id = current.fetch("version_id")
    payload = { "data" => { "type" => "appStoreVersions", "id" => id, "attributes" => { "copyright" => DESIRED } } }
    save("attempt.json", "patch_calls" => 1, "method" => "PATCH", "host" => HOST,
                         "path" => "/v1/appStoreVersions/#{id}", "body" => payload)
    begin
      response = patch_once(id, payload)
    rescue StandardError => error
      save("result.json", "outcome" => "transport_unconfirmed", "error_class" => error.class.name)
      raise
    end
    status = response.code.to_i
    accepted = status == 200
    outcome = if accepted
                "accepted"
              elsif (300...400).cover?(status)
                "redirect_unconfirmed"
              else
                "non_200"
              end
    save("result.json", "outcome" => outcome, "http_status" => status,
                        "apple_errors" => accepted ? [] : apple_error(response))
    guard(accepted, "Apple returned HTTP #{response.code} for copyright PATCH")
  end

  def readback
    before = read("before.json")
    after = snapshot(before)
    save("after.json", after)
    return unless before

    changed = before.keys.select { |key| before[key] != after[key] }
    save("comparison.json", "changed_keys" => changed, "copyright_matches" => after["copyright"] == DESIRED)
    guard((changed - ["copyright"]).empty?, "ASC build, review, release or other version fields differ")
    require_complete_snapshot(after)
    guard(after["copyright"] == DESIRED, "Copyright did not match on independent readback")
  end

  def run
    guard(%w[apply readback].include?(ARGV.first) && ARGV.size == 1, "Invalid operation")
    authenticate
    ARGV.first == "apply" ? apply : readback
  rescue GuardError => error
    warn(error.message)
    false
  rescue StandardError => error
    warn("ASC #{ARGV.first} failed (#{error.class})")
    false
  end
end

exit(1) if $PROGRAM_NAME == __FILE__ && CopyrightOnce.run == false
