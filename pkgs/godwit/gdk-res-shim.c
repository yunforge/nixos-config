/*
 * Godwit 的正文空白来自 mygo v0.10.0（Godwit 1.43.0 仍锁这个版本）在 Linux
 * 上用 GDK 报告的屏幕 DPI 计算页面缩放。WebKitGTK 2.50+ 把
 * gdk_screen_get_resolution() / 96 当作页面缩放；Wayland 会话没有文字缩放
 * 设置时 GDK 返回 -1（也见过 0/1/2），WebKit 于是得到负的 viewport，正文页
 * 从不布局（WebKit bug 332681，mygo issue #2175）。
 *
 * mygo v0.11.0 起在首次初始化 WebKit 时把小于 48 的分辨率改成 96，Godwit
 * 尚未升级依赖。这里用 LD_PRELOAD 覆盖同一个符号：WebKitGTK 与 mygo 都会
 * 拿到合法值，效果等同于升级 mygo，且不必重编译 Godwit。
 *
 * ⚠️ 返回类型必须是 gdouble（GTK3 签名）：
 *     gdouble gdk_screen_get_resolution (GdkScreen *screen);
 * 返回 int 只会写 eax，而调用方从 xmm0 读结果，拿到的是残留垃圾值——这正是
 * 之前「固定 96」却没有效果的原因。合法值（>= 48）原样返回，保留 HiDPI 设置。
 *
 * 不 include gtk 头文件：只需要 ABI 兼容的函数签名，避免把 GTK 开发库拖进
 * 构建闭包。
 */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <stddef.h>

typedef struct _GdkScreen GdkScreen;
typedef double (*get_resolution_fn) (GdkScreen *screen);

static get_resolution_fn real_get_resolution;

double
gdk_screen_get_resolution (GdkScreen *screen)
{
  double resolution;

  if (real_get_resolution == NULL)
    real_get_resolution =
      (get_resolution_fn) dlsym (RTLD_NEXT, "gdk_screen_get_resolution");

  resolution = real_get_resolution != NULL
                 ? real_get_resolution (screen)
                 : 96.0;

  /* 低于 48 的值是未设置（-1/0）或会话启动瞬间的非法值，与 mygo v0.11 一致。 */
  return resolution >= 48.0 ? resolution : 96.0;
}
