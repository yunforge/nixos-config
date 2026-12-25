#!/usr/bin/env python3
"""把 WhiteSur-opaque 的 1x decoration.svg 圆角路径改成直角。

KWin 6.8 的 Aurorae v2 直接加载主题目录下的 decoration.svg，并用 KSvg 按窗口
缩放渲染，不会自动选择 WhiteSur-opaque_x* 变体。上游 opaque 四角是 12px 圆角，
sharp 变体也只把底部两角改成直角，故这里直接替换 SVG 中的圆角路径。

用法：square-corners.py <decoration.svg>
"""

import os
import sys

# (圆角路径 d 值, 直角路径 d 值, 在 SVG 中的预期出现次数)
REPLACEMENTS = [
    # decoration-inactive-topleft：阴影、白色圆角块、高光、暗边
    ("m260 180.06v51h41v-18c0-6.648 5.352-12 12-12h17v-21z",
     "m260 180.06v51h70v-51z", 1),
    ("m453 86c-6.648 0-12 5.352-12 12v18h29v-30z",
     "m441 86h29v30h-29z", 1),
    ("m453 86c-6.648 0-12 5.352-12 12v1c0-6.648 5.352-12 12-12h17v-1z",
     "m441 86h29v1h-28v11h-1z", 1),
    ("m453 79c-7.202 0-13 5.798-13 13v18h1v-18c0-6.648 5.352-12 12-12h17v-1z",
     "m440 79h30v1h-29v30h-1z", 1),
    # decoration-bottomleft：白色圆角块、阴影（L 形，避免盖住窗口角）、暗边
    ("m81 196c0 6.648 5.352 12 12 12h17v-12z",
     "m81 196h29v12h-29z", 1),
    ("m40 195.99v78.998h70v-66.993h-17c-6.648 0-12-5.3576-12-12.006z",
     "m40 195.99v78.998h70v-66.993h-29v-12.006h-41z", 1),
    ("m80 196c0 7.202 5.798 13 13 13h17v-1h-17c-6.648 0-12-5.352-12-12z",
     "m80 196h1v13h29v-1h-30z", 1),
    # decoration-inactive-bottomleft 的白色圆角块（mask-bottomleft 共用同一 d 值）
    ("m441 196c0 6.648 5.352 12 12 12h17v-12z",
     "m441 196h29v12h-29z", 2),
    # decoration-inactive-bottomleft：阴影与暗边
    ("m260 300.81v79.054h70v-67.045h-17c-6.648 0-12-5.3558-12-12.008z",
     "m260 300.81v79.054h70v-67.045h-29v-12.008h-41z", 1),
    ("m440 196c0 7.202 5.798 13 13 13h14l3-1e-5v-0.99999h-17c-6.648 0-12-5.352-12-12z",
     "m440 196h1v12h29v1h-30z", 1),
    # decoration-topleft：阴影、白色圆角块、高光、暗边
    ("m495 180.06v51h-41v-18c0-6.648-5.352-12-12-12h-17v-21z",
     "m495 180.06v51h-70v-51z", 1),
    ("m93 86c-6.648 0-12 5.352-12 12v18h29v-30z",
     "m81 86h29v30h-29z", 1),
    ("m93 80c-6.648 0-12 5.352-12 12v0.59961c0-6.4264 5.352-11.6 12-11.6h17v-1z",
     "m81 80h29v1h-28v11h-1z", 1),
    ("m93 85c-7.202 0-13 5.798-13 13v18h1v-18c0-6.648 5.352-12 12-12h17v-1z",
     "m80 85h30v1h-29v30h-1z", 1),
    # mask-topleft 的窗口角形状（mask-bottomleft 已由上面的共用替换覆盖）
    ("m313 201.06c-6.648 0-12 5.352-12 12v18h29v-30z",
     "m301 201.06h29v30h-29z", 1),
]


def main() -> None:
    if len(sys.argv) != 2:
        raise SystemExit("usage: square-corners.py <decoration.svg>")

    path = sys.argv[1]
    with open(path, encoding="utf-8") as f:
        svg = f.read()

    for old, new, expected in REPLACEMENTS:
        old_attr = f'd="{old}"'
        actual = svg.count(old_attr)
        if actual != expected:
            raise SystemExit(
                f"{path}: expected {expected} occurrence(s) of {old_attr}, found {actual}"
            )
        svg = svg.replace(old_attr, f'd="{new}"')

    # 主题包里的文件继承自只读的 Nix store 源文件，写回前先加写权限。
    os.chmod(path, 0o644)
    with open(path, "w", encoding="utf-8") as f:
        f.write(svg)


if __name__ == "__main__":
    main()
