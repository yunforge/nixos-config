# 通讯工具
{
  config,
  pkgs,
  myLib,
  ...
}:
let

  # 微信内嵌 Chromium 按 XCURSOR_SIZE（物理像素）选光标位图，不乘设备缩放比。
  # 非 niri 会话设为 36，与桌面/欧陆一致；niri 会按输出缩放 satellite 转发的
  # 光标，沿用 cursor.kdl 导出的 24。根因见 docs/quirks.md。
  #
  # 字体：微信 Qt5 主进程处理可变字体 Noto 的 named-instance 时有误，会落到
  # wght=100（Thin），且 PingFang 渲染偏细。这里让其使用静态版 Noto Sans CJK，
  # 使输入框与聊天记录字重一致。根因与验证见 docs/quirks.md。
  wechat-fonts-conf = pkgs.writeText "wechat-fonts.conf" ''
    <?xml version="1.0"?>
    <!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
    <fontconfig>
      <include ignore_missing="yes">/etc/fonts/fonts.conf</include>
      <dir>${pkgs.noto-fonts-cjk-sans-static}/share/fonts/opentype/noto-cjk</dir>
      <selectfont>
        <rejectfont>
          <glob>${pkgs.noto-fonts-cjk-sans}/*</glob>
          <glob>${pkgs.pingfang-sc}/*</glob>
        </rejectfont>
      </selectfont>
    </fontconfig>
  '';
  wechat-scaled = myLib.wrapQtXWayland {
    inherit pkgs;
    pkg = pkgs.wechat;
    extraWrapArgs = ''
      --run 'if [ "''${XDG_CURRENT_DESKTOP:-}" != niri ]; then export XCURSOR_SIZE=36; fi' \
      --set FONTCONFIG_FILE "${wechat-fonts-conf}"
    '';
  };
in
myLib.guiAppModule config "communication" "启用通讯工具" {
  home.packages = with pkgs; [
    discord
    telegram-desktop
    godwit # AI 邮件客户端（自维护包，见 pkgs/godwit）
    wechat-scaled # 微信
    wemeet # 腾讯会议
    qq
  ];
}
