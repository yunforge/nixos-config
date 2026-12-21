# 嵌入式开发环境（STM32 / ESP32 / AVR / RP2040 / RISC-V / 8051 / 嵌入式 Linux）
# 覆盖：交叉编译工具链 + 烧录/调试工具 + PlatformIO 统一构建框架
# 归属 GUI 层：探针/串口都在桌面场景下用，无图形环境的主机（server/wsl）不需要，
# 故由 gui/apps 聚合而非 dev/。
{
  lib,
  myLib,
  config,
  pkgs,
  ...
}:
myLib.guiAppModule config "embedded" "启用嵌入式开发环境（ARM/AVR/RISC-V 交叉工具链、烧录调试、PlatformIO）" {
  home.packages =
    # === 通用（跨平台可用的烧录/调试协议与格式工具）===
    (with pkgs; [
      openocd # 通用片上调试器：ST-Link / J-Link / CMSIS-DAP，SWD/JTAG 下载与调试
      dfu-util # USB DFU 烧录（STM32 内置 DFU、RP2040/RP2350 等）
      srecord # 固件镜像格式转换（bin/hex/srec 互转、地址拼接）
      platformio # 统一嵌入式构建/依赖管理（pio），内置 Arduino/ESP-IDF/mbed/STM32Cube 等
    ])
    # === ARM Cortex-M/R 工具链（STM32 等）===
    ++ (with pkgs; [
      # 自带 include/gdb/jit-reader.h 与 gcc/gdb 的 man 手册，和主机工具链同名但内容不同；
      # gcc/gdb wrapper 已是 lowPrio（10），这里设为 11 让它们全部胜出，避免 buildEnv 合并 profile 时报硬冲突。
      (lib.setPrio 11 gcc-arm-embedded) # ARM 预编译交叉工具链（arm-none-eabi-gcc/ld/gdb + newlib）
      pyocd # 调试烧录（CMSIS-DAP/DAPLink 等）
      probe-rs-tools # Rust 调试烧录（ST-Link/J-Link/CMSIS-DAP），配合 cargo-embed
    ])
    # === ARM Linux 用户态（树莓派 32 位、ARM 嵌入式 Linux）===
    # 对应 Debian 的 gcc-arm-linux-gnueabihf；命令前缀 armv7l-unknown-linux-gnueabihf-。
    # 源码构建的交叉 gcc/binutils 已是 lowPrio（10），man 页面除通用 GFDL/GPL 外
    # 都带 target 前缀，通用文件与主机 gcc 内容一致，buildEnv 合并不会冲突。
    ++ (with pkgs; [
      pkgsCross.armv7l-hf-multiplatform.buildPackages.gcc
      pkgsCross.armv7l-hf-multiplatform.buildPackages.binutils
    ])
    # === AArch64 Linux 用户态（树莓派 64 位、ARM 服务器）===
    # 对应 Debian 的 gcc-aarch64-linux-gnu；命令前缀 aarch64-unknown-linux-gnu-。
    ++ (with pkgs; [
      pkgsCross.aarch64-multiplatform.buildPackages.gcc
      pkgsCross.aarch64-multiplatform.buildPackages.binutils
    ])
    # === RISC-V 裸机（GD32VF103、ESP32-C3 裸机等）===
    # 对应 Debian 的 gcc-riscv64-unknown-elf；命令前缀 riscv64-none-elf-
    # （none 即无 OS，与 unknown 同义）。
    ++ (with pkgs; [
      pkgsCross.riscv64-embedded.buildPackages.gcc
      pkgsCross.riscv64-embedded.buildPackages.binutils
    ])
    # === ESP32（乐鑫）===
    ++ (with pkgs; [
      esptool # ESP8266/ESP32 串口烧录
      espflash # ESP 串口烧录器
    ])
    # === AVR / Arduino ===
    ++ (with pkgs; [
      avrdude # AVR 烧录器
    ])
    # === 8051 / STM8 / Z80（SDCC）===
    ++ (with pkgs; [
      # sdcc 与 gdb 都带 share/info/ctf-spec.info 且内容不同，两者默认优先级
      # 相同会让 buildEnv 报硬冲突；压低到 12 让主机 gdb 的副本胜出。
      (lib.setPrio 12 sdcc) # Small Device C Compiler（8051/STM8/Z80 等）
    ])
    # === EIDE（VS Code 嵌入式 IDE）===
    ++ (with pkgs; [
      # EIDE 3.27.x 的构建器 unify_builder 目标框架为 net6.0，
      # 扩展从 PATH 调用 dotnet；仅需运行时，不需要 SDK。
      dotnet-runtime_6
      # EIDE 从 PATH 查找 JLinkExe 生成 J-Link 器件列表；nixpkgs 的
      # segger-jlink-headless 不含可执行文件，必须用完整包（依赖 Qt4）。
      segger-jlink
    ])
    # === RP2040 / RP2350（树莓派 Pico）===
    ++ (with pkgs; [
      picotool # Pico 固件工具
    ])
    # === Linux 原生（nixpkgs 仅构建 Linux 版或不可用于其它平台，见下注释）===
    ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux (
      with pkgs;
      [
        stlink # ST-Link 命令行烧录（st-flash / st-util），nixpkgs 仅构建 Linux 版
        picocom # 串口终端（115200 8N1 等；`imx` 别名见下）
        # lsusb：查 USB 设备的 VID:PID。之所以要专门装，是因为直通探针/串口到
        # Windows 虚拟机时要填 vid:pid（见 winapps-usb 与 docs/winapps.md「USB 设备直通」），
        # 而 NixOS 默认不带 usbutils。（usbutils 的 meta.platforms 仅 linux，
        # 故放这个 Linux 专属块而非上面的通用块。）
        usbutils
        android-tools
        # 原生 AVR 交叉编译工具链（avr-gcc 走 pkgsCross 从源码构建，仅 Linux 可用）
        pkgsCross.avr.buildPackages.gcc # avr-gcc 交叉编译器
        pkgsCross.avr.buildPackages.binutils # avr-objcopy/objdump/ld 等
        # 注意 1：不装 avr-gdb——它与 gcc-arm-embedded 自带同一批 GNU info 手册
        # （sframe-spec/ctf-spec/annotate 等），buildEnv 合并 profile 时路径冲突。
        # avr 调试可走 PlatformIO 或单机 devShell；需要 gdb 时在该 shell 里单独引入。
        # 注意 2：avr-libc 的 meta.platforms 只有 avr-none，直接引用 pkgs.avrlibc
        # 会被 check-meta 拒绝，必须从 pkgsCross.avr 实例取。装进主机 profile 只为
        # 让编辑器/IDE 索引 avr/io.h 等头文件；编译时 avr-gcc wrapper 的 sysroot
        # 已自带同一份库，单独安装不是构建必需。
        pkgsCross.avr.avrlibc
      ]
    );

  # `imx`：以 115200 8N1、无流控打开 /dev/ttyACM0（i.MX 等板载 USB CDC 串口）。
  # 只在本模块（Linux 桌面工作站）里定义，server / wsl / macbook 不会继承。
  programs.fish.shellAliases.imx = "picocom -b 115200 --flow n --databits 8 --stopbits 1 --parity n /dev/ttyACM0";
}
