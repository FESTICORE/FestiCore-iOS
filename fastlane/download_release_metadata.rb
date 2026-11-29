# frozen_string_literal: true

require "fileutils"
require "json"
require "tmpdir"

module ReleaseMetadata
  BUNDLE_ID = "io.festiCore.co"
  APP_ID = "6825643987"
  VERSION = /\A(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\z/
  LOCALE = /\A[a-z]{2,3}(?:-[A-Za-z0-9]{2,8})*\z/
  VerificationError = Class.new(StandardError)
  APP_FIELDS = { name: :name, subtitle: :subtitle, privacy_url: :privacy_policy_url }.freeze
  VERSION_FIELDS = %i[description keywords support_url marketing_url promotional_text].freeze
  CATEGORIES = {
    primary_category: :primary_category,
    secondary_category: :secondary_category,
    primary_first_sub_category: :primary_subcategory_one,
    primary_second_sub_category: :primary_subcategory_two,
    secondary_first_sub_category: :secondary_subcategory_one,
    secondary_second_sub_category: :secondary_subcategory_two
  }.freeze

  def self.public_files(app_info, version)
    files = { "copyright.txt" => version.copyright }
    CATEGORIES.each do |name, field|
      files["#{name}.txt"] = app_info.public_send(field)&.id
    end
    app_locales = app_info.get_app_info_localizations
    version_locales = version.get_app_store_version_localizations
    raise VerificationError, "ASC localizations unavailable" if app_locales.empty? || version_locales.empty?
    app_locales.each do |item|
      raise VerificationError, "Unexpected app locale" unless LOCALE.match?(item.locale)
      APP_FIELDS.each do |name, field|
        files["#{item.locale}/#{name}.txt"] = item.public_send(field)
      end
    end
    version_locales.each do |item|
      raise VerificationError, "Unexpected version locale" unless LOCALE.match?(item.locale)
      VERSION_FIELDS.each do |field|
        files["#{item.locale}/#{field}.txt"] = item.public_send(field)
      end
      files["#{item.locale}/release_notes.txt"] = item.whats_new
    end
    files
  end

  def self.export_public(raw, destination, files)
    files.each do |path, value|
      source = File.join(raw, path)
      raise VerificationError, "ASC metadata file mismatch" unless File.file?(source) && !File.symlink?(source) &&
        File.realpath(source).start_with?("#{File.realpath(raw)}/") && File.read(source, encoding: "UTF-8") == "#{value}\n"
    end
    files.each_key do |path|
      target = File.join(destination, path)
      FileUtils.mkdir_p(File.dirname(target))
      FileUtils.cp(File.join(raw, path), target)
    end
  end

  def self.edit_readiness(version, files)
    {
      release_type: version.release_type,
      selected_build: version.build&.version,
      primary_category_present: !files.fetch("primary_category.txt").to_s.strip.empty?,
      support_url_present: files.filter_map { |path, value|
        locale = path.delete_suffix("/support_url.txt") if path.end_with?("/support_url.txt")
        [locale, !value.to_s.strip.empty?] if locale
      }.to_h
    }
  end

  def self.download(app_info, version, live:, root:, key_file:, gemfile:)
    number = version.version_string
    raise VerificationError, "Unexpected ASC version" unless VERSION.match?(number)
    scope = live ? "live" : "edit"
    raw = File.join(root, scope)
    options = [
      "--app_identifier", BUNDLE_ID, "--app_version", number, "--platform", "ios",
      "--api_key_path", key_file, "--metadata_path", raw, "--screenshots_path", File.join(root, "screenshots"),
      "--skip_app_version_update", "true", "--skip_screenshots", "true", "--force", "true"
    ]
    options += ["--use_live_version", "true"] if live
    downloaded = system(
      { "BUNDLE_GEMFILE" => gemfile, "BUNDLE_FROZEN" => "true", "FASTLANE_SKIP_UPDATE_CHECK" => "1" },
      "bundle", "exec", "fastlane", "deliver", "download_metadata", *options,
      chdir: root, out: File::NULL, err: File::NULL
    )
    FileUtils.rm_rf(File.join(raw, "review_information"))
    raise VerificationError, "Fastlane download_metadata failed" unless downloaded

    files = public_files(app_info, version)
    export_public(raw, File.join(File.dirname(root), "public", scope, number), files)
    files
  end

  def self.editable_app(version)
    raise VerificationError, "Invalid requested version" unless VERSION.match?(version)
    raise VerificationError, "Fastlane version mismatch" unless Gem.loaded_specs.fetch("fastlane").version.to_s == "2.231.1"
    key = {
      key_id: ENV.fetch("APP_STORE_CONNECT_API_KEY_ID"),
      issuer_id: ENV.fetch("APP_STORE_CONNECT_ISSUER_ID"),
      key: ENV.fetch("APP_STORE_CONNECT_API_KEY_CONTENT"),
      is_key_content_base64: true
    }
    raise VerificationError, "ASC credentials missing" if key.values_at(:key_id, :issuer_id, :key).any?(&:empty?)
    Spaceship::ConnectAPI.token = Spaceship::ConnectAPI::Token.create(**key)
    app = Spaceship::ConnectAPI::App.find(BUNDLE_ID)
    raise VerificationError, "FESTICORE app mismatch" unless app&.id == APP_ID && app.bundle_id == BUNDLE_ID
    platform = Spaceship::ConnectAPI::Platform::IOS
    editable = app.get_edit_app_store_version(platform: platform)
    latest = app.get_latest_app_store_version(platform: platform)
    raise VerificationError, "ASC editable version mismatch" unless editable&.version_string == version && latest&.id == editable.id

    [app, editable, key]
  end

  def self.run(version, directory)
    directory = File.realpath(directory)
    gemfile = File.realpath("Gemfile")
    app, editable, key = editable_app(version)
    platform = Spaceship::ConnectAPI::Platform::IOS
    live = app.get_live_app_store_version(platform: platform)
    edit_info = app.fetch_edit_app_info
    live_info = app.fetch_live_app_info if live
    raise VerificationError, "ASC app info missing" unless edit_info && (!live || live_info)
    raise VerificationError, "ASC live and editable versions ambiguous" if live && live.version_string == version

    edit_files = Dir.mktmpdir("raw-", directory) do |temp|
      key_file = File.join(temp, "key.json")
      File.open(key_file, "wx", 0o600) { |file| file.write(JSON.generate(key)) }
      files = download(edit_info, editable, live: false, root: temp, key_file: key_file, gemfile: gemfile)
      download(live_info, live, live: true, root: temp, key_file: key_file, gemfile: gemfile) if live
      files
    end
    state = {
      app_id: APP_ID, bundle_id: BUNDLE_ID, editable_version: version, editable_state: editable.app_version_state,
      live_version: live&.version_string, live_state: live&.app_version_state,
      edit_readiness: edit_readiness(editable, edit_files)
    }
    File.write(File.join(directory, "public", "versions.json"), JSON.generate(state) + "\n")
    puts "ASC 공개 메타데이터 및 심사 준비 상태 조회 완료"
  end
end

if $PROGRAM_NAME == __FILE__
  require "spaceship"
  begin
    ReleaseMetadata.run(*ARGV)
  rescue ReleaseMetadata::VerificationError => error
    warn error.message
    exit 1
  rescue StandardError => error
    warn "ASC 메타데이터 다운로드 또는 검증에 실패했습니다 (#{error.class})."
    exit 1
  end
end
