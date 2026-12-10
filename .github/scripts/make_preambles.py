#!/usr/bin/env python3
"""Prepend each module/pipeline README to its WDL file and convert repo GitHub URLs for sprocket doc."""

import os
import re
import sys
from pathlib import Path

REPO_IMPORT_RE = re.compile(
    r'import\s+"https://raw\.githubusercontent\.com/clara-parabricks-workflows/Parabricks-WDL-Workflows/refs/heads/[^/]+/(.+?)"\s+as\s+'
)


def get_root() -> Path:
    if hasattr(sys, "ps1"):
        return Path.cwd().resolve()
    return Path(__file__).parent.parent.parent.resolve()


def fetch_file(path: Path) -> list[str]:
    try:
        with open(path, "r", encoding="utf-8") as f:
            return f.readlines()
    except FileNotFoundError:
        return []


def convert_github_imports_to_relative(wdl_content: list[str], wdl_path: Path, root: Path) -> list[str]:
    """Convert repository raw GitHub URL imports to relative paths for local doc builds."""
    converted_lines = []
    for line in wdl_content:
        match = REPO_IMPORT_RE.search(line)
        if match:
            github_path = match.group(1)
            target_path = root / github_path
            relative_path = os.path.relpath(target_path, wdl_path.parent)
            new_line = REPO_IMPORT_RE.sub(f'import "{relative_path}" as ', line)
            converted_lines.append(new_line)
        else:
            converted_lines.append(line)
    return converted_lines


def make_preambles() -> None:
    root = get_root()

    for tier in ("modules", "pipelines"):
        tier_dir = root / tier
        if not tier_dir.is_dir():
            continue
        for path in sorted(tier_dir.glob("**/*.wdl")):
            if path.name in ("testrun.wdl", "testrun_hpc.wdl") or "notes" in path.parts:
                continue

            readme_path = path.parent / "README.md"
            if not readme_path.exists():
                continue

            readme = fetch_file(readme_path)
            readme_prefixed = [f"## {line}" for line in readme]
            wdl = fetch_file(path)
            wdl_converted = convert_github_imports_to_relative(wdl, path, root)
            readme_wdl = readme_prefixed + ["\n", "\n"] + wdl_converted

            with open(path, "w", encoding="utf-8") as f:
                f.writelines(readme_wdl)


if __name__ == "__main__":
    make_preambles()
