"""只处理经过授权的版本快照。所有异常由调用方统一脱敏。"""
import hashlib
import json
import os
import re
import subprocess
import sys
import tarfile
import tomllib
from pathlib import Path, PurePosixPath


def require(ok):
    if not ok:
        raise ValueError("invalid release input")


def validate(tag, sha):
    number = r"(?:0|[1-9][0-9]*)"
    require(len(tag) <= 129 and re.fullmatch(
        rf"v{number}\.{number}\.{number}(?:-[0-9A-Za-z]+(?:[.-][0-9A-Za-z]+)*)?", tag))
    require(re.fullmatch("[a-f0-9]{40}", sha))


def fetch(root, tag, sha, publish):
    repo = os.environ["SOURCE_REPO"]
    require(re.fullmatch(r"jackieonway/[A-Za-z0-9_.-]+", repo))
    api = ["gh", "api", f"repos/{repo}/"]

    def read(endpoint):
        return json.loads(subprocess.check_output([*api[:2], api[2] + endpoint]))

    archive = root / "snapshot.tar.gz"
    try:
        require(read("commits/" + tag)["sha"] == sha)
        ref = read("git/ref/tags/" + tag)["object"]
        require(ref["type"] == "tag")
        obj = read("git/tags/" + ref["sha"])["object"]
        require(obj["type"] == "commit" and obj["sha"] == sha)
        if publish:
            require(read("commits/main")["sha"] == sha)
        else:
            require(read(f"compare/{sha}...main")["status"] in ("ahead", "identical"))
        with archive.open("xb") as out:
            subprocess.run([*api[:2], api[2] + "tarball/" + sha], stdout=out, check=True)
    finally:
        subprocess.run(["gh", "api", "-X", "DELETE", "installation/token"], check=True)
        os.environ.pop("GH_TOKEN", None)
    with tarfile.open(archive) as tar:
        extract(tar, root, tag)
    archive.unlink()


def extract(tar, root, tag):
    files = {"frontend/" + name for name in
             ("package.json", "pnpm-lock.yaml", "tsconfig.json", "vite.config.ts", "index.html")}
    files.update({"backend/Cargo.lock", "backend/Cargo.toml", "LICENSE", f"release-notes/{tag}.md"})
    for entry in tar:
        if entry.isdir():
            continue
        parts = PurePosixPath(entry.name).parts
        require(entry.isfile() and len(parts) > 1 and ".." not in parts and parts[0] != "/")
        name = "/".join(parts[1:])
        if name not in files and not name.startswith(("backend/src/", "frontend/src/", "frontend/public/")):
            continue
        require(not any(p.startswith(".") for p in parts[1:]))
        require(not name.endswith((".pem", ".key", ".map", ".log", ".p12")))
        dest = root / name
        dest.parent.mkdir(parents=True, exist_ok=True)
        with dest.open("xb") as out:
            out.write(tar.extractfile(entry).read())


def versions(root, tag):
    version = tag[1:]
    require(json.loads((root / "frontend/package.json").read_text())["version"] == version)
    package = tomllib.loads((root / "backend/Cargo.toml").read_text())["package"]
    require(package["name"] == "neweratv-server" and package["version"] == version)
    lock = tomllib.loads((root / "backend/Cargo.lock").read_text())
    require([p["version"] for p in lock["package"] if p["name"] == package["name"]] == [version])
    notes = (root / f"release-notes/{tag}.md").read_bytes()
    require(0 < len(notes.strip()) <= 100000)
    return hashlib.sha256(notes).hexdigest()


if __name__ == "__main__":
    tag, sha = os.environ["TAG"], os.environ["SOURCE_SHA"]
    validate(tag, sha)
    if sys.argv[1] == "fetch":
        root = Path(os.environ["RUNNER_TEMP"]) / "input"
        root.mkdir(mode=0o700)
        publish = os.environ["PUBLISH"] == "true"
        fetch(root, tag, sha, publish)
        notes_hash = versions(root, tag)
        if publish:
            require(notes_hash == os.environ["NOTES_HASH"])
            (root / f"release-notes/{tag}.md").rename(root.parent / "notes.md")
