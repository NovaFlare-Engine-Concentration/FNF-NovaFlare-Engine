#!/usr/bin/env python3
"""Freeze HMM's Git dependencies and verify the installed checkouts."""

import argparse
from concurrent.futures import ThreadPoolExecutor
import json
from pathlib import Path
import re
import subprocess


COMMIT = re.compile(r"[0-9a-f]{40}")


def run(*args, timeout=120):
    result = subprocess.run(
        args, capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=timeout
    )
    if result.returncode:
        message = result.stderr.strip() or result.stdout.strip()
        raise RuntimeError(f"{' '.join(args)} failed ({result.returncode}): {message}")
    return result.stdout.strip()


def resolve(dependency):
    ref = dependency.get("ref")
    if ref and COMMIT.fullmatch(ref):
        return ref

    remote_ref = f"refs/heads/{ref.removeprefix('refs/heads/')}" if ref else "HEAD"
    response = run("git", "ls-remote", "--exit-code", "--", dependency["url"], remote_ref)
    commits = [commit for commit, name in (line.split() for line in response.splitlines()) if name == remote_ref]
    if len(commits) != 1 or not COMMIT.fullmatch(commits[0]):
        raise RuntimeError(f"{dependency['name']} did not resolve to one commit at {remote_ref}")
    return commits[0]


def git_dependencies(manifest):
    return [dependency for dependency in manifest["dependencies"] if dependency["type"] == "git"]


def freeze(source, target):
    manifest = json.loads(source.read_text(encoding="utf-8-sig"))
    dependencies = git_dependencies(manifest)
    with ThreadPoolExecutor(max_workers=8) as pool:
        for dependency, commit in zip(dependencies, pool.map(resolve, dependencies)):
            dependency["ref"] = commit
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


def installed_commit(dependency):
    try:
        library = Path(run("haxelib", "libpath", dependency["name"])).resolve()
        checkout = Path(run("git", "-C", str(library), "rev-parse", "--show-toplevel")).resolve()
        library_in_checkout = (checkout / (dependency.get("dir") or ".")).resolve()
        if library != library_in_checkout:
            return None
        return run("git", "-C", str(checkout), "rev-parse", "HEAD").lower()
    except (OSError, RuntimeError):
        return None


def verify(source, repair, global_hmm):
    manifest = json.loads(source.read_text(encoding="utf-8-sig"))
    dependencies = git_dependencies(manifest)
    for dependency in dependencies:
        name, expected = dependency["name"], dependency.get("ref")
        if not expected or not COMMIT.fullmatch(expected):
            raise RuntimeError(f"{name} has an unresolved ref in {source}")

        actual = installed_commit(dependency)
        if actual != expected and repair:
            print(f"Reinstalling {name}: {actual or 'not a Git checkout'} -> {expected}", flush=True)
            haxelib = ["haxelib", "--global"] if global_hmm else ["haxelib"]
            run(*haxelib, "run", "hmm", "reinstall", "--force", name, timeout=900)
            actual = installed_commit(dependency)
        if actual != expected:
            raise RuntimeError(f"{name}: expected {expected}, loaded {actual or 'no Git checkout'}")

    print(f"Verified {len(dependencies)} Git dependencies")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    freeze_args = commands.add_parser("freeze")
    freeze_args.add_argument("--input", type=Path, required=True)
    freeze_args.add_argument("--output", type=Path, required=True)
    verify_args = commands.add_parser("verify")
    verify_args.add_argument("--input", type=Path, required=True)
    verify_args.add_argument("--repair", action="store_true")
    verify_args.add_argument("--global-hmm", action="store_true")
    args = parser.parse_args()

    try:
        if args.command == "freeze":
            freeze(args.input, args.output)
        else:
            verify(args.input, args.repair, args.global_hmm)
    except (OSError, RuntimeError, ValueError, subprocess.TimeoutExpired) as error:
        parser.exit(1, f"{error}\n")


if __name__ == "__main__":
    main()
