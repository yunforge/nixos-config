# WhiteSur-kde（vinceliuice，macOS Big Sur 风格）
#
# nixpkgs 的 `whitesur-kde` 钉在旧源码快照，缺少 Plasma 6 注销界面
# （`plasma/look-and-feel/*/contents/logout`）。这里只把 `src` 换成包含该目录的
# 提交，其余打包步骤沿用 nixpkgs：`install.sh` 装外观组件，`sddm/install.sh`
# 装登录主题。
#
# 不追 master：只取刚好带上 logout 的最小提交，避免把无关的桌面上游改动一起
# 带进来。升级时确认目标提交仍包含
# `plasma/look-and-feel/com.github.vinceliuice.WhiteSur{,-dark}/contents/logout`。
{
  lib,
  whitesur-kde,
  fetchFromGitHub,
}:

whitesur-kde.overrideAttrs (old: {
  version = "unstable-2026-08-07";

  src = fetchFromGitHub {
    owner = "vinceliuice";
    repo = "WhiteSur-kde";
    rev = "cf4df59ce91004f7ea39358b1b8ff917d5c329f7";
    hash = "sha256-Fi2zffRhTPd07jTe3YgGkgFK4wjPv+Vq0iljWxLQDBU=";
  };

  meta = (old.meta or { }) // {
    description = "MacOS Big Sur like theme for KDE Plasma";
    homepage = "https://github.com/vinceliuice/WhiteSur-kde";
    license = lib.licenses.gpl3Plus;
  };
})
