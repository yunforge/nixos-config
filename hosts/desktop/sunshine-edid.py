#!/usr/bin/env python3
# 生成 Sunshine/Moonlight 虚拟平板输出的合成 EDID（2800x1752@120）。
#
# 为什么用 CVT-RBv2：EDID 详细时序的像素时钟字段是 16 位、单位 10 kHz，
# 上限 655.35 MHz；2800x1752@120 若用普通 CVT（Hblank 160）需要约 659 MHz，
# 会溢出。CVT-RBv2 的 Hblank 80 / Vblank 460us 把像素时钟压到 641.09 MHz。
# 校验：edid-decode --check 必须 PASS（见 sunshine.nix 的构建检查）。
import struct
import sys

WIDTH = 2800
HEIGHT = 1752
HFRONT, HSYNC, HBACK = 8, 32, 40
VFRONT, VSYNC, VBACK = 3, 5, 95
PIXEL_CLOCK_10KHZ = 64109  # 641.09 MHz

assert PIXEL_CLOCK_10KHZ < 0x10000
assert WIDTH < 0x1000 and HEIGHT < 0x1000
assert HFRONT + HSYNC + HBACK < 0x1000
assert VFRONT + VSYNC + VBACK < 0x1000


def manufacturer_id(name: str) -> int:
    return (
        ((ord(name[0]) - ord("@")) << 10)
        | ((ord(name[1]) - ord("@")) << 5)
        | (ord(name[2]) - ord("@"))
    )


def text_descriptor(tag: int, text: str) -> bytes:
    desc = bytearray(18)
    desc[0:5] = bytes([0, 0, 0, tag, 0])
    raw = text.encode("ascii")[:13]
    desc[5 : 5 + len(raw)] = raw
    if len(raw) < 13:
        desc[5 + len(raw)] = 0x0A
        desc[6 + len(raw) :] = b" " * (12 - len(raw))
    return bytes(desc)


edid = bytearray(128)
edid[0:8] = bytes([0x00, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0x00])
struct.pack_into(">H", edid, 8, manufacturer_id("SUN"))
struct.pack_into("<H", edid, 10, 0x0001)  # product code
struct.pack_into("<I", edid, 12, 0)  # serial
edid[16] = 1  # week
edid[17] = 2026 - 1990
edid[18] = 1  # EDID 1.4
edid[19] = 4
edid[20] = 0xA5  # digital, 8 bpc, DisplayPort
edid[21] = 0  # image size undefined
edid[22] = 0
edid[23] = 120  # gamma 2.2
edid[24] = 0x07  # sRGB, preferred timing, continuous frequencies

# sRGB chromaticity (10-bit coordinates)
coords = {
    "rx": 655,
    "ry": 338,
    "gx": 307,
    "gy": 614,
    "bx": 154,
    "by": 61,
    "wx": 320,
    "wy": 337,
}
edid[25] = (
    ((coords["rx"] & 3) << 6)
    | ((coords["ry"] & 3) << 4)
    | ((coords["gx"] & 3) << 2)
    | (coords["gy"] & 3)
)
edid[26] = (
    ((coords["bx"] & 3) << 6)
    | ((coords["by"] & 3) << 4)
    | ((coords["wx"] & 3) << 2)
    | (coords["wy"] & 3)
)
for offset, key in enumerate(("rx", "ry", "gx", "gy", "bx", "by", "wx", "wy")):
    edid[27 + offset] = coords[key] >> 2

edid[35:38] = bytes([0, 0, 0])  # established timings
edid[38:54] = bytes([0x01, 0x01] * 8)  # unused standard timings

# Detailed timing descriptor 1 (preferred mode)
hblank = HFRONT + HSYNC + HBACK
vblank = VFRONT + VSYNC + VBACK
dtd = bytearray(18)
struct.pack_into("<H", dtd, 0, PIXEL_CLOCK_10KHZ)
dtd[2] = WIDTH & 0xFF
dtd[3] = hblank & 0xFF
dtd[4] = ((WIDTH >> 8) << 4) | ((hblank >> 8) & 0x0F)
dtd[5] = HEIGHT & 0xFF
dtd[6] = vblank & 0xFF
dtd[7] = ((HEIGHT >> 8) << 4) | ((vblank >> 8) & 0x0F)
dtd[8] = HFRONT & 0xFF
dtd[9] = HSYNC & 0xFF
dtd[10] = ((VFRONT & 0x0F) << 4) | (VSYNC & 0x0F)
dtd[11] = (
    (((HFRONT >> 8) & 0x03) << 6)
    | (((HSYNC >> 8) & 0x03) << 4)
    | (((VFRONT >> 4) & 0x03) << 2)
    | ((VSYNC >> 4) & 0x03)
)
dtd[12] = 0  # horizontal image size
dtd[13] = 0  # vertical image size
dtd[14] = 0
dtd[15] = 0  # horizontal border
dtd[16] = 0  # vertical border
dtd[17] = 0x1A  # digital separate sync, +hsync -vsync
edid[54:72] = dtd

edid[72:90] = text_descriptor(0xFC, "Sunshine")
# Range limits: 119-121 Hz, 222-223 kHz, 650 MHz max; range-limits-only (no GTF).
edid[90:108] = bytes(
    [0, 0, 0, 0xFD, 0, 119, 121, 222, 223, 65, 0x01, 0x0A] + [0x20] * 6
)
edid[108:126] = bytes([0, 0, 0, 0x10, 0] + [0] * 13)  # dummy descriptor
edid[126] = 0  # no extension blocks
edid[127] = (-sum(edid[:127])) & 0xFF

assert len(edid) == 128
assert sum(edid) & 0xFF == 0
sys.stdout.buffer.write(edid)
