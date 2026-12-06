# 显示器 EDID 首读失败自愈：给连接器注入本屏完整 EDID，避免冷上电后分辨率塌陷
#
# 现象：显示器长时间断电再上电，桌面内容变得巨大（4K 屏 2026-09-15/17/18/21/25、09-26
# 多次复现；24" 屏 2026-10-31 早上开机同样塌陷）。此时 niri 里连接器身份是
# "Nvidia 0x0000 Unknown"，模式列表只剩 640x480，叠加 outputs.kdl 的 scale 1.5 →
# 逻辑 426x320，只能重启或重插线恢复。
#
# 根因（nvidia-drm 源码 + 内核 DRM 源码 + 2026-09-26 实测）：
#   1. 该屏冷上电时序是"DP 接收端先起来（1~3s 内就拉高 HPD）、scaler/EDID 后起来"。
#      NVIDIA 驱动在 HPD 边沿立刻取一次 EDID，拿到的是合成 stub（mfg "NVD"、product
#      0x0000、无详细时序、校验和有效），并连同显示对象一起缓存在 RM 里。
#   2. RM 的显示对象只在新 HPD 边沿或驱动重新加载时重建。`echo detect > status` 只做
#      free(nv_connector->edid) + 再问一次 RM，而后者拿的是 pDetectParams->handle =
#      nv_encoder->hDisplay 指向的既有显示对象，回的还是同一份 stub。2026-09-26 实测：
#      detect 每 2s 打满 10 分钟、外加两轮 force=off（enabled 真的变 disabled、链路真断）
#      + detect，模式列表始终是 640x480；同一时间 ddcutil 直读 I2C 已能读出本屏 EDID。
#      旧版自愈（detect 轮询 + off/detect 重训）因此不可能生效——不是"等得不够久"。
#   3. 4K 屏 EDID 本身也不可靠：同一台显示器、正在跑 4K150 的同时，i2c 直读它的块 2 却
#      回一份 base block（最高 4K60、没有 DisplayID）。也就是说 EDID 内容不一定代表面板
#      此刻的能力，只是固件选错了 bank，不能拿"直读到什么"当作面板能否上 4K150 的依据。
#   4. 试过让显示器自己重初始化来产生新 HPD 边沿：4K 屏拒绝 VCP D6=0x04（DDCRC_VERIFY，
#      HPD 从不撤销），硬关机 0x05 又会让 DDC 一起失效、只能人工按电源键；源侧 force=off
#      同样不会撤销 sink 的 HPD。这条路不适合做成自动自愈。
#
# 修复思路：既然唯一可靠的是"在内核侧给连接器一份正确 EDID"，就用 DRM 自带的 EDID override
# （连接器 debugfs 的 edid_override，写二进制 EDID，写 "reset" 撤销）：
#   - 内核 7.2 起 drm_helper_probe_single_connector_modes() 不再因为 override 存在就跳过
#     detect，所以连接器状态仍由 RM 按真实 HPD 汇报——显示器断电/拔线照样能感知，不会
#     变成 drm.edid_firmware 那种"连接器永远 connected、关电也不复位"的黑屏。
#   - nvidia-drm 每次 detect 都会调 drm_edid_override_connector_update()，把 override 塞进
#     NvKmsKapiDynamicDisplayParams（overrideEdid=NV_TRUE）交给 RM，于是 RM 的模式列表就
#     来自我们给的 EDID，niri 能重新选回本屏原生模式。
#   - 只在检出 stub、且显示器 MCU 已就绪（DDC 能应答）时才注入，避免冷启动早期把原生模式
#     塞给还没起来的面板；连接器一旦断开就把 override 复位，下次上电仍从真实 HPD 判断。
#
# hosts/desktop/edid/*.bin = 各屏健康时的完整 EDID。显示器换机或换固件后需要重新生成：
#   - 内核侧 EDID 正常时直接抄：
#       cat /sys/class/drm/card1-DP-2/edid > hosts/desktop/edid/icd-gx288ur.bin
#   - 已塌陷成 stub 时 sysfs 里没有真 EDID，但 I2C 仍能读（总线号见 ddcutil detect；
#     E-DDC 从 0x50 起、偏移 0 读 128 字节，扩展块用偏移 128 再读）：
#       python3 -c 'import fcntl,os;f=os.open("/dev/i2c-8",os.O_RDWR);fcntl.ioctl(f,0x0703,0x50);os.write(f,b"\0");open("/tmp/e.bin","wb").write(os.read(f,128))'
#     24" 屏 HWV SSN-24 的 256 字节 EDID 即 2026-10-31 用此法从 /dev/i2c-8 读出
#     （base block + CTA-861 扩展块，两段校验和均有效）。
#
# 已排除：drm.edid_firmware（开机即生效 → 冷启动早期就把原生模式塞给未就绪面板，且 override
# 不再复位 → 黑屏）、video=DP-2:...（NVIDIA 拒绝 user-defined 模式 → 黑屏）。
{
  pkgs,
  lib,
  ...
}:
let
  # 两块屏都会首读失败，2026-10-31 起统一处理：此前自愈只认当时接 4K 屏的 DP-3，
  # 24" 屏早上开机后停在 640x480 直到手动重插线。
  # 接口映射必须与 hosts/desktop/default.nix 的 desktop.monitors 保持一致；2026-12-03
  # 按 `niri msg outputs` 实测校正（DP-2 = 4K ICD，DP-3 = 24" HWV）。connector 是
  # sysfs 名（card1-DP-2），drm 是 debugfs 目录名（connector->name，即 DP-2），
  # expectedPanel 是 ddcutil detect --brief 报的 "mfg:model" 身份串——换屏保护。
  #
  # 注意：detect 列出的是总线上所有屏、不区分连接器，所以这个判据挡不住映射写反——
  # 写反时它仍会通过，并把 A 屏的 EDID 覆盖到 B 屏的连接器上。映射变更务必两边同步改。
  panels = [
    {
      # 4K 150Hz（ICD GX288UR），接在 DP-2：150Hz 只写在 DisplayID 块里，须钉模式
      connector = "card1-DP-2";
      drm = "DP-2";
      card = "card1";
      expectedMode = "3840x2160";
      expectedPanel = "ICD:ICD GX288UR";
      panelEdid = ./edid/icd-gx288ur.bin;
    }
    {
      # 24" 1080p（华为 SSN-24），接在 DP-3：EDID 首选即 1920x1080@60，无需钉模式
      connector = "card1-DP-3";
      drm = "DP-3";
      card = "card1";
      expectedMode = "1920x1080";
      expectedPanel = "HWV:SSN-24";
      panelEdid = ./edid/hwv-ssn-24.bin;
    }
  ];

  # 冷上电后 scaler/DDC 要几十秒到几分钟才就绪：2026-09-26 07:17 出 stub，07:19 DDC
  # 已能应答（约 2 分钟），留 10 分钟余量
  readyTimeout = 600;
  # 两块屏串行自愈，最坏情况各等满 readyTimeout
  totalTimeout = readyTimeout * builtins.length panels + 120;

  reprobe = pkgs.writeShellScript "edid-reprobe" ''
    set -u

    ddc=${pkgs.ddcutil}/bin/ddcutil
    date=${pkgs.coreutils}/bin/date
    sleep=${pkgs.coreutils}/bin/sleep
    cat=${pkgs.coreutils}/bin/cat
    od=${pkgs.coreutils}/bin/od
    tr=${pkgs.coreutils}/bin/tr
    basename=${pkgs.coreutils}/bin/basename
    readlink=${pkgs.coreutils}/bin/readlink
    grep=${pkgs.gnugrep}/bin/grep

    log() {
      printf '[%s] [edid-reprobe] %s\n' "$($date -Is)" "$*" >&2
    }

    # 连接器 debugfs 目录用的是 connector->name（DP-2/DP-3），不是 sysfs 的
    # card1-DP-2；上一层的显卡目录名是 PCI 地址（dev_name），实测完整路径是
    # /sys/kernel/debug/dri/0000:01:00.0/DP-3/edid_override（不是 minor 号）。
    # PCI 地址从 /sys/class/drm/<card>/device 符号链接推导，按显卡精确匹配；
    # 旧实现按连接器名 find | head -1，多 GPU 且连接器重名时会选错卡。
    find_override() {
      pci=$($readlink -f "/sys/class/drm/$1/device" 2>/dev/null) || return 0
      override=/sys/kernel/debug/dri/$($basename "$pci")/$2/edid_override
      [ -f "$override" ] && printf '%s\n' "$override"
    }

    # niri（经 smithay 的 udev backend）只跟踪 sysname 匹配 card[0-9] 的显卡设备本身，
    # 戳连接器子设备会被 change 事件过滤丢弃，所以通知目标是显卡节点。
    notify_compositor() {
      ${pkgs.systemd}/bin/udevadm trigger \
        --subsystem-match=drm --sysname-match="$1" -c change
    }

    # 自愈单个连接器：
    # $1=sysfs 连接器 $2=debugfs 名 $3=显卡节点 $4=期望模式 $5=面板身份 $6=EDID 文件
    heal() {
      connector=$1
      drm=$2
      card=$3
      expected=$4
      expected_panel=$5
      panel_edid=$6
      sys=/sys/class/drm/$connector

      connector_status() {
        $cat "$sys/status" 2>/dev/null || echo unknown
      }

      has_expected_mode() {
        $grep -qx "$expected" "$sys/modes" 2>/dev/null
      }

      # 没有可用 EDID 的两种形态：sysfs 读出空文件（读取失败），或 NVIDIA 合成
      # stub（manufacturer "NVD"(0x3ac4) + product 0x0000）；两块屏真实 EDID 分别
      # 是 HWV(0x22f6)/0x6e4e 与 ICD(0x2464)/0x753c。取 base block 偏移 8 起的
      # 厂商/产品字段，空文件时 od 无输出。
      has_no_usable_edid() {
        sig=$($od -An -j8 -N4 -tx1 "$sys/edid" 2>/dev/null | $tr -d ' \n')
        [ -z "$sig" ] || [ "$sig" = "3ac40000" ]
      }

      override=$(find_override "$card" "$drm")

      # 显示器断电/拔线：撤销 override，让状态重新完全由 RM 的真实 HPD 决定，
      # 免得下次上电时面板还没就绪就被塞进原生模式。
      if [ "$(connector_status)" != connected ]; then
        if [ -n "$override" ] && [ -s "$override" ]; then
          printf reset > "$override" && log "$connector 已断开，撤销 EDID override"
        fi
        return 0
      fi

      # 规则挂在显卡节点上，正常热插拔、自愈后自己触发的 change 事件都会走到这里，
      # 健康路径必须静默退出。
      has_expected_mode && return 0

      if ! has_no_usable_edid; then
        log "$connector 缺 $expected，但已有可用 EDID，跳过"
        return 0
      fi

      [ -n "$override" ] || {
        log "找不到 $connector 的 debugfs edid_override（debugfs 未挂载？），无法注入"
        return 1
      }
      [ -s "$panel_edid" ] || {
        log "面板 EDID 文件 $panel_edid 为空，无法注入"
        return 1
      }

      log "$connector 已连接但 EDID 不可用（stub 或空，无 $expected），等显示器就绪后注入真实 EDID"

      # 用 ddc detect 的结果做"面板已就绪 + 身份匹配"的判据：detect 能按身份列出
      # 本屏，本身就说明该屏 DDC 已成功读出 EDID（身份串来自 EDID），无需再探
      # VCP——多显示器下 getvcp 不带 --bus 只摸默认 display，而 --bus 要抓
      # detect 报的瞬时总线号，本机 NVIDIA 的 i2c 总线号在两次探测间会漂移，有竞态。
      #
      # 必须带 --disable-dynamic-sleep：本服务是系统单元，环境里没有 HOME，而
      # ddcutil 3.x 默认开启动态睡眠，启动时要按 $HOME/.cache/ddcutil 定位统计文件，
      # 定位不到就以 rc=1 退出且 stdout 为空（日志只有 "Unable to determine dynamic
      # sleep cache file name"）。2026-11-15 实测就是因此就绪判定永不成立、4K EDID
      # 一直不注入，KDE 下 DP-3 停在 640x480。关掉后同一环境 detect 立刻正常列出两屏；
      # 本服务每次上电只跑几轮，静态睡眠的额外耗时无关紧要。
      deadline=$(($($date +%s) + ${toString readyTimeout}))
      rounds=0
      while :; do
        [ "$(connector_status)" = connected ] || {
          log "等待 $connector 就绪期间断开，放弃本次修复"
          return 0
        }

        if $ddc --disable-dynamic-sleep detect --brief 2>/dev/null | $grep -qF "$expected_panel"; then
          break
        fi

        if [ "$($date +%s)" -ge "$deadline" ]; then
          log "$connector ${toString readyTimeout}s 内显示器 DDC 未就绪（scaler 可能还在启动），放弃本次修复"
          return 1
        fi

        # 冷上电后要等几十秒到几分钟，每分钟留一条进度，方便下次回看等了多久
        rounds=$((rounds + 1))
        if [ $((rounds % 12)) -eq 0 ]; then
          log "$connector 已等待 $((rounds * 5))s，显示器 DDC 仍未就绪"
        fi
        $sleep 5
      done

      log "$connector 显示器已就绪，注入面板完整 EDID"
      if ! $cat "$panel_edid" > "$override"; then
        log "写入 $connector 的 edid_override 失败"
        return 1
      fi

      # override 生效还需要一次 probe 把模式列表刷出来，再通知合成器重选模式
      echo detect > "$sys/status" 2>/dev/null || true
      notify_compositor "$card"

      waited=0
      while [ "$waited" -lt 10 ]; do
        waited=$((waited + 1))
        if has_expected_mode; then
          log "$connector 注入后已恢复 $expected"
          return 0
        fi
        $sleep 1
      done

      log "$connector 注入后仍未出现 $expected（可能需要物理重插 DP 线或重启）"
      return 1
    }

    fail=0
    ${lib.concatMapStringsSep "\n" (
      p:
      "heal \"${p.connector}\" \"${p.drm}\" \"${p.card}\" \"${p.expectedMode}\" \"${p.expectedPanel}\" \"${p.panelEdid}\" || fail=1"
    ) panels}
    exit $fail
  '';
in
{
  # 显示器上电会触发显卡节点的 change 事件（DRM 的 hotplug uevent 一律发在显卡节点，
  # 连接器子设备收不到）。--no-block 避免阻塞 udev 事件处理；服务自身幂等。
  services.udev.extraRules = lib.concatMapStringsSep "\n" (
    card:
    ''SUBSYSTEM=="drm", ACTION=="change", KERNEL=="${card}", RUN+="${pkgs.systemd}/bin/systemctl --no-block start edid-reprobe.service"''
  ) (lib.unique (map (p: p.card) panels));

  systemd.services.edid-reprobe = {
    description = "检出 NVIDIA stub EDID 时注入面板真实 EDID，修复冷启动后分辨率塌陷";
    unitConfig = {
      # debugfs 由 sys-kernel-debug.mount 提供；systemd 服务默认 After=sysinit.target，
      # 而该挂载是 Before/WantedBy=sysinit.target，正常已排在其后。显式 RequiresMountsFor
      # 只是把隐含顺序写实，并保证挂载失败时不会带着空 debugfs 空跑。
      RequiresMountsFor = "/sys/kernel/debug";
      # 失败后自动重试：单次运行最坏要等 readyTimeout（显示器 scaler 可能起得慢），
      # 窗口过后失败不应依赖下一次 udev change 事件（可能永远不来）。
      # 设为 0 关掉默认 5 次/10 秒的启动限流，否则连续失败会很快被永久卡在 failed。
      StartLimitIntervalSec = 0;
    };
    serviceConfig = {
      Type = "oneshot";
      # oneshot 默认无启动超时；脚本自带上限（每屏最多等 readyTimeout），这里再兜一层
      TimeoutStartSec = totalTimeout;
      Restart = "on-failure";
      # 单轮内部本来就带 5s 轮询；失败后退避 60s，避免持续性失败频繁刷日志/重复注入
      RestartSec = 60;
      ExecStart = "${reprobe}";
    };
  };
}
