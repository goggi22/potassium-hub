#!/usr/bin/env python3
"""Compile repository Luau and validate the UI, showcase and synthetic loader suites.

Python dependencies are all from the standard library. The normal check is offline;
--download-luau explicitly obtains the current public Luau CLI release when needed.
"""

from __future__ import annotations

import argparse
import hashlib
import io
import json
import os
from pathlib import Path, PurePosixPath
import platform
import re
import shutil
import subprocess
import sys
import tempfile
import urllib.request
import zipfile


ROOT = Path(__file__).resolve().parents[1]
RELEASE_API = "https://api.github.com/repos/luau-lang/luau/releases/latest"
CACHE_ROOT = Path(tempfile.gettempdir()) / "opencode" / "luau"
EXE_SUFFIX = ".exe" if os.name == "nt" else ""


def cli_pair(directory: Path) -> tuple[Path, Path] | None:
    runner = directory / f"luau{EXE_SUFFIX}"
    compiler = directory / f"luau-compile{EXE_SUFFIX}"
    if runner.is_file() and compiler.is_file():
        return runner.resolve(), compiler.resolve()
    return None


def find_tools(args: argparse.Namespace) -> tuple[Path, Path] | None:
    if args.luau or args.compiler:
        if not (args.luau and args.compiler):
            raise ValueError("--luau and --compiler must be supplied together")
        pair = (Path(args.luau).resolve(), Path(args.compiler).resolve())
        if not all(path.is_file() for path in pair):
            raise ValueError("one of the explicitly supplied CLI files does not exist")
        return pair

    if args.luau_dir:
        pair = cli_pair(Path(args.luau_dir))
        if pair is None:
            raise ValueError("--luau-dir must contain luau and luau-compile")
        return pair

    if os.environ.get("LUAU_DIR"):
        pair = cli_pair(Path(os.environ["LUAU_DIR"]))
        if pair:
            return pair

    runner = shutil.which(f"luau{EXE_SUFFIX}")
    compiler = shutil.which(f"luau-compile{EXE_SUFFIX}")
    if runner and compiler:
        return Path(runner).resolve(), Path(compiler).resolve()

    # Inspect the approved cache before downloading anything.
    if CACHE_ROOT.is_dir():
        candidates = sorted(CACHE_ROOT.rglob(f"luau{EXE_SUFFIX}"), reverse=True)
        for candidate in candidates:
            pair = cli_pair(candidate.parent)
            if pair:
                return pair
    return None


def fetch_bytes(url: str) -> bytes:
    request = urllib.request.Request(
        url,
        headers={"User-Agent": "potassium-hub-local-validation", "Accept": "application/vnd.github+json"},
    )
    with urllib.request.urlopen(request, timeout=60) as response:
        return response.read()


def download_tools() -> tuple[Path, Path]:
    release = json.loads(fetch_bytes(RELEASE_API))
    asset_names = {
        "Windows": "luau-windows.zip",
        "Linux": "luau-ubuntu.zip",
        "Darwin": "luau-macos.zip",
    }
    asset_name = asset_names.get(platform.system())
    if not asset_name:
        raise ValueError(f"no supported Luau release asset for {platform.system()}")
    asset = next((entry for entry in release["assets"] if entry["name"] == asset_name), None)
    if asset is None:
        raise ValueError(f"latest release does not contain {asset_name}")
    tag = release["tag_name"]
    if not re.fullmatch(r"[A-Za-z0-9._-]+", tag):
        raise ValueError("release tag is not a safe cache directory name")
    directory = CACHE_ROOT / tag
    existing = cli_pair(directory)
    if existing:
        print(f"Using cached Luau {tag}: {directory}", flush=True)
        return existing

    # The URL comes from the release API rather than a constructed download URL.
    archive = fetch_bytes(asset["browser_download_url"])
    digest = asset.get("digest")
    if digest:
        actual = "sha256:" + hashlib.sha256(archive).hexdigest()
        if digest != actual:
            raise ValueError(f"Luau archive digest mismatch: expected {digest}, got {actual}")

    names = {f"luau{EXE_SUFFIX}", f"luau-compile{EXE_SUFFIX}"}
    with zipfile.ZipFile(io.BytesIO(archive)) as zipped:
        members = {
            PurePosixPath(info.filename).name: info
            for info in zipped.infolist()
            if PurePosixPath(info.filename).name in names and not info.is_dir()
        }
        if set(members) != names:
            raise ValueError("Luau archive is missing the runner or compiler")
        directory.mkdir(parents=True, exist_ok=True)
        for name, member in members.items():
            target = directory / name
            # Extract only the two requested basenames; never extract arbitrary paths.
            target.write_bytes(zipped.read(member))
            if os.name != "nt":
                target.chmod(0o755)
    print(f"Downloaded Luau {tag}: {directory}", flush=True)
    print(f"Release: {release['html_url']}", flush=True)
    if digest:
        print(f"Verified archive {digest}", flush=True)
    pair = cli_pair(directory)
    if pair is None:
        raise ValueError("downloaded CLI files are unavailable")
    return pair


def compile_repository(compiler: Path, root: Path) -> bool:
    files = sorted(path for path in root.rglob("*.luau") if ".git" not in path.parts)
    if not files:
        raise ValueError("no .luau files found")
    failures = []
    for path in files:
        result = subprocess.run(
            [str(compiler), "--null", str(path)],
            cwd=root,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
            encoding="utf-8",
            errors="replace",
            timeout=30,
            check=False,
        )
        if result.returncode:
            failures.append(path)
            print(f"FAIL syntax: {path.relative_to(root).as_posix()}")
            print(result.stdout + result.stderr, end="")
    print(f"Syntax: {len(files) - len(failures)}/{len(files)} Luau files compiled", flush=True)
    for path in files:
        if "dist" in path.relative_to(root).parts and path not in failures:
            print(f"PASS syntax bundle: {path.relative_to(root).as_posix()}", flush=True)
    return not failures


def long_string(source: str) -> str:
    equals = ""
    while f"]{equals}]" in source:
        equals += "="
    return f"[{equals}[{source}]{equals}]"


def runtime_bundle(root: Path) -> str:
    mock = (root / "tests" / "roblox_mock.luau").read_text(encoding="utf-8-sig")
    spec = (root / "tests" / "ui_spec.luau").read_text(encoding="utf-8-sig")
    source = (root / "src" / "ui" / "liquid_glass.luau").read_text(encoding="utf-8-sig")
    demo = (root / "examples" / "demo.luau").read_text(encoding="utf-8-sig")
    loader = (root / "loader.luau").read_text(encoding="utf-8-sig")
    loader_spec = (root / "tests" / "loader_spec.luau").read_text(encoding="utf-8-sig")
    return (
        "local Mock = (function()\n" + mock + "\nend)()\n"
        + "local function loadUI(environment)\n"
        + "    local chunk, message = loadstring(" + long_string(source)
        + ', "@src/ui/liquid_glass.luau")\n'
        + "    assert(chunk, message)\n"
        + "    setfenv(chunk, environment)\n"
        + "    return chunk()\n"
        + "end\n"
        + "local function loadDemo(environment)\n"
        + "    local chunk, message = loadstring(" + long_string(demo)
        + ', "@examples/demo.luau")\n'
        + "    assert(chunk, message)\n"
        + "    setfenv(chunk, environment)\n"
        + "    return chunk()\n"
        + "end\n"
        + "local function loadLoader(environment)\n"
        + "    local chunk, message = loadstring(" + long_string(loader)
        + ', "@loader.luau")\n'
        + "    assert(chunk, message)\n"
        + "    setfenv(chunk, environment)\n"
        + "    return chunk()\n"
        + "end\n"
        + "local run = (function()\n" + spec + "\nend)()\n"
        + "local runLoader = (function()\n" + loader_spec + "\nend)()\n"
        + "local uiOk, uiError = pcall(run, Mock, loadUI, loadDemo)\n"
        + "local loaderOk, loaderError = pcall(runLoader, Mock, loadLoader, loadUI)\n"
        + "if not uiOk then print(uiError) end\n"
        + "if not loaderOk then print(loaderError) end\n"
        + 'assert(uiOk and loaderOk, "local runtime validation failed")\n'
    )


def run_runtime(runner: Path, root: Path, keep_bundle: bool) -> int:
    bundle_directory = CACHE_ROOT.parent / "potassium-ui-tests"
    bundle_directory.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(
        mode="w", suffix=".luau", prefix="ui-", encoding="utf-8", newline="\n",
        dir=bundle_directory, delete=False,
    ) as temporary:
        temporary.write(runtime_bundle(root))
        bundle_path = Path(temporary.name)
    try:
        result = subprocess.run(
            [str(runner), str(bundle_path)], cwd=root, timeout=60, check=False,
        )
        if keep_bundle or result.returncode:
            print(f"Runtime bundle: {bundle_path}", flush=True)
        return result.returncode
    finally:
        if not keep_bundle and "result" in locals() and result.returncode == 0:
            bundle_path.unlink(missing_ok=True)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=ROOT, help="repository root")
    parser.add_argument("--syntax-only", action="store_true", help="compile all .luau files without running UI tests")
    parser.add_argument("--download-luau", action="store_true", help="download the latest public release into the temp cache if missing")
    parser.add_argument("--luau-dir", type=Path, help="directory containing both CLI executables")
    parser.add_argument("--luau", type=Path, help="explicit runner path (requires --compiler)")
    parser.add_argument("--compiler", type=Path, help="explicit compiler path (requires --luau)")
    parser.add_argument("--keep-bundle", action="store_true", help="keep the generated runtime script in temp")
    args = parser.parse_args()
    try:
        pair = find_tools(args)
        if pair is None and args.download_luau:
            pair = download_tools()
        if pair is None:
            raise ValueError("Luau CLI missing; use --luau-dir, LUAU_DIR, or --download-luau")
        runner, compiler = pair
        print(f"Compiler: {compiler}", flush=True)
        print(f"Runner: {runner}", flush=True)
        root = args.root.resolve()
        if not compile_repository(compiler, root):
            return 1
        if args.syntax_only:
            return 0
        return run_runtime(runner, root, args.keep_bundle)
    except (OSError, ValueError, KeyError, zipfile.BadZipFile, subprocess.TimeoutExpired) as error:
        print(f"Validation error: {error}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    raise SystemExit(main())
