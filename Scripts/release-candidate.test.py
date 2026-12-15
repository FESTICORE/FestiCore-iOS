#!/usr/bin/env python3
"""Exercise release routing and receipts without Apple or GitHub credentials."""

import importlib.util
from io import BytesIO
import json
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import MagicMock, patch

spec = importlib.util.spec_from_file_location("release_candidate", Path(__file__).with_name("release-candidate.py"))
release = importlib.util.module_from_spec(spec)
spec.loader.exec_module(release)


class ReleaseCandidateTests(unittest.TestCase):
    def test_push_and_dispatch_routes(self):
        branches = {
            ("push", "develop", ""): "stage",
            ("push", "release", ""): "release",
            ("workflow_dispatch", "feature/check", "stage"): "stage",
            ("workflow_dispatch", "develop", "prod"): "prod-manual",
            ("workflow_dispatch", "release", "submit_review"): "submit",
        }
        for (event, branch, target), result in branches.items():
            with self.subTest(event=event, branch=branch, target=target):
                self.assertEqual(release.route(event, f"refs/heads/{branch}", target), result)

    def test_prod_never_routes_from_a_pr_or_noncanonical_release(self):
        invalid = [
            ("pull_request", "refs/heads/release", "submit_review"),
            ("push", "refs/heads/feature/check", ""),
            ("push", "refs/heads/release/1.0.0", ""),
            ("push", "refs/heads/release-1.0.0", ""),
            ("push", "refs/heads/feature/release", ""),
            ("workflow_dispatch", "refs/heads/release/1.0.0", "submit_review"),
            ("workflow_dispatch", "refs/heads/release", "prod"),
            ("workflow_dispatch", "refs/heads/release", "download_metadata"),
            ("push", "refs/tags/1.0.0", ""),
            ("workflow_dispatch", "refs/heads/develop", "submit_review"),
            ("workflow_dispatch", "refs/tags/1.0.0", "prod"),
            ("workflow_dispatch", "refs/heads/develop", "download_metadata"),
        ]
        for event, ref, target in invalid:
            with self.subTest(event=event, ref=ref, target=target), self.assertRaises(ValueError):
                release.route(event, ref, target)

    def test_largest_previous_numeric_remote_tag_must_be_an_ancestor(self):
        head = "a" * 40
        previous = "b" * 40
        remote = "\n".join([
            f"{'1' * 40}\trefs/tags/0.9.0", f"{previous}\trefs/tags/1.0.0", f"{'2' * 40}\trefs/tags/1.0.1",
            f"{'3' * 40}\trefs/tags/2.0.0", f"{'4' * 40}\trefs/tags/v1.0.0", f"{'5' * 40}\trefs/tags/1.0.0-rc",
        ])
        with patch.object(release, "git", side_effect=[remote, previous, ""]) as git:
            self.assertEqual(release.previous_release("1.0.1", head), "1.0.0")
            git.assert_any_call("ls-remote", "--tags", "--refs", "origin")
            git.assert_any_call("rev-parse", "--verify", "--end-of-options", f"{previous}^{{commit}}")
            git.assert_called_with("merge-base", "--is-ancestor", previous, head)

        for remote in ["", f"{'2' * 40}\trefs/tags/1.0.1\n{'3' * 40}\trefs/tags/1.1.0\n{'4' * 40}\trefs/tags/v0.9.0"]:
            with self.subTest(remote=remote), patch.object(release, "git", return_value=remote) as git:
                self.assertIsNone(release.previous_release("1.0.1", head))
                git.assert_called_once_with("ls-remote", "--tags", "--refs", "origin")

        with patch.object(release, "git", side_effect=[f"{head}\trefs/tags/1.0.0", head]), self.assertRaises(ValueError):
            release.previous_release("1.0.1", head)

    def test_notes_are_generated_and_initial_follows_previous_tag(self):
        head = "a" * 40
        with patch.object(release, "generated_notes", return_value="[v 1.0.1]\n[개선 사항]\n- 개선"):
            with patch.object(release, "previous_release", return_value=None):
                self.assertEqual(release.read_notes("1.0.0", head), (True, "[v 1.0.1]\n[개선 사항]\n- 개선"))
            with patch.object(release, "previous_release", return_value="1.0.0"):
                self.assertEqual(release.read_notes("1.0.1", head), (False, "[v 1.0.1]\n[개선 사항]\n- 개선"))

        for invalid in ["", "<b>일정</b>", "가" * 1400, "탭\t문자"]:
            with (
                self.subTest(invalid=invalid),
                patch.object(release, "previous_release", return_value=None),
                patch.object(release, "generated_notes", return_value=invalid),
                self.assertRaises(ValueError),
            ):
                release.read_notes("1.0.0", head)

    def test_generated_app_store_notes_are_stable_per_version(self):
        notes = release.generated_notes("1.0.1")
        self.assertEqual(notes, release.generated_notes("1.0.1"))
        self.assertTrue(notes.startswith("[v 1.0.1]\n[개선 사항]\n- "))
        self.assertNotIn("%{version}", notes)
        self.assertEqual(notes, notes.strip())
        self.assertGreater(len({release.generated_notes(f"1.1.{index}") for index in range(20)}), 1)

    def test_prepare_writes_generated_notes_and_multiline_output(self):
        notes = "[v 1.0.1]\n[개선 사항]\n- 개선"
        with TemporaryDirectory() as root:
            env = {
                "GITHUB_EVENT_NAME": "push", "GITHUB_REF": "refs/heads/release",
                "RELEASE_DIRECTORY": f"{root}/release", "GITHUB_OUTPUT": f"{root}/output",
            }
            with (
                patch.dict(release.os.environ, env, clear=True),
                patch("sys.argv", ["release-candidate.py", "prepare"]),
                patch.object(release, "release_source", return_value=("1.0.1", False, notes)),
            ):
                release.main()
            self.assertEqual(Path(root, "release", "notes.txt").read_text(encoding="utf-8"), notes)
            self.assertEqual(
                Path(root, "output").read_text(encoding="utf-8"),
                f"route=release\nversion=1.0.1\ninitial=false\nnotes<<FESTICORE_OUTPUT\n{notes}\nFESTICORE_OUTPUT\n",
            )

    def test_submit_requires_current_sha_version_and_first_attempt(self):
        head = "a" * 40
        env = {
            "GITHUB_SHA": head, "GITHUB_RUN_ATTEMPT": "1",
            "EXPECTED_SHA": head, "EXPECTED_VERSION": "1.0.0",
        }
        with (
            patch.object(release, "git", return_value=head),
            patch.object(release, "version_in_source", return_value="1.0.0"),
            patch.object(Path, "read_text", return_value="FESTICORE_VERSION = 1.0.0\n"),
            patch.object(release, "read_notes", return_value=(True, "축제 앱")),
        ):
            self.assertEqual(release.release_source(env, "submit"), ("1.0.0", True, "축제 앱"))
            for field, value in {
                "GITHUB_SHA": "b" * 40, "EXPECTED_SHA": "b" * 40,
                "GITHUB_RUN_ATTEMPT": "2", "EXPECTED_VERSION": "2.0.0",
            }.items():
                with self.subTest(field=field), self.assertRaises(ValueError):
                    release.release_source(dict(env, **{field: value}), "submit")

    def test_release_version_comes_from_app_settings(self):
        head = "a" * 40
        env = {"GITHUB_SHA": head, "GITHUB_RUN_ATTEMPT": "1"}
        configs = {"Prod": "1.0.1", "Stage": "1.0.1"}

        def read_text(path, *args, **kwargs):
            return f"// 설정\nFESTICORE_VERSION = {configs[path.stem]}\n"

        with (
            patch.object(release, "git", return_value=head),
            patch.object(release, "version_in_source", return_value="1.0.1"),
            patch.object(Path, "read_text", read_text),
            patch.object(release, "read_notes", return_value=(False, "축제 앱")) as notes,
        ):
            self.assertEqual(release.release_source(env, "release"), ("1.0.1", False, "축제 앱"))
            notes.assert_called_once_with("1.0.1", head)
            for name in configs:
                with self.subTest(config=name), self.assertRaises(ValueError):
                    configs[name] = "1.0.2"
                    try:
                        release.release_source(env, "release")
                    finally:
                        configs[name] = "1.0.1"

    def test_prepare_on_release_push_reads_version_from_settings(self):
        notes = "[v 1.0.1]\n[개선 사항]\n- 개선"
        with TemporaryDirectory() as root:
            env = {
                "GITHUB_EVENT_NAME": "push", "GITHUB_REF": "refs/heads/release", "GITHUB_SHA": "a" * 40,
                "GITHUB_RUN_ATTEMPT": "1", "RELEASE_DIRECTORY": f"{root}/release", "GITHUB_OUTPUT": f"{root}/output",
            }
            with (
                patch.dict(release.os.environ, env, clear=True),
                patch("sys.argv", ["release-candidate.py", "prepare"]),
                patch.object(release, "git", return_value="a" * 40),
                patch.object(release, "version_in_source", return_value="1.0.1"),
                patch.object(Path, "read_text", return_value="FESTICORE_VERSION = 1.0.1\n"),
                patch.object(release, "read_notes", return_value=(False, notes)),
            ):
                release.main()
            self.assertIn("route=release\nversion=1.0.1\ninitial=false\n", Path(root, "output").read_bytes().decode())

    def test_receipt_must_match_upload_evidence_and_pinned_candidate(self):
        env = {"GITHUB_SHA": "a" * 40, "GITHUB_REF": "refs/heads/release"}
        expected = release.receipt(env, "1.0.0", "123", "새로운 축제 앱", "42")
        actual = dict(expected, ipa_sha256="b" * 64)
        release.verify_receipt(actual, expected)
        for field, value in {
            "run_id": 211, "run_attempt": 2, "sha": "c" * 40, "ref": "refs/heads/develop", "version": "1.3.0",
            "build_number": "124", "notes_sha256": "f" * 64, "ipa_sha256": "not-a-digest", "environment": "stage",
        }.items():
            with self.subTest(field=field), self.assertRaises(ValueError):
                release.verify_receipt(dict(actual, **{field: value}), expected)
        with self.assertRaises(ValueError):
            release.receipt(env, "1.0.0", "latest", "내용", "42")
        with self.assertRaises(ValueError):
            release.receipt(env, "1.0.0", "123", "내용", "1; true")

    def test_origin_is_same_repository_first_successful_push(self):
        expected = {"run_id": 42, "sha": "a" * 40, "ref": "refs/heads/release"}
        repository = "FESTICORE/FestiCore-iOS"
        origin = {
            "id": 42, "run_attempt": 1, "head_sha": "a" * 40, "head_branch": "release",
            "event": "push", "path": release.WORKFLOW, "status": "completed", "conclusion": "success",
            "head_repository": {"full_name": repository},
        }
        release.verify_origin(origin, expected, repository)
        for field, value in {
            "id": 43, "run_attempt": 2, "head_branch": "release/1.0.0", "event": "workflow_dispatch",
            "path": "other.yml", "conclusion": "cancelled", "head_repository": None,
        }.items():
            with self.subTest(field=field), self.assertRaises(ValueError):
                release.verify_origin(dict(origin, **{field: value}), expected, repository)

    def test_automatic_review_requires_same_upload_and_approval(self):
        sha = "a" * 40
        notes = "축제 탐색과 시간표"
        env = {
            "GITHUB_EVENT_NAME": "push", "GITHUB_RUN_ATTEMPT": "1", "GITHUB_SHA": sha,
            "GITHUB_REF": "refs/heads/release", "GITHUB_RUN_ID": "42", "BUILD_NUMBER": "123",
            "APP_REVIEW_APPROVED_SHA": sha, "APP_REVIEW_POLICY_SHA256": "c" * 64,
        }
        expected = release.receipt(env, "1.0.0", "123", notes, "42")
        actual = dict(expected, ipa_sha256="b" * 64)
        with TemporaryDirectory() as root:
            directory = Path(root)
            (directory / "notes.txt").write_text(notes)
            (directory / "ipa.sha256").write_text(actual["ipa_sha256"] + "\n")
            (directory / "receipt.json").write_text(json.dumps(actual))
            with (
                patch.object(release, "verify_public_policy") as policy,
                patch.object(release, "git", return_value=f"{sha}\t{env['GITHUB_REF']}") as git,
            ):
                release.preflight_auto(env, "release", "1.0.0", notes, directory)
                policy.assert_called_once_with("c" * 64)
                git.assert_called_once_with("ls-remote", "--exit-code", "origin", env["GITHUB_REF"])
                policy.reset_mock()
                for route, updates in [
                    ("submit", {"GITHUB_EVENT_NAME": "workflow_dispatch"}), ("stage", {}), ("prod-manual", {}),
                    ("release", {"GITHUB_RUN_ATTEMPT": "2"}), ("release", {"APP_REVIEW_APPROVED_SHA": ""}),
                    ("release", {"BUILD_NUMBER": "124"}), ("release", {"GITHUB_RUN_ID": "43"}),
                ]:
                    with self.subTest(route=route, updates=updates), self.assertRaises(ValueError):
                        release.preflight_auto(env | updates, route, "1.0.0", notes, directory)
                for filename, value in [("notes.txt", "다른 노트"), ("ipa.sha256", "f" * 64)]:
                    path = directory / filename
                    original = path.read_text()
                    path.write_text(value)
                    with self.subTest(filename=filename), self.assertRaises(ValueError):
                        release.preflight_auto(env, "release", "1.0.0", notes, directory)
                    path.write_text(original)
                policy.assert_not_called()
                git.return_value = f"{'e' * 40}\t{env['GITHUB_REF']}"
                with self.assertRaises(ValueError):
                    release.preflight_auto(env, "release", "1.0.0", notes, directory)

    def test_public_policy_requires_approved_bounded_success_response_without_redirect(self):
        body = "공개 정책 본문"
        with patch.object(release, "build_opener") as opener:
            url = opener.return_value.open
            for status, content, digest in [
                (200, body.encode(), release.digest(body)), (302, body.encode(), release.digest(body)),
                (200, b"", release.digest("")), (200, b"a" * (release.POLICY_MAX_BYTES + 1), "a" * 64),
                (200, body.encode(), "a" * 64),
            ]:
                response = MagicMock()
                response.status = status
                response.read.side_effect = BytesIO(content).read
                url.return_value.__enter__.return_value = response
                if status == 200 and content == body.encode() and digest == release.digest(body):
                    release.verify_public_policy(digest)
                    opener.assert_called_once_with(release.NoPolicyRedirect)
                    url.assert_called_once_with(release.POLICY_URL, timeout=10)
                    response.read.assert_called_once_with(release.POLICY_MAX_BYTES + 1)
                else:
                    with self.subTest(status=status, size=len(content), digest=digest), self.assertRaises(ValueError):
                        release.verify_public_policy(digest)
        self.assertIsNone(release.NoPolicyRedirect().redirect_request(None, None, 302, "", {}, "https://example.com"))


if __name__ == "__main__":
    unittest.main()
