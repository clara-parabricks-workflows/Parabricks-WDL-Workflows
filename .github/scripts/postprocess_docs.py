#!/usr/bin/env python3
"""Post-process generated Sprocket documentation HTML files."""

import re
import sys
from pathlib import Path


def update_page_title(html_content: str, file_path: Path) -> str:
    """Update the homepage title from 'Home' to 'NVIDIA Parabricks WDL Workflows'."""
    if file_path.name == "index.html" and file_path.parent.name == "docs":
        html_content = html_content.replace("<title>Home</title>", "<title>NVIDIA Parabricks WDL Workflows</title>")
        html_content = html_content.replace(">Home<", ">NVIDIA Parabricks WDL Workflows<")
    return html_content


def shorten_sprocket_paths(html_content: str) -> str:
    """Shorten full WDL paths in sprocket run commands to just the filename."""
    html_content = re.sub(
        r"(main__run-with-content.*?)(?:modules|pipelines)/[^/]+/[^/]+/([^/<]+\.wdl)",
        r"\1\2",
        html_content,
    )
    html_content = re.sub(
        r"(main__run-with-content.*?)(?:modules|pipelines)\\[^\\]+\\[^\\]+\\([^\\<]+\.wdl)",
        r"\1\2",
        html_content,
    )
    return html_content


def postprocess_html_file(file_path: Path) -> None:
    try:
        content = file_path.read_text(encoding="utf-8")
        original = content
        content = update_page_title(content, file_path)
        content = shorten_sprocket_paths(content)
        if content != original:
            file_path.write_text(content, encoding="utf-8")
    except Exception as exc:
        print(f"Error processing {file_path}: {exc}", file=sys.stderr)


def main() -> int:
    docs_dir = Path("docs")
    if not docs_dir.exists():
        print("Error: docs directory not found", file=sys.stderr)
        return 1

    html_files = list(docs_dir.glob("**/*.html"))
    if not html_files:
        print("Warning: No HTML files found in docs directory")
        return 0

    for html_file in html_files:
        postprocess_html_file(html_file)

    print(f"Post-processed {len(html_files)} HTML file(s).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
