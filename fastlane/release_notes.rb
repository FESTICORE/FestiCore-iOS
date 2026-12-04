# frozen_string_literal: true

require "digest"
require "yaml"

# fastlane/release_notes.yml에서 App Store·TestFlight 문구를 고른다(Attendance_iOS와 같은 규칙).
module ReleaseNotes
  CONFIG_PATH = File.expand_path("release_notes.yml", __dir__)
  APP_STORE_LOCALE = "ko"

  module_function

  def config(path = CONFIG_PATH)
    YAML.safe_load(File.read(path, encoding: "UTF-8"))
  end

  # 버전과 로케일의 해시로 고르므로 같은 버전은 재배포·재제출해도 같은 문구를 쓴다.
  def app_store(version, path = CONFIG_PATH)
    candidates = Array(config(path).fetch("app_store").fetch(APP_STORE_LOCALE))
    raise "App Store 릴리스 노트 문구가 비어 있습니다." if candidates.empty?

    index = Digest::SHA256.hexdigest("#{version}:#{APP_STORE_LOCALE}").to_i(16) % candidates.length
    candidates.fetch(index).gsub("%{version}", version).strip
  end

  # 위에서부터 먼저 걸리는 카테고리를 쓰므로 release_notes.yml의 순서가 곧 우선순위다.
  def matching_category(categories, subject)
    haystack = subject.to_s.downcase
    matched = categories.find do |category|
      Array(category["keywords"]).any? { |keyword| haystack.include?(keyword.to_s.downcase) }
    end
    matched || categories.find { |category| category["id"] == "default" } || categories.last
  end

  # "fix: 배포 오류 수정 (#96)" -> "배포 오류 수정"
  def humanized_subject(subject)
    subject.to_s.strip
      .sub(/\A(feat|fix|chore|refactor|docs|test|ci|build|perf|style)(\([^)]*\))?!?:\s*/i, "")
      .sub(/\s*\(#\d+\)\z/, "")
      .strip
  end

  # 빌드번호는 YYMMDDHHMM이라 항상 증가한다. 개수로 나눈 나머지로 카테고리 안에서 문구를 돌린다.
  def testflight(build_number, subject, prefix: "", path: CONFIG_PATH)
    categories = Array(config(path)["categories"])
    notes = Array(matching_category(categories, subject)&.fetch("notes", nil))
    lines = []
    lines << notes[build_number.to_i % notes.size] unless notes.empty?
    cleaned = humanized_subject(subject)
    unless cleaned.empty?
      lines << "" unless lines.empty?
      lines << "이번 변경: #{cleaned}"
    end
    lines << "빌드 #{build_number}"
    lines[0] = "#{prefix}#{lines[0]}"
    lines.join("\n")
  end
end

# release-candidate.py가 release 경로의 App Store 문구를 만들 때 쓴다.
if $PROGRAM_NAME == __FILE__
  abort("사용법: ruby fastlane/release_notes.rb <버전>") unless ARGV.length == 1
  $stdout.write(ReleaseNotes.app_store(ARGV.fetch(0)))
end
