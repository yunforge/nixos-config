#!/usr/bin/env python3
"""按 FlClash 的 GEOSITE.dat 生成 Zen 分流 PAC（幂等）。

Gecko 在 Linux 使用系统代理时会读取会话的 http_proxy/https_proxy，把全部站点
先送到本机 FlClash。FlClash 规则虽已把国内域名分流直连，但浏览器侧仍是全量走
代理。本脚本把 GEOSITE 的 CN / PRIVATE 域名集导出为 PAC：命中 DIRECT，其余走
FlClash mixed-port。

GEOSITE.dat 由 FlClash 核心自动更新；HM 激活与每小时 systemd timer 会重跑本脚本，
内容未变化时不改写文件。
"""

import argparse
import json
import os
import sys
from pathlib import Path

# 与 FlClash 覆写脚本 cn-direct.js 使用的规则保持一致，避免浏览器和内核分流不一致。
CATEGORIES = ("CN", "PRIVATE")


def read_varint(data: bytes, offset: int) -> tuple[int, int]:
    result = 0
    shift = 0
    while True:
        if offset >= len(data):
            raise ValueError("truncated varint")
        byte = data[offset]
        offset += 1
        result |= (byte & 0x7F) << shift
        if not byte & 0x80:
            return result, offset
        shift += 7
        if shift > 70:
            raise ValueError("varint too long")


def fields(data: bytes):
    offset = 0
    while offset < len(data):
        tag, offset = read_varint(data, offset)
        field_no, wire_type = tag >> 3, tag & 0x7
        if wire_type == 0:
            value, offset = read_varint(data, offset)
        elif wire_type == 1:
            value = data[offset : offset + 8]
            offset += 8
        elif wire_type == 2:
            length, offset = read_varint(data, offset)
            value = data[offset : offset + length]
            offset += length
        elif wire_type == 5:
            value = data[offset : offset + 4]
            offset += 4
        else:
            raise ValueError(f"unsupported protobuf wire type {wire_type}")
        if offset > len(data):
            raise ValueError("truncated field")
        yield field_no, wire_type, value


def parse_categories(data: bytes) -> dict[str, list[tuple[int, str]]]:
    """解析 v2ray / mihomo geosite.dat（GeoSiteList -> GeoSite -> Domain）。"""
    sites: dict[str, list[tuple[int, str]]] = {}
    for field_no, wire_type, site in fields(data):
        if field_no != 1 or wire_type != 2:
            continue
        code = ""
        entries: list[tuple[int, str]] = []
        for f, w, value in fields(site):
            if f == 1 and w == 2:
                code = value.decode("ascii")
            elif f == 2 and w == 2:
                kind = 0
                domain = ""
                for df, dw, dvalue in fields(value):
                    if df == 1 and dw == 0:
                        kind = dvalue
                    elif df == 2 and dw == 2:
                        domain = dvalue.decode("utf-8")
                if domain:
                    entries.append((kind, domain))
        if code:
            sites[code.upper()] = entries
    return sites


def collect_rules(sites: dict[str, list[tuple[int, str]]]):
    suffixes: set[str] = set()
    exact: set[str] = set()
    keywords: set[str] = set()
    regexes: set[str] = set()

    for category in CATEGORIES:
        for kind, raw in sites.get(category, []):
            value = raw.strip()
            if not value:
                continue
            if kind == 0:
                keywords.add(value.lower())
            elif kind == 1:
                regexes.add(value)
            elif kind == 2:
                domain = value.strip(".").lower()
                if domain:
                    suffixes.add(domain)
            elif kind == 3:
                domain = value.strip(".").lower()
                if domain:
                    exact.add(domain)

    # 去掉已被更短后缀覆盖的条目，减少 PAC 体积；域名集合语义不变。
    minimal_suffixes = sorted(
        domain
        for domain in suffixes
        if not any(
            ".".join(domain.split(".")[i:]) in suffixes for i in range(1, len(domain.split(".")))
        )
    )
    covered_exact = {
        domain
        for domain in exact
        if domain in suffixes
        or any(
            ".".join(domain.split(".")[i:]) in suffixes
            for i in range(1, len(domain.split(".")))
        )
    }
    return (
        minimal_suffixes,
        sorted(exact - covered_exact),
        sorted(keywords),
        sorted(regexes),
    )


PAC_TEMPLATE = """// 由 FlClash GEOSITE.dat（CN + PRIVATE）自动生成，请勿手工修改。
var SUFFIX = __SUFFIX__;
var FULL = __FULL__;
var KEYWORD = __KEYWORD__;
var REGEX = __REGEX__;
var D = Object.create(null);
for (var i = 0; i < SUFFIX.length; i++) D[SUFFIX[i]] = 1;
var E = Object.create(null);
for (var i = 0; i < FULL.length; i++) E[FULL[i]] = 1;
var R = [];
for (var i = 0; i < REGEX.length; i++) {
  try { R.push(new RegExp(REGEX[i])); } catch (e) {}
}
function isDirectHost(host) {
  if (host === 'localhost' || host === 'local.domain') return true;
  var dot = host.lastIndexOf('.');
  if (dot !== -1) {
    var tld = host.slice(dot + 1);
    if (tld === 'local' || tld === 'lan') return true;
  }
  if (host === 'ts.net' || (host.length > 7 && host.slice(-7) === '.ts.net')) return true;
  if (host.indexOf(':') !== -1) {
    return host === '::1' || host.slice(0, 2) === 'fc' || host.slice(0, 2) === 'fd'
      || host.slice(0, 4) === 'fe80';
  }
  var m = /^(\\d{1,3})\\.(\\d{1,3})\\.(\\d{1,3})\\.(\\d{1,3})$/.exec(host);
  if (!m) return false;
  var a = Number(m[1]), b = Number(m[2]);
  return a === 127 || a === 10
    || (a === 172 && b >= 16 && b <= 31)
    || (a === 192 && b === 168)
    || (a === 169 && b === 254)
    || (a === 100 && b >= 64 && b <= 127);
}
function FindProxyForURL(url, host) {
  host = host.toLowerCase();
  if (host.length > 1 && host.charAt(host.length - 1) === '.') {
    host = host.slice(0, -1);
  }
  if (isDirectHost(host)) return 'DIRECT';
  if (E[host]) return 'DIRECT';
  var pos = host.indexOf('.');
  while (pos !== -1) {
    if (D[host.slice(pos + 1)]) return 'DIRECT';
    pos = host.indexOf('.', pos + 1);
  }
  if (D[host]) return 'DIRECT';
  for (var i = 0; i < KEYWORD.length; i++) {
    if (host.indexOf(KEYWORD[i]) !== -1) return 'DIRECT';
  }
  for (var i = 0; i < R.length; i++) {
    if (R[i].test(host)) return 'DIRECT';
  }
  return 'PROXY __PROXY__';
}
"""


def js_array(values: list[str]) -> str:
    return json.dumps(values, ensure_ascii=True, separators=(",", ":"))


def render_pac(sites: dict[str, list[tuple[int, str]]], proxy: str) -> tuple[str, int]:
    suffixes, exact, keywords, regexes = collect_rules(sites)
    pac = (
        PAC_TEMPLATE.replace("__SUFFIX__", js_array(suffixes))
        .replace("__FULL__", js_array(exact))
        .replace("__KEYWORD__", js_array(keywords))
        .replace("__REGEX__", js_array(regexes))
        .replace("__PROXY__", proxy)
    )
    return pac, len(suffixes) + len(exact)


def write_if_changed(path: Path, text: str) -> bool:
    path.parent.mkdir(parents=True, exist_ok=True)
    if path.exists() and path.read_text(encoding="utf-8") == text:
        return False
    tmp = path.with_name(f".{path.name}.tmp{os.getpid()}")
    tmp.write_text(text, encoding="utf-8")
    os.chmod(tmp, 0o644)
    os.replace(tmp, path)
    return True


def main() -> int:
    data_home = Path(
        os.environ.get("XDG_DATA_HOME") or os.path.join(os.path.expanduser("~"), ".local", "share")
    )
    config_home = Path(
        os.environ.get("XDG_CONFIG_HOME") or os.path.join(os.path.expanduser("~"), ".config")
    )
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--geosite",
        type=Path,
        default=data_home / "com.follow.clash" / "GEOSITE.dat",
        help="FlClash 的 GEOSITE.dat 路径",
    )
    parser.add_argument(
        "--output",
        type=Path,
        default=config_home / "zen" / "zen-cn-direct.pac",
        help="输出的 PAC 文件路径",
    )
    parser.add_argument(
        "--proxy",
        default="127.0.0.1:7897",
        help="未命中直连规则时使用的代理地址（host:port）",
    )
    args = parser.parse_args()

    if not args.geosite.exists():
        print(
            f"zen-pac: 未找到 {args.geosite}，跳过（FlClash 首次拉取 Geo 库后再试）",
            file=sys.stderr,
        )
        return 0

    pac, direct_count = render_pac(parse_categories(args.geosite.read_bytes()), args.proxy)
    if write_if_changed(args.output, pac):
        print(f"zen-pac: 已生成 {args.output}（{direct_count} 条国内域名，{len(pac)} 字节）")
    else:
        print(f"zen-pac: {args.output} 已是最新")
    return 0


if __name__ == "__main__":
    sys.exit(main())
