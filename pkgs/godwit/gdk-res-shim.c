/*
 * Godwit 的正文空白来自 mygo v0.10.0（Godwit 1.43.0 仍锁这个版本）在 Linux
 * 上用 GDK 报告的屏幕 DPI 计算设备缩放。NixOS 下 gdk_screen_get_resolution()
 * 可能返回 0/1/2，WebKitGTK 由此得到负的 deviceScaleFactor，正文页从未布局。
 *
 * mygo v0.11.0 起在首次初始化 WebKit 时把非法分辨率改成 96，但 Godwit 尚未
 * 升级依赖。这里用 LD_PRELOAD 覆盖同一个符号：所有调用方（mygo 与
 * WebKitGTK）都拿到 96，效果等同于升级 mygo，且不必重编译 Godwit。
 *
 * 不 include 头文件：只需要 ABI 兼容的函数签名（GdkScreen* -> int），
 * 避免把 GTK 开发库拖进构建闭包。
 */
typedef struct _GdkScreen GdkScreen;

int
gdk_screen_get_resolution(GdkScreen *screen)
{
  (void) screen;
  return 96;
}
