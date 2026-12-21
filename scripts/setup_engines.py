#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Prepare the external engine source tree that config/service.json points at.

Currently this covers MeloTTS (the only enabled engine that needs a repo checkout):

    <data_root>/repos/MeloTTS   cloned from GitHub at the pinned commit
                               209145371cff8fc3bd60d7be902ea69cbdb7965a and patched with
                               patches/melotts/0001-lazy-language-imports.patch

The patch only makes MeloTTS' text front-end import the Chinese / English
modules lazily and drops the hard dependency on the Japanese G2P package on
Windows.  No local paths are patched into the checkout: BERT model ids are
remapped at runtime by ``src/ttslf/workers/melotts.py`` (``bert_map``).

Usage:
    python scripts/setup_engines.py --check
    python scripts/setup_engines.py
    python scripts/setup_engines.py --git-url https://github.com/myshell-ai/MeloTTS.git
"""

from __future__ import annotations

import argparse
import os
import subprocess
import sys

REPO_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SERVICE_CONFIG_PATH = os.path.join(REPO_ROOT, "config", "service.json")
PATCH_PATH = os.path.join(REPO_ROOT, "patches", "melotts", "0001-lazy-language-imports.patch")
MELOTTS_COMMIT = "209145371cff8fc3bd60d7be902ea69cbdb7965a"
MELOTTS_URL = "https://github.com/myshell-ai/MeloTTS.git"


def _utf8_stdio():
    for stream in (sys.stdout, sys.stderr):
        try:
            stream.reconfigure(encoding="utf-8", errors="replace")
        except Exception:  # noqa: BLE001
            pass


def data_root():
    env = os.environ.get("TTS_LAB_ROOT")
    if env:
        return os.path.abspath(env)
    try:
        import json

        with open(SERVICE_CONFIG_PATH, "r", encoding="utf-8-sig") as fh:
            cfg = json.load(fh)
        if cfg.get("data_root"):
            return os.path.abspath(str(cfg["data_root"]))
    except Exception:  # noqa: BLE001
        pass
    return os.path.join(REPO_ROOT, "data")


def git(repo, *args, check=True):
    proc = subprocess.run(["git", "-C", repo, *args], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
                          encoding="utf-8", errors="replace")
    if check and proc.returncode != 0:
        raise RuntimeError("git %s 失败: %s" % (" ".join(args), proc.stdout.strip()))
    return proc


def patch_state(repo):
    """Return 'applied' when the working tree has no diff vs HEAD and HEAD contains patch,
    'clean' when the patch applies cleanly, 'unknown' otherwise."""
    chk = git(repo, "apply", "--check", "--reverse", PATCH_PATH, check=False)
    if chk.returncode == 0:
        return "applied"
    chk = git(repo, "apply", "--check", PATCH_PATH, check=False)
    if chk.returncode == 0:
        return "clean"
    return "unknown"


def main(argv=None):
    _utf8_stdio()
    ap = argparse.ArgumentParser(description="准备 TTS-LF 引擎源码（MeloTTS 固定提交 + 通用补丁）")
    ap.add_argument("--repos-root", default=None, help="引擎源码根目录（默认 <data_root>/repos）")
    ap.add_argument("--git-url", default=MELOTTS_URL, help="MeloTTS 仓库地址（可换 Gitee/GitCode 镜像）")
    ap.add_argument("--check", action="store_true", help="只检查，不克隆/不改动")
    ap.add_argument("--force", action="store_true", help="忽略已有目录状态，失败时提示手工处理")
    args = ap.parse_args(argv)

    repos_root = os.path.abspath(args.repos_root) if args.repos_root else os.path.join(data_root(), "repos")
    target = os.path.join(repos_root, "MeloTTS")
    print("data_root : %s" % data_root())
    print("repo dir  : %s" % target)

    if not os.path.exists(PATCH_PATH):
        print("缺少补丁文件: %s" % PATCH_PATH)
        return 1

    if not os.path.isdir(os.path.join(target, ".git")):
        if args.check:
            print("[缺失] 尚未克隆 MeloTTS")
            return 1
        os.makedirs(repos_root, exist_ok=True)
        print("克隆 %s" % args.git_url)
        proc = subprocess.run(["git", "clone", "--no-checkout", args.git_url, target], text=True,
                              encoding="utf-8", errors="replace")
        if proc.returncode != 0:
            print("克隆失败；可用 --git-url 指向镜像后重试")
            return 1
        git(target, "checkout", MELOTTS_COMMIT)
    else:
        head = git(target, "rev-parse", "HEAD").stdout.strip()
        print("当前提交: %s" % head)
        if head != MELOTTS_COMMIT:
            if args.check:
                print("[提示] 提交不是固定的 %s" % MELOTTS_COMMIT[:12])
            else:
                git(target, "fetch", "origin", MELOTTS_COMMIT, check=False)
                r = git(target, "checkout", MELOTTS_COMMIT, check=False)
                if r.returncode != 0:
                    print("无法切换到固定提交 %s，请手工处理: %s" % (MELOTTS_COMMIT[:12], r.stdout.strip()))
                    return 1

    state = patch_state(target)
    if state == "applied":
        print("[完成] 补丁已应用（工作区与固定提交 + 补丁一致）")
        return 0
    if args.check:
        print("[未完成] 补丁未应用（状态: %s）" % state)
        return 1
    if state == "clean":
        git(target, "apply", PATCH_PATH)
        print("[完成] 已应用补丁 %s" % os.path.relpath(PATCH_PATH, REPO_ROOT))
        return 0
    print("[失败] 工作区与预期不一致（可能被手工改过）。请先 'git -C \"%s\" status' 检查。" % target)
    return 1


if __name__ == "__main__":
    sys.exit(main())