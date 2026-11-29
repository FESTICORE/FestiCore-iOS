# frozen_string_literal: true

require_relative "download_release_metadata"

module KoreanSupportURL
  URL = "https://festicore.up.railway.app/api/v1/legal/terms"
  VERSION = "1.0.0"
  LOCALE = "ko"
  EDITABLE_STATE = "PREPARE_FOR_SUBMISSION"
  VerificationError = ReleaseMetadata::VerificationError

  def self.korean_localization(version)
    raise VerificationError, "ASC version no longer prepared for submission" unless
      version&.version_string == VERSION && version.app_version_state == EDITABLE_STATE

    localizations = version.get_app_store_version_localizations
    raise VerificationError, "Expected exactly one Korean version localization" unless localizations.map(&:locale) == [LOCALE]

    localizations.first
  end

  def self.apply(editable)
    current = korean_localization(editable)
    disposition = "already_matched"
    if current.support_url != URL
      raise VerificationError, "Different ASC support URL already exists" unless current.support_url.to_s.strip.empty?

      begin
        current.update(attributes: { supportUrl: URL })
      rescue StandardError
        raise VerificationError, "ASC update outcome unknown. Use a read-only query before any retry."
      end
      disposition = "updated"
    end

    begin
      verified = yield
      locale = korean_localization(verified)
      return disposition if verified.id == editable.id && locale.id == current.id && locale.support_url == URL
    rescue StandardError
      raise VerificationError, "ASC support URL readback failed. Use a read-only query before any retry."
    end
    raise VerificationError, "ASC support URL readback mismatch. Use a read-only query before any retry."
  end

  def self.run(version, directory)
    raise VerificationError, "Unsupported ASC version" unless version == VERSION
    directory = File.realpath(directory)
    sha = ENV.fetch("GITHUB_SHA")
    run_id = ENV.fetch("GITHUB_RUN_ID")
    raise VerificationError, "Missing workflow provenance" unless /\A[0-9a-f]{40}\z/.match?(sha) && /\A[1-9][0-9]*\z/.match?(run_id)
    raise VerificationError, "Committed Korean support URL differs from authorization" unless
      File.read(File.join(__dir__, "metadata", LOCALE, "support_url.txt")) == "#{URL}\n"

    app, editable = ReleaseMetadata.editable_app(version)
    platform = Spaceship::ConnectAPI::Platform::IOS
    disposition = apply(editable) { app.get_edit_app_store_version(platform: platform) }
    receipt = {
      app_id: ReleaseMetadata::APP_ID, bundle_id: ReleaseMetadata::BUNDLE_ID,
      version: VERSION, locale: LOCALE, state: EDITABLE_STATE, support_url: URL,
      disposition: disposition, sha: sha, run_id: run_id
    }
    File.write(File.join(directory, "receipt.json"), JSON.generate(receipt) + "\n")
    puts "ASC 한국어 지원 URL 재조회 완료 (#{disposition})"
  end
end

if $PROGRAM_NAME == __FILE__
  require "spaceship"
  begin
    KoreanSupportURL.run(*ARGV)
  rescue KoreanSupportURL::VerificationError => error
    warn error.message
    exit 1
  rescue StandardError => error
    warn "ASC 지원 URL 확인에 실패했습니다 (#{error.class}). 읽기 전용 경로로 먼저 조회하세요."
    exit 1
  end
end
