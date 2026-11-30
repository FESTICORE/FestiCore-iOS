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
            ("push", "develop", ""): ("stage", ""),
            ("push", "release/1.0.0", ""): ("release", "1.0.0"),
            ("workflow_dispatch", "feature/check", "stage"): ("stage", ""),
            ("workflow_dispatch", "develop", "prod"): ("prod-manual", ""),
            ("workflow_dispatch", "release/1.0.0", "submit_review"): ("submit", "1.0.0"),
        }
        for (event, branch, target), result in branches.items():
            with self.subTest(event=event, branch=branch, target=target):
                self.assertEqual(release.route(event, f"refs/heads/{branch}", target), result)

    def test_prod_never_routes_from_a_pr_or_noncanonical_release(self):
        invalid = [
            ("pull_request", "refs/heads/release/1.0.0", "submit_review"),
            ("push", "refs/heads/feature/check", ""),
            ("push", "refs/heads/release/01.0.0", ""),
            ("push", "refs/heads/release/1.0.0/extra", ""),
            ("push", "refs/heads/release/1.0.$(id)", ""),
            ("workflow_dispatch", "refs/heads/release/1.0.0", "prod"),
            ("workflow_dispatch", "refs/heads/develop", "submit_review"),
            ("workflow_dispatch", "refs/tags/1.0.0", "prod"),
            ("workflow_dispatch", "refs/heads/develop", "download_metadata"),
        ]
        for event, ref, target in invalid:
            with self.subTest(event=event, ref=ref, target=target), self.assertRaises(ValueError):
                release.route(event, ref, target)

    def test_initial_and_previous_notes_require_an_explicit_ancestor(self):
        head = "a" * 40
        previous = "b" * 40
        with patch.object(Path, "read_text", return_value="base: initial\n\n축제 일정 탐색\n"):
            self.assertEqual(release.read_notes("1.0.0", head), (True, "축제 일정 탐색"))

        with (
            patch.object(Path, "read_text", return_value="base: v1.0.0\n\n일정 개선"),
            patch.object(release, "git", side_effect=[previous, ""]) as git,
        ):
            self.assertEqual(release.read_notes("1.0.1", head), (False, "일정 개선"))
            self.assertEqual(git.call_args_list[0].args[-1], "refs/tags/v1.0.0^{commit}")
            git.assert_called_with("merge-base", "--is-ancestor", previous, head)

        for invalid in ["", "축제 일정 탐색", "base: ../undefined tag\n\n일정", "base: initial\n\n<b>일정</b>"]:
            with (
                self.subTest(invalid=invalid),
                patch.object(Path, "read_text", return_value=invalid),
                self.assertRaises(ValueError),
            ):
                release.read_notes("1.0.0", head)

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
            self.assertEqual(release.release_source(env, "submit", "1.0.0"), ("1.0.0", True, "축제 앱"))
            for field, value in {
                "GITHUB_SHA": "b" * 40, "EXPECTED_SHA": "b" * 40,
                "GITHUB_RUN_ATTEMPT": "2", "EXPECTED_VERSION": "2.0.0",
            }.items():
                with self.subTest(field=field), self.assertRaises(ValueError):
                    release.release_source(dict(env, **{field: value}), "submit", "1.0.0")

    def test_receipt_must_match_upload_evidence_and_pinned_candidate(self):
        env = {"GITHUB_SHA": "a" * 40, "GITHUB_REF": "refs/heads/release/1.0.0"}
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
        expected = {"run_id": 42, "sha": "a" * 40, "ref": "refs/heads/release/1.0.0"}
        repository = "FESTICORE/FestiCore-iOS"
        origin = {
            "id": 42, "run_attempt": 1, "head_sha": "a" * 40, "head_branch": "release/1.0.0",
            "event": "push", "path": release.WORKFLOW, "status": "completed", "conclusion": "success",
            "head_repository": {"full_name": repository},
        }
        release.verify_origin(origin, expected, repository)
        for field, value in {
            "id": 43, "run_attempt": 2, "head_branch": "develop", "event": "workflow_dispatch",
            "path": "other.yml", "conclusion": "cancelled", "head_repository": None,
        }.items():
            with self.subTest(field=field), self.assertRaises(ValueError):
                release.verify_origin(dict(origin, **{field: value}), expected, repository)

    def test_automatic_review_requires_same_upload_and_approval(self):
        sha = "a" * 40
        notes = "축제 탐색과 시간표"
        env = {
            "GITHUB_EVENT_NAME": "push", "GITHUB_RUN_ATTEMPT": "1", "GITHUB_SHA": sha,
            "GITHUB_REF": "refs/heads/release/1.0.0", "GITHUB_RUN_ID": "42", "BUILD_NUMBER": "123",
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
