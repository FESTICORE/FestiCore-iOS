# frozen_string_literal: true

require_relative "download_release_metadata"

Dir.mktmpdir("asc-dry-run-") do |dir|
  raw = File.join(dir, "download")
  public_dir = File.join(dir, "public")
  FileUtils.mkdir_p([File.join(raw, "ko"), File.join(raw, "review_information")])
  files = {
    "primary_category.txt" => nil,
    "secondary_category.txt" => "LIFESTYLE",
    "ko/name.txt" => "FESTICORE",
    "ko/support_url.txt" => nil
  }
  files.each { |path, value| File.write(File.join(raw, path), "#{value}\n") }
  File.write(File.join(raw, "review_information", "demo_password.txt"), "synthetic private fixture")
  ReleaseMetadata.export_public(raw, public_dir, files)
  raise "Public fields did not match" unless Dir.glob("#{public_dir}/**/*.txt").length == files.length
  raise "Missing primary category should remain blank" unless File.read(File.join(public_dir, "primary_category.txt")) == "\n"
  raise "Confidential review fixture escaped filtering" if File.exist?(File.join(public_dir, "review_information"))
  raise "Locale pattern accepted traversal" if ReleaseMetadata::LOCALE.match?("../../etc")
  version = Struct.new(:release_type, :build).new("MANUAL", nil)
  readiness = ReleaseMetadata.edit_readiness(version, files.merge("en-US/support_url.txt" => "https://example.com/support"))
  raise "Unexpected readiness summary" unless readiness == {
    release_type: "MANUAL", selected_build: nil, primary_category_present: false,
    support_url_present: { "ko" => false, "en-US" => true }
  }

  external = File.join(dir, "external")
  FileUtils.mkdir(external)
  File.write(File.join(external, "name.txt"), "FESTICORE\n")
  File.symlink(external, File.join(raw, "symlink"))
  begin
    ReleaseMetadata.export_public(raw, File.join(dir, "invalid"), files.merge("symlink/name.txt" => "FESTICORE"))
    raise "Symlinked directory should fail"
  rescue ReleaseMetadata::VerificationError => error
    raise unless error.message == "ASC metadata file mismatch"
  end

  File.write(File.join(raw, "ko/name.txt"), "unexpected\n")
  begin
    ReleaseMetadata.export_public(raw, File.join(dir, "invalid"), files)
    raise "Mismatch should fail"
  rescue ReleaseMetadata::VerificationError => error
    raise unless error.message == "ASC metadata file mismatch"
  end
end
puts "ASC metadata allowlist dry-run passed"

module Spaceship
  UnauthorizedAccessError = Class.new(StandardError)
  AccessForbiddenError = Class.new(StandardError)
  ProgramLicenseAgreementUpdated = Class.new(StandardError)
  UnexpectedResponse = Class.new(StandardError)

  module ConnectAPI
    class << self
      attr_accessor :app_infos_response, :app_infos_request, :review_detail_response
    end

    def self.get_app_infos(**request)
      self.app_infos_request = request
      app_infos_response
    end

    def self.get_app_store_review_detail(app_store_version_id:)
      raise "Expected editable version ID" unless app_store_version_id == "expected-version"

      review_detail_response
    end

    module AppDataUsageCategory
      module ID
        PRODUCT_INTERACTION = "PRODUCT_INTERACTION"
      end
    end

    module AppDataUsagePurpose
      module ID
        ANALYTICS = "ANALYTICS"
      end
    end

    module AppDataUsageDataProtection
      module ID
        DATA_NOT_COLLECTED = "DATA_NOT_COLLECTED"
        DATA_LINKED_TO_YOU = "DATA_LINKED_TO_YOU"
      end
    end
  end
end

module FastlaneCore
  module Interface
    FastlaneError = Class.new(StandardError)
  end
end

module Faraday
  Error = Class.new(StandardError)
end

snapshot_page = Struct.new(:body)
snapshot_response = Struct.new(:all_pages, :client)
lifestyle = { "type" => "appCategories", "id" => "LIFESTYLE" }
selected = {
  "id" => "chosen", "attributes" => { "state" => "PREPARE_FOR_SUBMISSION" },
  "relationships" => { "primaryCategory" => { "data" => nil }, "secondaryCategory" => { "data" => lifestyle } }
}
other = { "id" => "different", "relationships" => { "primaryCategory" => {}, "secondaryCategory" => { "data" => lifestyle } } }
pages = snapshot_response.new([
  snapshot_page.new({ "data" => [selected], "included" => [lifestyle] }),
  snapshot_page.new({ "data" => [other], "included" => [lifestyle] })
])
summary = ReleaseMetadata.app_info_categories(pages, "chosen")
raise "Lost paginated AppInfo" unless summary.fetch(:rows).size == 2
raise "Wrong selected AppInfo" unless summary[:status] == "read" && summary[:rows].first[:selected] && !summary[:rows].last[:selected]
raise "Null category linkage should be unset" unless summary[:rows].first[:primary] == { status: "unset" }
raise "Direct linked category should remain public" unless summary[:rows].first[:secondary] == { status: "linked", category: "LIFESTYLE" }
raise "Missing linkage should be unavailable" unless summary[:rows].last[:primary] == { status: "unavailable" }
raise "Included record required for the list endpoint" unless ReleaseMetadata.category_link({ "data" => lifestyle }, included: []) == { status: "unavailable" }
raise "Must not select a different AppInfo" unless ReleaseMetadata.app_info_categories(pages, "missing")[:status] == "selection_unverified"
without_included = snapshot_response.new([snapshot_page.new({ "data" => [selected] }), pages.all_pages.last])
raise "Category must resolve on its own page" unless ReleaseMetadata.app_info_categories(without_included, "chosen")[:rows].first[:secondary] == { status: "unavailable" }
raise "Unexpected category type was retained" unless ReleaseMetadata.category_link({ "data" => lifestyle.merge("type" => "unexpected") })[:status] == "unavailable"
raise "Unexpected category ID was retained" unless ReleaseMetadata.category_link({ "data" => lifestyle.merge("id" => "unexpected") })[:status] == "unavailable"

relationship_calls = []
relationship_responses = [snapshot_page.new({ "data" => nil }), snapshot_page.new({ "data" => lifestyle }), nil]
client = Object.new
client.define_singleton_method(:get) do |path|
  relationship_calls << path
  raise Spaceship::UnexpectedResponse, "synthetic ASC error" if relationship_responses.empty?

  relationship_responses.shift
end
pages.client = client
Spaceship::ConnectAPI.app_infos_response = pages
record = Struct.new(:id)
app = record.new("6825643987")
ReleaseMetadata.category_diagnostic(app, record.new("unexpected / private"))
raise "Invalid AppInfo identifier reached endpoint" unless relationship_calls.empty?
edit_id = "00000000-1234-1234-1234-000000000000"
direct = ReleaseMetadata.category_diagnostic(app, record.new(edit_id))
raise "Category query lost required includes" unless Spaceship::ConnectAPI.app_infos_request == {
  app_id: "6825643987", includes: "primaryCategory,secondaryCategory"
}
raise "Independent linkage endpoint was not read" unless relationship_calls == ["v1/appInfos/#{edit_id}/relationships/primaryCategory"]
raise "Independent null relationship was not retained" unless direct[:editable_primary_relationship] == { status: "unset" }
[{ status: "linked", category: "LIFESTYLE" }, { status: "unavailable" }, { status: "unexpected_response" }].each do |expected|
  direct = ReleaseMetadata.category_diagnostic(app, record.new(edit_id))
  raise "Independent category linkage had the wrong status" unless direct[:editable_primary_relationship] == expected
end

review = Struct.new(:demo_account_required, :contact_first_name, :contact_last_name, :contact_email, :contact_phone, :demo_account_name, :demo_account_password)
readiness = ReleaseMetadata.review_readiness(review.new(true, "first", "last", "contact", "phone", "reviewer", "synthetic demo password"))
raise "Private review details escaped" unless readiness == { status: "read", contacts_complete: true, demo_required: true, demo_fields_complete: true }
raise "Unknown demo requirement must stay unknown" unless ReleaseMetadata.review_readiness(review.new(nil))[:demo_required].nil?
raise "Incomplete contacts are not ready" unless ReleaseMetadata.review_readiness(review.new(false, "  ")) == {
  status: "read", contacts_complete: false, demo_required: false, demo_fields_complete: nil
}
raise "Missing response is unavailable" unless ReleaseMetadata.review_diagnostic("expected-version") == { status: "unavailable" }
Spaceship::ConnectAPI.review_detail_response = snapshot_page.new({ "data" => nil })
raise "Explicit absence must be reported" unless ReleaseMetadata.review_diagnostic("expected-version") == { status: "absent" }
review_response = Struct.new(:body, :to_models).new({ "data" => {} }, [review.new(nil)])
Spaceship::ConnectAPI.review_detail_response = review_response
raise "Review detail present must be summarized" unless ReleaseMetadata.review_diagnostic("expected-version")[:status] == "read"

usage = Struct.new(:category, :purpose, :data_protection)
usage_id = Struct.new(:id)
read = usage.new(usage_id.new("PRODUCT_INTERACTION"), usage_id.new("ANALYTICS"), usage_id.new("DATA_LINKED_TO_YOU"))
none = usage.new(nil, nil, usage_id.new("DATA_NOT_COLLECTED"))
raise "Empty privacy list is ambiguous" unless ReleaseMetadata.privacy_readiness([], true)[:status] == "unknown_empty"
raise "Publish state is required" unless ReleaseMetadata.privacy_readiness([read], nil)[:status] == "unknown_publish_state"
raise "Publish state must be Boolean" unless ReleaseMetadata.privacy_readiness([read], "true")[:status] == "unknown_publish_state"
raise "Privacy rules not reported" unless ReleaseMetadata.privacy_readiness([read], false) == {
  status: "read", published: false, rows: [{ category: "PRODUCT_INTERACTION", purpose: "ANALYTICS", protection: "DATA_LINKED_TO_YOU" }]
}
raise "Explicit no collection not recognized" unless ReleaseMetadata.privacy_readiness([none], true) == { status: "read_no_data_collected", published: true }
raise "Conflicting privacy rows accepted" unless ReleaseMetadata.privacy_readiness([read, none], true)[:status] == "unexpected_data_usage"
read.purpose = nil
raise "Known category and protection can have no purpose" unless ReleaseMetadata.privacy_readiness([read], true)[:rows].first.fetch(:purpose).nil?
read.category = usage_id.new("synthetic secret value")
raise "Unhandled enum might disclose raw value" unless ReleaseMetadata.privacy_readiness([read], true) == { status: "unexpected_data_usage" }
{
  Spaceship::UnauthorizedAccessError => "unauthorized",
  Spaceship::AccessForbiddenError => "forbidden",
  Spaceship::ProgramLicenseAgreementUpdated => "forbidden_agreement",
  Spaceship::UnexpectedResponse => "unexpected_response",
  FastlaneCore::Interface::FastlaneError => "unexpected_response",
  Faraday::Error => "transport",
  ArgumentError => "unavailable"
}.each do |error, status|
  diagnostic = ReleaseMetadata.read_diagnostic { raise error, "synthetic private response" }
  raise "Protected ASC response must not be exported" unless diagnostic == { status: status }
end
puts "ASC category, review-access and privacy diagnostic dry-run passed"
