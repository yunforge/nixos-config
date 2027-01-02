#!/usr/bin/env python3
"""把 FlClash 国内直连覆写脚本与 Geo 自动更新写入用户数据目录（幂等）。

FlClash 的数据目录（~/.local/share/com.follow.clash）是应用运行时状态，
无法由 Home Manager 直接管理；flclash.service 启动前与 HM 激活时执行本脚本：

1. 写入 scripts/<id>.js 覆写脚本，并在 profiles 表把非 custom 订阅的
   script_id 指向它（extend_type 同步为 script）；
2. 把 shared_preferences.json 里的 patchClashConfig.geo-auto-update 置为 true，
   让核心按 geo-update-interval 自动更新 GEOIP.metadb / GEOSITE.dat。

脚本必须通过 --script 传入覆写脚本路径；数据库不存在（FlClash 从未启动）时跳过。
"""

import argparse
import json
import os
import sqlite3
import sys
import time
from pathlib import Path

# 固定脚本 id：与 FlClash 的 snowflake 一样是整数，避开时间戳量级即可避免冲突
SCRIPT_ID = 202701020000000001
SCRIPT_LABEL = "国内域名直连（GEOSITE）"


def data_dir() -> Path:
    base = os.environ.get("XDG_DATA_HOME") or os.path.join(os.path.expanduser("~"), ".local", "share")
    return Path(base) / "com.follow.clash"


def write_if_changed(path: Path, text: str, mode: int | None = None) -> bool:
    path.parent.mkdir(parents=True, exist_ok=True)
    if path.exists() and path.read_text(encoding="utf-8") == text:
        return False
    tmp = path.with_name(f".{path.name}.tmp{os.getpid()}")
    tmp.write_text(text, encoding="utf-8")
    if mode is not None:
        os.chmod(tmp, mode)
    os.replace(tmp, path)
    return True


def seed_script(root: Path, script_text: str) -> bool:
    script_file = root / "scripts" / f"{SCRIPT_ID}.js"
    return write_if_changed(script_file, script_text, 0o644)


def seed_database(db_path: Path) -> list[str]:
    changes = []
    con = sqlite3.connect(db_path, timeout=5)
    try:
        con.execute("PRAGMA busy_timeout = 5000")
        row = con.execute("SELECT label FROM scripts WHERE id = ?", (SCRIPT_ID,)).fetchone()
        with con:
            if row is None:
                con.execute(
                    'INSERT INTO scripts (id, label, last_update_time, url, "order") '
                    "VALUES (?, ?, ?, NULL, NULL)",
                    (SCRIPT_ID, SCRIPT_LABEL, int(time.time())),
                )
                changes.append("注册覆写脚本")
            elif row[0] != SCRIPT_LABEL:
                con.execute("UPDATE scripts SET label = ? WHERE id = ?", (SCRIPT_LABEL, SCRIPT_ID))
                changes.append("更新覆写脚本名称")
            # 只接管未绑定或已绑定本脚本的订阅；用户在界面里手动选了别的脚本则尊重
            cur = con.execute(
                "UPDATE profiles SET script_id = ?, extend_type = 'script' "
                "WHERE type != 'custom' AND (script_id IS NULL OR script_id = ?) "
                "AND (script_id IS NULL OR extend_type != 'script')",
                (SCRIPT_ID, SCRIPT_ID),
            )
            if cur.rowcount:
                changes.append(f"绑定订阅覆写脚本（{cur.rowcount} 个）")
        return changes
    finally:
        con.close()


def seed_preferences(pref_path: Path) -> bool:
    if not pref_path.exists():
        return False
    raw = json.loads(pref_path.read_text(encoding="utf-8"))
    config = json.loads(raw["flutter.config"])
    patch = config.setdefault("patchClashConfig", {})
    if patch.get("geo-auto-update") is True:
        return False
    patch["geo-auto-update"] = True
    raw["flutter.config"] = json.dumps(config, ensure_ascii=False, separators=(",", ":"))
    mode = os.stat(pref_path).st_mode & 0o777
    return write_if_changed(
        pref_path,
        json.dumps(raw, ensure_ascii=False, separators=(",", ":")),
        mode,
    )


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--script", required=True, help="覆写脚本（cn-direct.js）路径")
    args = parser.parse_args()

    root = data_dir()
    db_path = root / "database.sqlite"
    if not db_path.exists():
        print(
            f"flclash-seed: 未找到 {db_path}，跳过（FlClash 首次启动后再重启服务生效）",
            file=sys.stderr,
        )
        return 0

    script_text = Path(args.script).read_text(encoding="utf-8")
    changes = []
    if seed_script(root, script_text):
        changes.append("写入覆写脚本")
    changes.extend(seed_database(db_path))
    if seed_preferences(root / "shared_preferences.json"):
        changes.append("开启 Geo 自动更新")
    print("flclash-seed: " + ("、".join(changes) if changes else "已是最新"))
    return 0


if __name__ == "__main__":
    sys.exit(main())
