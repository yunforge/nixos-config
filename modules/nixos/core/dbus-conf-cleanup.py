#!/usr/bin/env python3
"""裁剪 NixOS makeDBusConf 产物中的冗余 <servicedir>。

背景（见 docs/quirks.md「D-Bus 重复服务注册日志」）：
- NixOS 的 services.dbus.packages 默认包含 system.path，各服务模块还会重复
  追加同一个包（portal/keyring 等），生成的 session.conf / system.conf 因此
  把同一个包目录乃至 system-path 列了多遍。
- 会话总线配置保留了 <standard_session_servicedirs/>，会按 XDG_DATA_DIRS 再
  扫描 /run/current-system/sw/share（即 system-path）与用户 profile。

本脚本只调整 <servicedir>：去重，并去掉服务文件已全部由 system-path 提供的
包目录；会话总线额外去掉 system-path 本身（由标准 XDG 目录覆盖）。策略用的
<includedir> 原样保留（含重复项与顺序），避免改变 D-Bus 权限规则的应用顺序。

用法：cleanup.py <src-dbus-1-dir> <dst-dbus-1-dir>
"""

import os
import re
import sys

SERVICEDIR_RE = re.compile(r"<servicedir>([^<]*)</servicedir>")
INCLUDEDIR_RE = re.compile(r"<includedir>([^<]*)</includedir>")


def service_files(path):
    """返回目录中的 .service 文件 -> realpath 映射；目录不存在时返回空映射。"""
    if not os.path.isdir(path):
        return {}
    files = {}
    for name in sorted(os.listdir(path)):
        if name.endswith(".service"):
            files[name] = os.path.realpath(os.path.join(path, name))
    return files


def clean_conf(in_path, out_path, kind, is_session):
    with open(in_path, encoding="utf-8") as f:
        data = f.read()
    if "</busconfig>" not in data:
        raise SystemExit(f"{in_path}: 不是预期的 dbus 配置文件")

    suffix = "/share/dbus-1/" + kind
    entries = []
    for full in SERVICEDIR_RE.findall(data):
        root = full[: -len(suffix)] if full.endswith(suffix) else None
        entries.append((full, root))

    # NixOS 的 config.system.path 派生名以 -system-path 结尾，它聚合了所有
    # environment.systemPackages 的 share/dbus-1 与 etc/dbus-1 文件。
    system_path_roots = {
        root
        for _, root in entries
        if root is not None and os.path.basename(root).endswith("-system-path")
    }
    system_path_files = {}
    for root in system_path_roots:
        system_path_files.update(service_files(os.path.join(root, "share", "dbus-1", kind)))

    kept_services = []
    seen_services = set()
    for full, root in entries:
        if full in seen_services:
            continue
        seen_services.add(full)
        if root is None:
            # 非 NixOS 标准布局的条目：原样保留。
            kept_services.append(full)
            continue

        files = service_files(os.path.join(root, "share", "dbus-1", kind))
        if not files:
            # 目录不存在或没有 .service 文件：留着也激活不了任何服务。
            continue

        if is_session and root in system_path_roots:
            # 会话总线通过 <standard_session_servicedirs/> 扫描 XDG_DATA_DIRS，
            # NixOS 的 PAM 会话环境里 XDG_DATA_DIRS 一定含
            # /run/current-system/sw/share（即 system-path）。
            continue

        if root not in system_path_roots and system_path_files and all(
            system_path_files.get(name) == realpath for name, realpath in files.items()
        ):
            # 该目录提供的每个服务文件都已由 system-path 原样提供。
            continue

        kept_services.append(full)

    # 原样保留所有 <includedir>（不去重、不改顺序）：重复 include 无害，
    # 而调整多个策略目录的应用顺序可能改变 D-Bus 权限规则的优先级。
    includes = INCLUDEDIR_RE.findall(data)

    body = SERVICEDIR_RE.sub("", data)
    body = INCLUDEDIR_RE.sub("", body)
    tags = "".join(f"<servicedir>{s}</servicedir>" for s in kept_services)
    tags += "".join(f"<includedir>{i}</includedir>" for i in includes)
    body = body.replace("</busconfig>", tags + "</busconfig>", 1)

    with open(out_path, "w", encoding="utf-8") as f:
        f.write(body)


def main():
    if len(sys.argv) != 3:
        raise SystemExit("用法: cleanup.py <src-dbus-1-dir> <dst-dbus-1-dir>")
    src, dst = sys.argv[1], sys.argv[2]
    os.makedirs(dst, exist_ok=True)
    clean_conf(
        os.path.join(src, "session.conf"),
        os.path.join(dst, "session.conf"),
        kind="services",
        is_session=True,
    )
    clean_conf(
        os.path.join(src, "system.conf"),
        os.path.join(dst, "system.conf"),
        kind="system-services",
        is_session=False,
    )


if __name__ == "__main__":
    main()
