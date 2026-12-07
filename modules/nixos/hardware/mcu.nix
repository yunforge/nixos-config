# 单片机烧录/调试器与 USB-UART 串口访问（udev 规则）
# 直接授权到 users 组（主用户所在组）并设 MODE=0660，无需加入 dialout 组或以 sudo 运行。
# 权限分两层，缺一不可：
#   - SUBSYSTEM=="usb" 只作用于 /dev/bus/usb/… 设备节点，供 libusb 直连的调试探针使用；
#   - 内核随后创建的 /dev/ttyUSB*、/dev/ttyACM* 是独立的 tty 子设备，usb 规则不会传递给它们；
#     50-udev-default.rules 把 tty[A-Z]*[0-9] 归入 dialout 组，主用户不在该组 → 串口监视/烧录
#     EACCES。必须另写 SUBSYSTEM=="tty" 规则，用 ATTRS{idVendor} 沿父设备链上溯到 USB 厂商。
# 曾用 uaccess 标签方案（logind 按活跃会话自动下发 ACL），实测不生效：节点保持 root:root 664、
# 无 ACL 条目，st-info/openocd 用 libusb 直连 /dev/bus/usb 时写权限被拒（access error），
# 故改为确定性 group/mode 授权（工具见 modules/home-manager/gui/apps/linux/embedded.nix）。
{ lib, config, ... }:
let
  cfg = config.mySystem.hardware;
in
{
  options.mySystem.hardware.mcu.enable = lib.mkEnableOption "单片机烧录/调试器 USB 设备访问";

  config = lib.mkIf cfg.mcu.enable {
    services.udev.extraRules = ''
      # === 烧录/调试器 ===
      # ST-Link / STM32 DFU（ST 自家 debug probe 与内置 DFU 下载器）
      SUBSYSTEM=="usb", ATTR{idVendor}=="0483", ATTR{idProduct}=="3748", GROUP="users", MODE="0660"
      SUBSYSTEM=="usb", ATTR{idVendor}=="0483", ATTR{idProduct}=="374b", GROUP="users", MODE="0660"
      SUBSYSTEM=="usb", ATTR{idVendor}=="0483", ATTR{idProduct}=="374d", GROUP="users", MODE="0660"
      SUBSYSTEM=="usb", ATTR{idVendor}=="0483", ATTR{idProduct}=="374e", GROUP="users", MODE="0660"
      SUBSYSTEM=="usb", ATTR{idVendor}=="0483", ATTR{idProduct}=="3752", GROUP="users", MODE="0660"
      SUBSYSTEM=="usb", ATTR{idVendor}=="0483", ATTR{idProduct}=="3753", GROUP="users", MODE="0660"
      SUBSYSTEM=="usb", ATTR{idVendor}=="0483", ATTR{idProduct}=="3754", GROUP="users", MODE="0660"
      SUBSYSTEM=="usb", ATTR{idVendor}=="0483", ATTR{idProduct}=="df11", GROUP="users", MODE="0660"

      # SEGGER J-Link（0366/1366 全系为专用调试器，放开 vendor 即可）
      SUBSYSTEM=="usb", ATTR{idVendor}=="1366", GROUP="users", MODE="0660"

      # CMSIS-DAP / DAPLink / mbed（0d28 为 ARM 官方 CMSIS-DAP 实现厂商）
      SUBSYSTEM=="usb", ATTR{idVendor}=="0d28", GROUP="users", MODE="0660"

      # Black Magic Probe（1d50 为 OpenMoko/自由硬件厂商）
      SUBSYSTEM=="usb", ATTR{idVendor}=="1d50", ATTR{idProduct}=="6015", GROUP="users", MODE="0660"
      SUBSYSTEM=="usb", ATTR{idVendor}=="1d50", ATTR{idProduct}=="6017", GROUP="users", MODE="0660"
      SUBSYSTEM=="usb", ATTR{idVendor}=="1d50", ATTR{idProduct}=="6018", GROUP="users", MODE="0660"

      # Raspberry Pi Debug Probe / RP2040/RP2350 原生 USB 下载（2e8a 为树莓派官方）
      SUBSYSTEM=="usb", ATTR{idVendor}=="2e8a", GROUP="users", MODE="0660"

      # === USB-UART 桥（ESP32/STM32 等串口下载与串口监视用）===
      # 沁恒 WCH：CH340/CH341/CH343/CH9102
      SUBSYSTEM=="usb", ATTR{idVendor}=="1a86", GROUP="users", MODE="0660"
      # 慧荣/Silicon Labs：CP210x
      SUBSYSTEM=="usb", ATTR{idVendor}=="10c4", GROUP="users", MODE="0660"
      # FTDI：FT232/FT2232 等 USB-UART/JTAG 桥
      SUBSYSTEM=="usb", ATTR{idVendor}=="0403", GROUP="users", MODE="0660"

      # === MCU 内建 USB（芯片自带的 USB 外设，不经外置桥）===
      # 乐鑫 ESP32-S2/S3/C3 原生 USB-Serial/JTAG（esptool / espflash、idf.py monitor）
      SUBSYSTEM=="usb", ATTR{idVendor}=="303a", GROUP="users", MODE="0660"
      # Arduino 官方板：ATmega16U2/32U4 的 USB 串口与 DFU（Uno/Mega/Leonardo/Micro）
      SUBSYSTEM=="usb", ATTR{idVendor}=="2341", GROUP="users", MODE="0660"
      SUBSYSTEM=="usb", ATTR{idVendor}=="2a03", GROUP="users", MODE="0660"

      # === 串口子设备（/dev/ttyUSB*、/dev/ttyACM*）===
      # usb 规则只改 USB 节点本身，不会波及内核创建的 tty 子设备；这些节点默认归 dialout 组。
      # ATTRS{idVendor}（复数）会沿 tty 节点的父设备链上溯到 USB 设备，故可按厂商授权串口。
      # 调试探针的虚拟串口：ST-Link V3 / J-Link VCOM / DAPLink / BMP / RP2040 原生 USB CDC
      SUBSYSTEM=="tty", ATTRS{idVendor}=="0483", GROUP="users", MODE="0660"
      SUBSYSTEM=="tty", ATTRS{idVendor}=="1366", GROUP="users", MODE="0660"
      SUBSYSTEM=="tty", ATTRS{idVendor}=="0d28", GROUP="users", MODE="0660"
      SUBSYSTEM=="tty", ATTRS{idVendor}=="1d50", ATTRS{idProduct}=="6015", GROUP="users", MODE="0660"
      SUBSYSTEM=="tty", ATTRS{idVendor}=="1d50", ATTRS{idProduct}=="6017", GROUP="users", MODE="0660"
      SUBSYSTEM=="tty", ATTRS{idVendor}=="1d50", ATTRS{idProduct}=="6018", GROUP="users", MODE="0660"
      SUBSYSTEM=="tty", ATTRS{idVendor}=="2e8a", GROUP="users", MODE="0660"
      # USB-UART 桥的串口侧（tio / esptool / PlatformIO 串口监视）
      SUBSYSTEM=="tty", ATTRS{idVendor}=="1a86", GROUP="users", MODE="0660"
      SUBSYSTEM=="tty", ATTRS{idVendor}=="10c4", GROUP="users", MODE="0660"
      SUBSYSTEM=="tty", ATTRS{idVendor}=="0403", GROUP="users", MODE="0660"
      # MCU 内建 USB CDC：ESP32-S2/S3/C3 原生 USB-JTAG（ttyACM）、Arduino 官方板（ttyACM）
      SUBSYSTEM=="tty", ATTRS{idVendor}=="303a", GROUP="users", MODE="0660"
      SUBSYSTEM=="tty", ATTRS{idVendor}=="2341", GROUP="users", MODE="0660"
      SUBSYSTEM=="tty", ATTRS{idVendor}=="2a03", GROUP="users", MODE="0660"

      # === 主板/PCIe 原生 UART（/dev/ttyS*）===
      # 原生串口没有 USB 父设备，上面按 ATTRS{idVendor} 上溯的规则匹配不到，
      # 只能按内核名授权；默认同样归 dialout。
      SUBSYSTEM=="tty", KERNEL=="ttyS[0-9]*", GROUP="users", MODE="0660"
    '';
  };
}
