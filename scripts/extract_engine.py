#!/usr/bin/env python3
# -*- coding: utf-8 -*-
r"""Extract one TTS engine from TTS-LF into a standalone Python service tree.

The complete TTS-LF repository is a multi-engine workspace.  When an
application only needs one engine, this script produces a smaller standalone
repository that keeps the shared LingoFuse service shell and only the files
that belong to the selected engine.

Examples
--------
    python -X utf8 scripts/extract_engine.py --list
    python -X utf8 scripts/extract_engine.py --engine kokoro --out <new-empty-folder>
    python -X utf8 scripts/extract_engine.py --engine melotts --out <new-empty-folder> --endpoint ipc:tts_melotts
    python -X utf8 scripts/extract_engine.py --engine gpt-sovits --out <new-empty-folder> --dry-run

The extraction rules are intentionally data-driven: engine metadata comes from
``config/service.json`` and model groups come from ``config/models.json``
(``used_by``).  The generated folder contains no other engine adapters, engine
sources, dependency lists, or model groups.
"""

from __future__ import annotations

import argparse
import json
import re
import shutil
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
SERVICE_PATH = REPO_ROOT / "config" / "service.json"
MODELS_PATH = REPO_ROOT / "config" / "models.json"

ROOT_FILES = [
    "tts_lf_service.py",
    "download_models.py",
    "LICENSE",
    "THIRD_PARTY_NOTICES.md",
]
SHARED_DIRS = [
    "vendor/lingofuse",
]
SHARED_SRC_FILES = [
    "src/ttslf/__init__.py",
    "src/ttslf/config.py",
    "src/ttslf/engine.py",
    "src/ttslf/lfbridge.py",
    "src/ttslf/proto.py",
]
SHARED_WORKER_FILES = [
    "src/ttslf/workers/__init__.py",
    "src/ttslf/workers/worker_main.py",
]
SHARED_SCRIPT_FILES = [
    "scripts/download_models.py",
    "scripts/download_all_tts_models.py",
    "scripts/fetch_runtime.ps1",
    "scripts/start_service.ps1",
    "scripts/run_selftest.ps1",
]
SHARED_TEST_FILES = [
    "tests/lf_client_smoke.py",
]

# Extra upstream files referenced by an adapter outside its own repo_dir.
# They are copied under engines/ so the documented engines/* -> repos/* copy
# keeps the exact layout expected by the worker.
EXTRA_ENGINE_ASSETS = {
    "gpt-sovits": [
        "engines/CosyVoice/asset/zero_shot_prompt.wav",
    ],
    "indextts2": [
        "engines/CosyVoice/asset/cross_lingual_prompt.wav",
        "engines/CosyVoice/asset/zero_shot_prompt.wav",
    ],
}

# License files already collected under LICENSES/ by TTS-LF.
ENGINE_LICENSE_FILES = {
    "kokoro": [],
    "melotts": ["LICENSES/MeloTTS-MIT.txt"],
    "cosyvoice2": ["LICENSES/CosyVoice-Apache-2.0.txt"],
    "gpt-sovits": ["LICENSES/GPT-SoVITS-MIT.txt"],
    "indextts2": [],
    "spark-tts": ["LICENSES/Spark-TTS-Apache-2.0.txt"],
    "voxcpm2": ["LICENSES/VoxCPM-Apache-2.0.txt"],
    "chatterbox": ["LICENSES/chatterbox-MIT.txt"],
}

COPY_IGNORE = shutil.ignore_patterns("__pycache__", "*.pyc", ".git", ".pytest_cache", ".mypy_cache")


def utf8_stdio() -> None:
    for stream in (sys.stdout, sys.stderr):
        try:
            stream.reconfigure(encoding="utf-8", errors="replace")
        except Exception:  # noqa: BLE001
            pass


def load_json(path: Path) -> dict:
    with path.open("r", encoding="utf-8-sig") as fh:
        data = json.load(fh)
    return data if isinstance(data, dict) else {}


def used_by(model: dict) -> list[str]:
    value = model.get("used_by") or []
    if isinstance(value, str):
        value = [value]
    return [str(v).strip().lower() for v in value if str(v).strip()]


def models_for_engine(manifest: dict, engine: str) -> tuple[list[dict], list[dict]]:
    key = engine.lower()
    runtime = [m for m in manifest.get("models") or [] if key in used_by(m)]
    optional = [m for m in manifest.get("optional_models") or [] if key in used_by(m)]
    return runtime, optional


def fmt_size(n: int) -> str:
    value = float(n or 0)
    for unit in ("B", "KB", "MB", "GB", "TB"):
        if value < 1024.0 or unit == "TB":
            return ("%d B" % int(value)) if unit == "B" else ("%.1f %s" % (value, unit))
        value /= 1024.0
    return "%d B" % int(n or 0)


def model_stats(models: list[dict]) -> tuple[int, int]:
    files = sum(len(m.get("files") or []) for m in models)
    size = sum(sum(int(f.get("size") or 0) for f in (m.get("files") or [])) for m in models)
    return files, size


def engine_repo_names(engine: str, spec: dict) -> list[str]:
    """Return upstream engine folders under engines/ required by this engine."""
    names: list[str] = []
    repo_dir = str(spec.get("repo_dir") or "").replace("\\", "/")
    match = re.search(r"(?:^|/)repos/([^/]+)", repo_dir)
    if match:
        name = match.group(1)
        if (REPO_ROOT / "engines" / name).is_dir():
            names.append(name)
    # MeloTTS also ships a pinned snapshot under engines/MeloTTS even if a
    # custom repo_dir was configured; keep the folder mapping explicit.
    if engine == "melotts" and (REPO_ROOT / "engines" / "MeloTTS").is_dir():
        if "MeloTTS" not in names:
            names.append("MeloTTS")
    return names


def env_name(spec: dict) -> str:
    raw = str(spec.get("python") or "").replace("\\", "/")
    match = re.search(r"(?:^|/)envs/([^/]+)/", raw)
    if match:
        return match.group(1)
    return "engine"


def adapter_name(engine: str, spec: dict) -> str:
    return str(spec.get("adapter") or engine)


def build_plan(engine: str, endpoint: str | None) -> dict:
    service = load_json(SERVICE_PATH)
    manifest = load_json(MODELS_PATH)
    engines = service.get("engines") or {}
    if engine not in engines:
        known = ", ".join(sorted(engines))
        raise SystemExit("Unknown engine %r. Available engines: %s" % (engine, known))
    spec = engines[engine]
    if not isinstance(spec, dict):
        raise SystemExit("Engine %r has an invalid config entry" % engine)
    runtime, optional = models_for_engine(manifest, engine)
    if not runtime:
        raise SystemExit("No runtime model groups in config/models.json reference engine %r" % engine)
    repo_names = engine_repo_names(engine, spec)
    extra_assets = list(EXTRA_ENGINE_ASSETS.get(engine, []))
    license_files = list(ENGINE_LICENSE_FILES.get(engine, []))
    return {
        "engine": engine,
        "spec": spec,
        "service": service,
        "manifest": manifest,
        "runtime": runtime,
        "optional": optional,
        "repo_names": repo_names,
        "extra_assets": extra_assets,
        "license_files": license_files,
        "adapter": adapter_name(engine, spec),
        "env_name": env_name(spec),
        "endpoint": endpoint or str(service.get("endpoint") or "ipc:tts"),
    }


def show_list() -> int:
    service = load_json(SERVICE_PATH)
    manifest = load_json(MODELS_PATH)
    engines = service.get("engines") or {}
    print("TTS-LF engines available for single-engine extraction:")
    for engine in sorted(engines):
        spec = engines[engine] if isinstance(engines[engine], dict) else {}
        runtime, optional = models_for_engine(manifest, engine)
        files, size = model_stats(runtime)
        print("- %-12s adapter=%-12s env=%-12s runtime=%d groups/%d files/%s optional=%d groups" % (
            engine, adapter_name(engine, spec), env_name(spec), len(runtime), files, fmt_size(size), len(optional)))
        repos = engine_repo_names(engine, spec)
        if repos:
            print("  engine source: %s" % ", ".join("engines/" + r for r in repos))
        assets = EXTRA_ENGINE_ASSETS.get(engine, [])
        if assets:
            print("  extra assets : %s" % ", ".join(assets))
    print("")
    print("Example: python -X utf8 scripts/extract_engine.py --engine kokoro --out <new-empty-folder>")
    return 0


def copy_file(rel: str, out_dir: Path, dry_run: bool = False) -> None:
    src = REPO_ROOT / rel
    if not src.is_file():
        raise SystemExit("Missing required file in repository: %s" % src)
    dst = out_dir / rel
    if not dry_run:
        dst.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(src, dst)


def copy_dir(rel: str, out_dir: Path, dry_run: bool = False) -> None:
    src = REPO_ROOT / rel
    if not src.is_dir():
        raise SystemExit("Missing required directory in repository: %s" % src)
    dst = out_dir / rel
    if not dry_run:
        dst.parent.mkdir(parents=True, exist_ok=True)
        shutil.copytree(src, dst, dirs_exist_ok=True, ignore=COPY_IGNORE)


def write_json(path: Path, data: dict, dry_run: bool = False) -> None:
    if dry_run:
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8", newline="\r\n")


def write_readme(out_dir: Path, plan: dict, dry_run: bool = False) -> None:
    engine = plan["engine"]
    spec = plan["spec"]
    runtime = plan["runtime"]
    optional = plan["optional"]
    endpoint = plan["endpoint"]
    env_name_value = plan["env_name"]
    adapter = plan["adapter"]
    repo_names = list(plan["repo_names"])
    if plan["extra_assets"]:
        # Extra assets live under engines/CosyVoice/asset; copy that prefix too.
        if "CosyVoice" not in repo_names:
            repo_names.append("CosyVoice")
    license_files = plan["license_files"]
    runtime_files, runtime_bytes = model_stats(runtime)
    optional_files, optional_bytes = model_stats(optional)
    title = str(spec.get("title") or engine)
    upstream = str(spec.get("upstream") or "")
    license_name = str(spec.get("license") or "")
    languages = ", ".join(str(x) for x in (spec.get("languages") or [])) or "(not declared)"
    repo_url = "https://gitee.com/passbyyou888/TTS-LF"

    lines: list[str] = []
    lines.append("# TTS-LF Single-Engine Standalone: %s" % engine)
    lines.append("")
    lines.append("This folder is an extracted single-engine distribution of TTS-LF (`%s`)." % repo_url)
    lines.append("It keeps the shared Python LingoFuse service shell and only the files required by the `%s` engine." % engine)
    lines.append("")
    lines.append("## What is included")
    lines.append("")
    lines.append("- Engine ID: `%s`" % engine)
    lines.append("- Engine title: %s" % title)
    lines.append("- Adapter: `src/ttslf/workers/%s.py`" % adapter)
    lines.append("- LingoFuse App: `%s`" % str(plan["service"].get("app") or "TTS"))
    lines.append("- Default endpoint: `%s`" % endpoint)
    lines.append("- Worker Python environment: `%s`" % ("${TTS_LAB_ROOT}/envs/%s/Scripts/python.exe" % env_name_value))
    lines.append("- Languages: %s" % languages)
    lines.append("- Upstream: %s" % upstream)
    lines.append("- License: %s" % license_name)
    rt_label = "group" if len(runtime) == 1 else "groups"
    opt_label = "group" if len(optional) == 1 else "groups"
    lines.append("- Runtime model groups: %d %s, %d files, %s" % (len(runtime), rt_label, runtime_files, fmt_size(runtime_bytes)))
    lines.append("- Optional model groups: %d %s, %d files, %s" % (len(optional), opt_label, optional_files, fmt_size(optional_bytes)))
    lines.append("")
    lines.append("What was removed relative to the full TTS-LF repository:")
    lines.append("")
    lines.append("- other engine adapters under `src/ttslf/workers/`")
    lines.append("- other upstream engine folders under `engines/`")
    lines.append("- other engines' `requirements/engine-*.txt` dependency lists")
    lines.append("- other engines' model groups in `config/models.json`")
    lines.append("- unrelated demos, Pascal clients, source-data evidence, and multi-engine guides")
    lines.append("")
    lines.append("The service API is unchanged: `tts.info`, `tts.health`, `tts.list_engines`, `tts.list_voices`, `tts.synthesize`, `tts.ping`, `tts.bye`, `tts.shutdown`.")
    lines.append("External callers (Pascal or any other LingoFuse client) can keep using the same App `%s` and endpoint `%s`; `tts.list_engines` now returns only `%s`." % (
        str(plan["service"].get("app") or "TTS"), endpoint, engine))
    lines.append("If another TTS service is already using `ipc:tts` on the same machine, re-extract with a unique `--endpoint` (for example `ipc:tts_%s`)." % engine.replace("-", "_"))
    lines.append("")
    lines.append("## Model groups in this extraction")
    lines.append("")
    for model in runtime:
        files = model.get("files") or []
        size = sum(int(f.get("size") or 0) for f in files)
        ms = (model.get("sources") or {}).get("modelscope") or {}
        lines.append("- Runtime: `%s` - %d files, %s, ModelScope `%s`" % (
            model.get("name"), len(files), fmt_size(size), ms.get("repo") or "(not configured)"))
    if optional:
        for model in optional:
            files = model.get("files") or []
            size = sum(int(f.get("size") or 0) for f in files)
            ms = (model.get("sources") or {}).get("modelscope") or {}
            lines.append("- Optional: `%s` - %d files, %s, ModelScope `%s`" % (
                model.get("name"), len(files), fmt_size(size), ms.get("repo") or "(not configured)"))
    else:
        lines.append("- Optional groups: none for this engine")
    lines.append("")
    lines.append("## One-line workflow")
    lines.append("")
    lines.append("Run these steps from this extracted folder in PowerShell. Use a new empty `<extracted>` folder for every extraction; the extractor refuses to overwrite a non-empty destination.")
    lines.append("")
    lines.append("### 1. Set the data root")
    lines.append("")
    lines.append("```powershell")
    lines.append("$env:TTS_LAB_ROOT = '<TTS_LAB_ROOT>'")
    lines.append("New-Item -ItemType Directory -Force \"$env:TTS_LAB_ROOT/envs\",\"$env:TTS_LAB_ROOT/repos\",\"$env:TTS_LAB_ROOT/models\",\"$env:TTS_LAB_ROOT/out\",\"$env:TTS_LAB_ROOT/logs\" | Out-Null")
    lines.append("```")
    lines.append("")
    lines.append("### 2. Download and verify the models from the self-hosted ModelScope repositories")
    lines.append("")
    lines.append("```powershell")
    lines.append("python -X utf8 scripts/download_all_tts_models.py --list")
    lines.append("python -X utf8 scripts/download_all_tts_models.py")
    lines.append("python -X utf8 scripts/download_all_tts_models.py --check-only --hash")
    lines.append("```")
    lines.append("")
    lines.append("Optional variants can be selected by name from the list above, for example `python -X utf8 scripts/download_all_tts_models.py --models <optional-name>`.")
    lines.append("")
    lines.append("### 3. Prepare the engine source")
    lines.append("")
    if engine == "kokoro":
        lines.append("Kokoro uses the `sherpa-onnx` Python package and needs no upstream source checkout; skip this source-copy step.")
    elif repo_names:
        if engine == "melotts":
            lines.append("MeloTTS needs a pinned source checkout. Option A uses the included patched snapshot:")
            lines.append("")
            lines.append("```powershell")
            lines.append("Copy-Item -Recurse -Force ./engines/MeloTTS \"$env:TTS_LAB_ROOT/repos/MeloTTS\"")
            lines.append("```")
            lines.append("")
            lines.append("Option B clones the pinned upstream commit and applies the included patch:")
            lines.append("")
            lines.append("```powershell")
            lines.append("python -X utf8 scripts/setup_engines.py")
            lines.append("```")
        else:
            lines.append("Copy the included engine source folder(s) into the data root. The worker expects this exact `repos/<name>` layout:")
            lines.append("")
            lines.append("```powershell")
            for name in repo_names:
                lines.append("Copy-Item -Recurse -Force ./engines/%s \"$env:TTS_LAB_ROOT/repos/%s\"" % (name, name))
            lines.append("```")
            if engine in ("gpt-sovits", "indextts2"):
                lines.append("")
                lines.append("`engines/CosyVoice/asset` in this folder is a minimal prompt-audio subset required by the `%s` adapter; copying it as shown keeps the expected `repos/CosyVoice/asset/...` paths without including the other engine's full source." % engine)
    else:
        lines.append("No upstream source folder is required for this engine.")
    lines.append("")
    lines.append("### 4. Create the isolated Python 3.11 worker environment")
    lines.append("")
    lines.append("```powershell")
    lines.append("py -3.11 -m venv \"$env:TTS_LAB_ROOT/envs/%s\"" % env_name_value)
    lines.append("& \"$env:TTS_LAB_ROOT/envs/%s/Scripts/python.exe\" -m pip install --upgrade pip" % env_name_value)
    lines.append("```")
    lines.append("")
    if engine == "kokoro":
        lines.append("```powershell")
        lines.append("& \"$env:TTS_LAB_ROOT/envs/%s/Scripts/python.exe\" -m pip install -r requirements/engine-%s-py311.txt" % (env_name_value, engine))
        lines.append("```")
    elif engine == "melotts":
        lines.append("```powershell")
        lines.append("# Choose one PyTorch build:")
        lines.append("& \"$env:TTS_LAB_ROOT/envs/%s/Scripts/python.exe\" -m pip install torch==2.6.0 torchaudio==2.6.0 --index-url https://download.pytorch.org/whl/cu124" % env_name_value)
        lines.append("# CPU-only alternative:")
        lines.append("# & \"$env:TTS_LAB_ROOT/envs/%s/Scripts/python.exe\" -m pip install torch==2.6.0 torchaudio==2.6.0 --index-url https://download.pytorch.org/whl/cpu" % env_name_value)
        lines.append("& \"$env:TTS_LAB_ROOT/envs/%s/Scripts/python.exe\" -m pip install -r requirements/engine-%s-py311.txt" % (env_name_value, engine))
        lines.append("```")
        lines.append("")
        lines.append("The requirements file intentionally omits `torch` and `torchaudio` so the local CPU or CUDA build tag does not conflict.")
    else:
        lines.append("```powershell")
        lines.append("# Install PyTorch cu124 first (the requirements freeze targets Windows/CUDA 12.4):")
        lines.append("& \"$env:TTS_LAB_ROOT/envs/%s/Scripts/python.exe\" -m pip install torch==2.6.0 torchaudio==2.6.0 --index-url https://download.pytorch.org/whl/cu124" % env_name_value)
        lines.append("& \"$env:TTS_LAB_ROOT/envs/%s/Scripts/python.exe\" -m pip install -r requirements/engine-%s-py311.txt" % (env_name_value, engine))
        lines.append("```")
        lines.append("")
        lines.append("If your platform is not Windows/CUDA 12.4, remove the `torch==2.6.0+cu124` / `torchaudio==2.6.0+cu124` lines from the requirements file and install the matching CPU or CUDA wheels first.")
    lines.append("")
    lines.append("### 5. Put the four LingoFuse runtime DLLs into `deploy/`")
    lines.append("")
    lines.append("```powershell")
    lines.append("powershell -ExecutionPolicy Bypass -File scripts/fetch_runtime.ps1 -Source <directory-with-4-dlls>")
    lines.append("```")
    lines.append("")
    lines.append("### 6. Verify and run")
    lines.append("")
    lines.append("```powershell")
    lines.append("python -X utf8 tts_lf_service.py --engines")
    lines.append("python -X utf8 tts_lf_service.py --selftest --engine %s --text \"Hello from the standalone TTS-LF package.\"" % engine)
    lines.append("powershell -ExecutionPolicy Bypass -File scripts/start_service.ps1")
    lines.append("python -X utf8 tests/lf_client_smoke.py %s %s" % (endpoint, engine))
    lines.append("```")
    lines.append("")
    lines.append("Step 6 is the acceptance line: `tts.list_engines` must show exactly one engine (`%s`), the selftest must synthesize a WAV, and the LingoFuse smoke test must pass against `%s`." % (engine, endpoint))
    lines.append("")
    lines.append("## Licenses and third-party material")
    lines.append("")
    lines.append("- TTS-LF service code: see `LICENSE` in the extracted root.")
    if license_files:
        lines.append("- Selected upstream license files copied under `LICENSES/`: %s." % ", ".join("`%s`" % x for x in license_files))
    else:
        lines.append("- Selected engine license: %s (see the upstream source folder's own LICENSE files and the ModelScope model cards)." % license_name)
    lines.append("- `THIRD_PARTY_NOTICES.md` is retained for attribution; model weights are not stored in this folder and are downloaded from the ModelScope repositories listed above.")
    lines.append("")
    lines.append("## Extraction rules and maintenance")
    lines.append("")
    lines.append("- Extract with `python -X utf8 scripts/extract_engine.py --engine <engine> --out <new-empty-folder>` from the full TTS-LF checkout; do not hand-pick files.")
    lines.append("- One extraction = one engine. To use another engine, extract a second folder; to upgrade, extract a new folder and point `TTS_LAB_ROOT` at the existing models/venvs.")
    lines.append("- Keep models and virtual environments outside the extracted source folder via `TTS_LAB_ROOT`; model files stay under `models/`, engine sources under `repos/`, and environments under `envs/`.")
    lines.append("- Keep the LingoFuse App/endpoint contract unless you deliberately set a different endpoint to avoid collisions; external clients then only need the matching endpoint.")
    text = "\n".join(lines) + "\n"
    if not dry_run:
        (out_dir / "README.md").write_bytes(text.replace("\r\n", "\n").replace("\n", "\r\n").encode("utf-8"))


def main(argv=None) -> int:
    utf8_stdio()
    parser = argparse.ArgumentParser(
        description="Extract one TTS engine from TTS-LF into a standalone Python service tree.")
    parser.add_argument("--engine", help="engine ID from config/service.json (for example kokoro or melotts)")
    parser.add_argument("--out", help="destination folder for the standalone tree; it must not exist or be empty")
    parser.add_argument("--endpoint", default=None, help="LingoFuse endpoint written into the extracted service.json (default: original ipc:tts)")
    parser.add_argument("--list", action="store_true", help="list available engines and what would be extracted")
    parser.add_argument("--dry-run", action="store_true", help="print the file list and model groups without writing anything")
    args = parser.parse_args(argv)

    if args.list:
        return show_list()
    if not args.engine or not args.out:
        parser.error("--engine and --out are required unless --list is used")

    plan = build_plan(args.engine, args.endpoint)
    if args.out == "-":
        parser.error("--out must be a folder path")
    out_dir = Path(args.out).expanduser().resolve()
    if out_dir.exists():
        if not out_dir.is_dir():
            raise SystemExit("Destination exists and is not a directory: %s" % out_dir)
        if any(out_dir.iterdir()):
            raise SystemExit("Destination is not empty: %s. Choose a new empty folder; the extractor never overwrites user files." % out_dir)
    else:
        if not args.dry_run:
            out_dir.mkdir(parents=True, exist_ok=True)

    engine = plan["engine"]
    spec = plan["spec"]
    adapter = plan["adapter"]
    repo_names = plan["repo_names"]

    print("engine       : %s" % engine)
    print("adapter      : %s" % adapter)
    print("endpoint     : %s" % plan["endpoint"])
    print("destination  : %s" % out_dir)
    print("runtime model groups: %s" % ", ".join(m.get("name", "?") for m in plan["runtime"]))
    print("optional groups     : %s" % (", ".join(m.get("name", "?") for m in plan["optional"]) or "(none)"))
    print("engine source       : %s" % (", ".join("engines/" + n for n in repo_names) or "(none)"))
    if plan["extra_assets"]:
        print("extra assets        : %s" % ", ".join(plan["extra_assets"]))
    print("requirements        : requirements/engine-%s-py311.txt" % engine)

    if args.dry_run:
        print("[dry-run] no files written")
        return 0

    # 1) Shared service shell and runtime helpers.
    for rel in ROOT_FILES + SHARED_SRC_FILES + SHARED_WORKER_FILES + SHARED_SCRIPT_FILES + SHARED_TEST_FILES:
        copy_file(rel, out_dir)
    for rel in SHARED_DIRS:
        copy_dir(rel, out_dir)
    # scripts/setup_engines.py is useful only for the MeloTTS patch flow.
    if engine == "melotts":
        copy_file("scripts/setup_engines.py", out_dir)
        copy_dir("patches/melotts", out_dir)
    # 2) Only the selected adapter worker.
    copy_file("src/ttslf/workers/%s.py" % adapter, out_dir)
    # 3) Only the selected dependency list.
    req_rel = "requirements/engine-%s-py311.txt" % engine
    copy_file(req_rel, out_dir)
    # 4) Filtered model manifest.
    manifest = plan["manifest"]
    filtered = dict(manifest)
    filtered["models"] = plan["runtime"]
    filtered["optional_models"] = plan["optional"]
    description = str(manifest.get("description") or "")
    filtered["description"] = (description + " " if description else "") + (
        "Single-engine extraction profile: only model groups whose used_by list contains %r are present." % engine
    )
    write_json(out_dir / "config" / "models.json", filtered)
    # 5) Filtered service config.
    service = plan["service"]
    filtered_service = dict(service)
    engines = service.get("engines") or {}
    filtered_service["engines"] = {engine: engines[engine]}
    filtered_service["default_engine"] = engine
    if args.endpoint:
        filtered_service["endpoint"] = args.endpoint
    write_json(out_dir / "config" / "service.json", filtered_service)
    # 6) Upstream engine source subset and minimal cross-engine assets.
    for name in repo_names:
        rel = "engines/" + name
        if not (REPO_ROOT / rel).is_dir():
            raise SystemExit("Missing engine source directory: %s" % (REPO_ROOT / rel))
        copy_dir(rel, out_dir)
    for rel in plan["extra_assets"]:
        copy_file(rel, out_dir)
    # 7) Selected upstream license files.
    for rel in plan["license_files"]:
        copy_file(rel, out_dir)
    # 8) Generated single-engine guide.
    write_readme(out_dir, plan)

    # Verify the generated tree cannot see other engines.
    generated_service = load_json(out_dir / "config" / "service.json")
    generated_manifest = load_json(out_dir / "config" / "models.json")
    assert list((generated_service.get("engines") or {}).keys()) == [engine]
    assert all(engine.lower() in used_by(m) for m in (generated_manifest.get("models") or []) + (generated_manifest.get("optional_models") or []))
    print("[DONE] %s" % out_dir)
    print("Next: read %s and run the six-step workflow." % (out_dir / "README.md"))
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except KeyboardInterrupt:
        print("Cancelled")
        sys.exit(130)
