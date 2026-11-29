# frozen_string_literal: true

require_relative "download_release_metadata"
require_relative "set_korean_support_url"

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

SupportLocale = Struct.new(:id, :locale, :support_url, :patches, :update_error) do
  def update(attributes:)
    patches << attributes
    raise update_error if update_error
  end
end
SupportVersion = Struct.new(:id, :version_string, :app_version_state, :get_app_store_version_localizations)

def support_version(*localizations, id: "first", state: KoreanSupportURL::EDITABLE_STATE)
  SupportVersion.new(id, KoreanSupportURL::VERSION, state, localizations)
end

def support_locale(value, id: "korean", locale: "ko", update_error: nil)
  SupportLocale.new(id, locale, value, [], update_error)
end

def expect_support_error(message)
  yield
  raise "Expected support update to fail"
rescue KoreanSupportURL::VerificationError => error
  raise unless error.message.include?(message)
end

approved_url = KoreanSupportURL::URL
stored = support_locale(approved_url)
verified = support_version(stored)
raise "Identical URL should skip PATCH" unless KoreanSupportURL.apply(verified) { verified } == "already_matched" && stored.patches.empty?

[nil, "", " \t"].each do |blank|
  unset = support_locale(blank)
  disposition = KoreanSupportURL.apply(support_version(unset)) { verified }
  raise "Expected only one logical supportUrl PATCH" unless disposition == "updated" && unset.patches == [{ supportUrl: approved_url }]
end

["#{approved_url}/", "https://example.com/support"].each do |different|
  conflict = support_locale(different)
  expect_support_error("Different ASC support URL") do
    KoreanSupportURL.apply(support_version(conflict)) { raise "Must not read back without PATCH or a match" }
  end
  raise "Unexpected support URL was overwritten" unless conflict.patches.empty?
end

[[], [support_locale(nil, locale: "en-US")], [support_locale(nil), support_locale(nil)], [support_locale(nil), support_locale(nil, locale: "en-US")]].each do |localizations|
  expect_support_error("exactly one Korean") do
    KoreanSupportURL.apply(support_version(*localizations)) { raise "Invalid locales must fail before readback" }
  end
end
expect_support_error("no longer prepared") do
  KoreanSupportURL.apply(support_version(stored, state: "WAITING_FOR_REVIEW")) { raise "Incorrect version state" }
end

uncertain = support_locale(nil, update_error: IOError.new("synthetic private transport error"))
expect_support_error("update outcome unknown") do
  KoreanSupportURL.apply(support_version(uncertain)) { raise "Must not read back within uncertain update" }
end
raise "Must not retry PATCH in application code" unless uncertain.patches.size == 1

[support_version(stored, id: "different-version"), support_version(support_locale(approved_url, id: "another-locale")), support_version(support_locale(nil))].each do |bad|
  expect_support_error("readback mismatch") { KoreanSupportURL.apply(verified) { bad } }
end
expect_support_error("readback failed") { KoreanSupportURL.apply(verified) { raise IOError, "synthetic private transport error" } }
puts "Korean ASC support URL dry-run passed"
