#!/usr/bin/env python3
"""检查 README / AGENTS / docs 中的相对 Markdown 链接是否指向存在的文件。

用法：python3 tests/check-doc-links.py [仓库根目录]
只校验 ](相对路径) 形式；http(s)、mailto 与纯锚点跳过。
"""

import re
import sys
import urllib.parse
from pathlib import Path


def main() -> int:
    root = Path(sys.argv[1] if len(sys.argv) > 1 else ".").resolve()
    files = [
        root / "README.md",
        root / "AGENTS.md",
        *sorted((root / "docs").glob("*.md")),
    ]

    missing = []
    for f in files:
        if not f.is_file():
            continue
        text = f.read_text(encoding="utf-8")
        for match in re.finditer(r'\]\(([^)\s]+)(?:\s+"[^"]*")?\)', text):
            target = match.group(1)
            if target.startswith(("http://", "https://", "mailto:", "#")):
                continue
            target = target.split("#", 1)[0]
            if not target:
                continue
            path = (f.parent / urllib.parse.unquote(target)).resolve()
            if not path.exists():
                missing.append(f"{f.relative_to(root)}: {target}")

    if missing:
        print("失效的 Markdown 链接：")
        print("\n".join(f"  {item}" for item in missing))
        return 1

    print(f"检查 {len(files)} 个文档，未发现失效链接。")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())