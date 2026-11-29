# frozen_string_literal: true

require_relative "download_release_metadata"

Dir.mktmpdir("asc-dry-run-") do |dir|
  raw = File.join(dir, "download")
  public_dir = File.join(dir, "public")
  FileUtils.mkdir_p([File.join(raw, "ko"), File.join(raw, "review_information")])
  files = {
    "primary_category.txt" => "LIFESTYLE",
    "ko/name.txt" => "FESTICORE",
    "ko/support_url.txt" => nil
  }
  files.each { |path, value| File.write(File.join(raw, path), "#{value}\n") }
  File.write(File.join(raw, "review_information", "demo_password.txt"), "synthetic private fixture")
  ReleaseMetadata.export_public(raw, public_dir, files)
  raise "Public fields did not match" unless Dir.glob("#{public_dir}/**/*.txt").length == files.length
  raise "Confidential review fixture escaped filtering" if File.exist?(File.join(public_dir, "review_information"))
  raise "Locale pattern accepted traversal" if ReleaseMetadata::LOCALE.match?("../../etc")
  version = Struct.new(:release_type, :build).new("MANUAL", nil)
  readiness = ReleaseMetadata.edit_readiness(version, files.merge("en-US/support_url.txt" => "https://example.com/support"))
  raise "Unexpected readiness summary" unless readiness == {
    release_type: "MANUAL", selected_build: nil, support_url_present: { "ko" => false, "en-US" => true }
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
