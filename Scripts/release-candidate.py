#!/usr/bin/env python3
"""Validate source, generated release notes and the CI record for an iOS release."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
from urllib.request import HTTPRedirectHandler, build_opener

VERSION = r"(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)"
SHA = r"[0-9a-f]{40}"
NUMBER = r"[1-9][0-9]*"
WORKFLOW = ".github/workflows/ios-deploy.yml"
POLICY_URL = "https://festicore.up.railway.app/api/v1/legal/privacy"
POLICY_MAX_BYTES = 512 * 1024
RELEASE_NOTES_SCRIPT = "fastlane/release_notes.rb"
SWIFT_VERSION = Path(
    "Plugins/ProjectTemplatePlugin/ProjectDescriptionHelpers/"
    "Project+Templete/Project+Environment.swift"
)


def require(condition, message):
    if not condition:
        raise ValueError(message)


def git(*args):
    return subprocess.check_output(["git", *args], text=True).strip()


def route(event, ref, target):
    """운영 배포는 develop → release PR 머지로 생긴 고정 release 브랜치 push에서만 시작한다."""
    require(ref.startswith("refs/heads/"), "배포에는 브랜치 ref가 필요합니다.")
    if ref == "refs/heads/release":
        if event == "push":
            return "release"
        if event == "workflow_dispatch" and target == "submit_review":
            return "submit"
    elif ref.startswith("refs/heads/release/"):
        raise ValueError("release/X.Y.Z 브랜치 배포는 더 쓰지 않습니다. develop → release PR을 머지하세요.")
    elif event == "push" and ref == "refs/heads/develop":
        return "stage"
    elif event == "workflow_dispatch" and target in {"stage", "prod"}:
        return {"stage": "stage", "prod": "prod-manual"}[target]
    raise ValueError("이 이벤트와 ref에서 요청한 배포를 실행할 수 없습니다.")


def version_in_source():
    versions = re.findall(r'appVersion = "([0-9.]+)"', SWIFT_VERSION.read_text())
    require(len(versions) == 1 and re.fullmatch(VERSION, versions[0]), "appVersion을 확인하세요.")
    return versions[0]


def version_key(version):
    return tuple(int(part) for part in version.split("."))


def previous_release(version, commit):
    """원격의 가장 큰 이전 숫자 버전 태그를 비교 기준으로 쓴다. 없으면 최초 릴리스다."""
    tags = {}
    for line in git("ls-remote", "--tags", "--refs", "origin").splitlines():
        sha, _, ref = line.partition("\t")
        name = ref.removeprefix("refs/tags/")
        if re.fullmatch(SHA, sha) and re.fullmatch(VERSION, name) and version_key(name) < version_key(version):
            tags[name] = sha
    if not tags:
        return None
    base = max(tags, key=version_key)
    previous = git("rev-parse", "--verify", "--end-of-options", f"{tags[base]}^{{commit}}")
    require(previous != commit, "릴리스 비교 기준이 후보와 같습니다.")
    git("merge-base", "--is-ancestor", previous, commit)
    return base


def generated_notes(version):
    """fastlane/release_notes.yml의 App Store 문구를 버전별로 하나 고른다."""
    output = subprocess.check_output(["ruby", RELEASE_NOTES_SCRIPT, version])
    return output.decode("utf-8").strip()


def read_notes(version, commit):
    initial = previous_release(version, commit) is None
    notes = generated_notes(version)
    require(
        notes and len(notes.encode()) <= 4000 and "<" not in notes
        and all(character == "\n" or character.isprintable() for character in notes),
        "릴리스 노트에 빈 내용, 지원하지 않는 문자 또는 4000바이트 초과가 있습니다.",
    )
    return initial, notes


def digest(notes):
    return hashlib.sha256(notes.encode()).hexdigest()


def receipt(env, version, build, notes, run_id):
    require(re.fullmatch(NUMBER, run_id), "잘못된 업로드 실행 ID입니다.")
    require(re.fullmatch(NUMBER, build), "잘못된 빌드 번호입니다.")
    return {
        "run_id": int(run_id),
        "run_attempt": 1,
        "sha": env["GITHUB_SHA"],
        "ref": env["GITHUB_REF"],
        "version": version,
        "build_number": build,
        "environment": "production",
        "notes_sha256": digest(notes),
    }


def verify_origin(run, expected, repository):
    checks = {
        "id": expected["run_id"],
        "run_attempt": 1,
        "event": "push",
        "path": WORKFLOW,
        "head_branch": expected["ref"].removeprefix("refs/heads/"),
        "head_sha": expected["sha"],
        "status": "completed",
        "conclusion": "success",
    }
    require(
        all(run.get(key) == value for key, value in checks.items())
        and (run.get("head_repository") or {}).get("full_name") == repository,
        "성공한 원본 release 업로드 실행을 확인할 수 없습니다.",
    )


def verify_receipt(actual, expected):
    ipa_hash = actual.get("ipa_sha256", "")
    require(
        re.fullmatch(r"[0-9a-f]{64}", ipa_hash) and actual == dict(expected, ipa_sha256=ipa_hash),
        "업로드 확인 기록의 버전·빌드·ref·SHA·노트가 일치하지 않습니다.",
    )


def release_source(env, selected):
    """앱 버전은 브랜치 이름이 아니라 앱 설정(appVersion · Prod · Stage xcconfig)에서 읽는다."""
    version = version_in_source()
    commit = git("rev-parse", "HEAD")
    pin = env["GITHUB_SHA"]
    require(re.fullmatch(SHA, pin) and pin == commit, "실행 SHA와 checkout이 다릅니다.")
    for name in ("Prod", "Stage"):
        configured = re.findall(
            r"^FESTICORE_VERSION\s*=\s*([^\s]+)\s*$", Path(f"Config/{name}.xcconfig").read_text(), re.M,
        )
        require(configured == [version], f"{name} 설정의 버전이 appVersion과 일치하지 않습니다.")
    require(env["GITHUB_RUN_ATTEMPT"] == "1", "릴리스 재실행은 자동 업로드/심사를 수행할 수 없습니다.")
    if selected == "submit":
        require(env.get("EXPECTED_SHA") == pin, "제출 대상 SHA가 release 브랜치와 다릅니다.")
        require(env.get("EXPECTED_VERSION") == version, "제출 대상 버전이 release 브랜치와 다릅니다.")
    initial, notes = read_notes(version, commit)
    return version, initial, notes


class NoPolicyRedirect(HTTPRedirectHandler):
    def redirect_request(self, request, response, code, message, headers, new_url):
        return None


def verify_public_policy(approved_digest):
    require(re.fullmatch(r"[0-9a-f]{64}", approved_digest), "검증된 공개 정책 해시가 필요합니다.")
    with build_opener(NoPolicyRedirect).open(POLICY_URL, timeout=10) as response:
        require(response.status == 200, "공개 개인정보처리방침 조회에 실패했습니다.")
        body = response.read(POLICY_MAX_BYTES + 1)
    require(0 < len(body) <= POLICY_MAX_BYTES, "공개 개인정보처리방침 응답 크기를 확인하세요.")
    require(hashlib.sha256(body).hexdigest() == approved_digest, "게시된 개인정보처리방침이 승인본과 다릅니다.")


def preflight_auto(env, selected, version, notes, directory):
    require(selected == "release" and env["GITHUB_EVENT_NAME"] == "push", "자동 심사는 release push 전용입니다.")
    require(env["GITHUB_RUN_ATTEMPT"] == "1", "자동 심사는 최초 실행에서만 허용됩니다.")
    require(env.get("APP_REVIEW_APPROVED_SHA") == env["GITHUB_SHA"], "App Privacy와 심사가 확인된 후보 SHA가 필요합니다.")
    expected = receipt(env, version, env["BUILD_NUMBER"], notes, env["GITHUB_RUN_ID"])
    actual = json.loads((directory / "receipt.json").read_text())
    verify_receipt(actual, expected)
    require((directory / "notes.txt").read_bytes() == notes.encode(), "업로드와 심사의 노트가 다릅니다.")
    require((directory / "ipa.sha256").read_text().strip() == actual["ipa_sha256"], "업로드 IPA 해시가 다릅니다.")
    verify_public_policy(env.get("APP_REVIEW_POLICY_SHA256", ""))
    verify_remote_head(env)


def verify_remote_head(env):
    ref = env["GITHUB_REF"]
    require(git("ls-remote", "--exit-code", "origin", ref) == f"{env['GITHUB_SHA']}\t{ref}",
            "현재 release 브랜치가 승인된 후보 SHA와 다릅니다.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=("prepare", "record", "verify", "preflight-auto"))
    arguments = parser.parse_args()
    env = os.environ
    try:
        selected = route(env["GITHUB_EVENT_NAME"], env["GITHUB_REF"], env.get("TARGET", ""))
        if selected in {"stage", "prod-manual"}:
            require(arguments.command == "prepare", "이 경로에는 릴리스 기록이 없습니다.")
            output = {"route": selected, "version": version_in_source()}
        else:
            version, initial, notes = release_source(env, selected)
            output = {"route": selected, "version": version, "initial": str(initial).lower(), "notes": notes}
            directory = Path(env["RELEASE_DIRECTORY"])
            if arguments.command == "prepare":
                directory.mkdir(mode=0o700)
                (directory / "notes.txt").write_text(notes, encoding="utf-8")
                if selected == "submit":
                    receipt(env, version, env.get("BUILD_NUMBER", ""), notes, env.get("ORIGIN_RUN_ID", ""))
            elif arguments.command == "record":
                require(selected == "release", "release push만 업로드 기록을 생성할 수 있습니다.")
                candidate = receipt(env, version, env["BUILD_NUMBER"], notes, env["GITHUB_RUN_ID"])
                ipa_hash = (directory / "ipa.sha256").read_text().strip()
                require(re.fullmatch(r"[0-9a-f]{64}", ipa_hash), "검증된 IPA 해시가 필요합니다.")
                (directory / "receipt.json").write_text(json.dumps(dict(candidate, ipa_sha256=ipa_hash)) + "\n")
            elif arguments.command == "preflight-auto":
                preflight_auto(env, selected, version, notes, directory)
            else:
                require(selected == "submit", "수동 심사 경로만 업로드 기록을 검증할 수 있습니다.")
                candidate = receipt(env, version, env["BUILD_NUMBER"], notes, env["ORIGIN_RUN_ID"])
                verify_origin(json.loads((directory / "origin.json").read_text()), candidate, env["GITHUB_REPOSITORY"])
                verify_receipt(json.loads((directory / "receipt.json").read_text()), candidate)
        if arguments.command == "prepare":
            with open(env["GITHUB_OUTPUT"], "a") as file:
                for key, value in output.items():
                    if "\n" in value:
                        file.write(f"{key}<<FESTICORE_OUTPUT\n{value}\nFESTICORE_OUTPUT\n")
                    else:
                        file.write(f"{key}={value}\n")
    except (ValueError, TypeError, OSError, KeyError, subprocess.SubprocessError) as error:
        raise SystemExit(f"릴리스 검증 실패: {error}") from None


if __name__ == "__main__":
    main()
