# frozen_string_literal: true

require "digest"
require "minitest/autorun"
require "open3"
require_relative "release_notes"

class ReleaseNotesTest < Minitest::Test
  def test_app_store_notes_fill_version_and_stay_stable_per_version
    templates = ReleaseNotes.config.fetch("app_store").fetch("ko")
    note = ReleaseNotes.app_store("1.0.1")

    assert_equal note, ReleaseNotes.app_store("1.0.1")
    index = Digest::SHA256.hexdigest("1.0.1:ko").to_i(16) % templates.length
    assert_equal templates.fetch(index).gsub("%{version}", "1.0.1").strip, note
    assert_match(/\A\[v 1\.0\.1\]\n\[개선 사항\]\n- /, note)
    refute_includes note, "%{version}"
    assert_equal ["ko"], ReleaseNotes.config.fetch("app_store").keys
    assert_operator (0...20).map { |patch| ReleaseNotes.app_store("1.1.#{patch}") }.uniq.length, :>, 1
  end

  def test_command_line_prints_only_the_app_store_note
    output, status = Open3.capture2("ruby", File.expand_path("release_notes.rb", __dir__), "1.0.1")
    assert status.success?
    assert_equal ReleaseNotes.app_store("1.0.1"), output.force_encoding("UTF-8")
    _, _, status = Open3.capture3("ruby", File.expand_path("release_notes.rb", __dir__))
    refute status.success?
  end

  def test_category_order_is_priority_and_falls_back_to_default
    categories = ReleaseNotes.config.fetch("categories")
    {
      "디자인 수정 #12" => "design",
      "feat: 깃발 차단 추가 (#682)" => "feature",
      "fix: 북마크 오류 해결 (#690)" => "fix",
      "PERF: 목록 최적화" => "performance",
      "chore: 의존성 정리" => "refactor",
      "릴리스 태그 자동화" => "default"
    }.each do |subject, id|
      assert_equal id, ReleaseNotes.matching_category(categories, subject)["id"], subject
    end
  end

  def test_testflight_note_rotates_by_build_and_shows_humanized_subject
    notes = ReleaseNotes.config.fetch("categories").find { |category| category["id"] == "fix" }.fetch("notes")
    subject = "fix: 북마크 오류 해결 (#690)"

    assert_equal "#{notes[2612041530 % notes.size]}\n\n이번 변경: 북마크 오류 해결\n빌드 2612041530",
                 ReleaseNotes.testflight("2612041530", subject)
    refute_equal ReleaseNotes.testflight("2612041530", subject), ReleaseNotes.testflight("2612041531", subject)
    assert ReleaseNotes.testflight("2612041530", subject, prefix: "[운영] ").start_with?("[운영] #{notes[2612041530 % notes.size]}\n")
    assert_equal "이번에도 조금씩 나아졌어요!\n빌드 2", ReleaseNotes.testflight("2", "")
  end
end
