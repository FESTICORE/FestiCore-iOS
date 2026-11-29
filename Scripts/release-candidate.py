#!/usr/bin/env python3
"""Validate source, version notes and the CI record for an iOS release."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess

VERSION = r"(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)"
SHA = r"[0-9a-f]{40}"
NUMBER = r"[1-9][0-9]*"
WORKFLOW = ".github/workflows/ios-deploy.yml"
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
    require(ref.startswith("refs/heads/"), "배포에는 브랜치 ref가 필요합니다.")
    release = re.fullmatch(r"refs/heads/release/(" + VERSION + r")", ref)
    if ref.startswith("refs/heads/release/"):
        require(release, "release/MAJOR.MINOR.PATCH 형식이 필요합니다.")
        if event == "push":
            return "release", release[1]
        if event == "workflow_dispatch" and target == "submit_review":
            return "submit", release[1]
    elif event == "push" and ref == "refs/heads/develop":
        return "stage", ""
    elif event == "workflow_dispatch" and target in {"stage", "prod"}:
        return {"stage": "stage", "prod": "prod-manual"}[target], ""
    raise ValueError("이 이벤트와 ref에서 요청한 배포를 실행할 수 없습니다.")


def version_in_source():
    versions = re.findall(r'appVersion = "([0-9.]+)"', SWIFT_VERSION.read_text())
    require(len(versions) == 1 and re.fullmatch(VERSION, versions[0]), "appVersion을 확인하세요.")
    return versions[0]


def read_notes(version, commit):
    contents = Path(f"docs/release/notes/{version}.md").read_text(encoding="utf-8")
    header, separator, notes = contents.partition("\n\n")
    require(separator and header.startswith("base: "), "릴리스 노트 비교 기준이 필요합니다.")
    base = header.removeprefix("base: ")
    if base != "initial":
        if re.fullmatch(SHA, base):
            reference = base
        else:
            require(re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9._/-]*", base), "잘못된 비교 태그입니다.")
            reference = f"refs/tags/{base}"
        previous = git("rev-parse", "--verify", "--end-of-options", f"{reference}^{{commit}}")
        require(previous != commit, "릴리스 비교 기준이 후보와 같습니다.")
        git("merge-base", "--is-ancestor", previous, commit)

    notes = notes.strip()
    require(
        notes and len(notes.encode()) <= 4000 and "<" not in notes
        and all(character == "\n" or character.isprintable() for character in notes),
        "릴리스 노트에 빈 내용, 지원하지 않는 문자 또는 4000바이트 초과가 있습니다.",
    )
    return base == "initial", notes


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


def release_source(env, selected, branch_version):
    version = version_in_source()
    commit = git("rev-parse", "HEAD")
    pin = env["GITHUB_SHA"]
    require(re.fullmatch(SHA, pin) and pin == commit, "실행 SHA와 checkout이 다릅니다.")
    require(branch_version == version, "브랜치 버전과 appVersion이 다릅니다.")
    prod = re.findall(
        r"^FESTICORE_VERSION\s*=\s*([^\s]+)\s*$", Path("Config/Prod.xcconfig").read_text(), re.M,
    )
    require(prod == [version], "Prod 설정의 버전이 일치하지 않습니다.")
    require(env["GITHUB_RUN_ATTEMPT"] == "1", "릴리스 재실행은 자동 업로드/심사를 수행할 수 없습니다.")
    if selected == "submit":
        require(env.get("EXPECTED_SHA") == pin, "제출 대상 SHA가 release 브랜치와 다릅니다.")
        require(env.get("EXPECTED_VERSION") == version, "제출 대상 버전이 release 브랜치와 다릅니다.")
    initial, notes = read_notes(version, commit)
    return version, initial, notes


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=("prepare", "record", "verify"))
    arguments = parser.parse_args()
    env = os.environ
    try:
        selected, branch_version = route(env["GITHUB_EVENT_NAME"], env["GITHUB_REF"], env.get("TARGET", ""))
        if selected in {"stage", "prod-manual"}:
            require(arguments.command == "prepare", "이 경로에는 릴리스 기록이 없습니다.")
            output = {"route": selected, "version": version_in_source()}
        else:
            version, initial, notes = release_source(env, selected, branch_version)
            output = {"route": selected, "version": version, "initial": str(initial).lower()}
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
            else:
                require(selected == "submit", "수동 심사 경로만 업로드 기록을 검증할 수 있습니다.")
                candidate = receipt(env, version, env["BUILD_NUMBER"], notes, env["ORIGIN_RUN_ID"])
                verify_origin(json.loads((directory / "origin.json").read_text()), candidate, env["GITHUB_REPOSITORY"])
                verify_receipt(json.loads((directory / "receipt.json").read_text()), candidate)
        if arguments.command == "prepare":
            with open(env["GITHUB_OUTPUT"], "a") as file:
                for key, value in output.items():
                    file.write(f"{key}={value}\n")
    except (ValueError, TypeError, OSError, KeyError, subprocess.SubprocessError) as error:
        raise SystemExit(f"릴리스 검증 실패: {error}") from None


if __name__ == "__main__":
    main()
