# DshanPI A1 的 OV13850 摄像头

适用于原版 DshanPI A1 的 CSI3 接口、OV13850 模组和 Armbian Noble GNOME，内核为 `6.1.115-vendor-rk35xx`。已验证的旧镜像桌面发行元包为 `2026.10.10-1`。相机包使用此接口原有的 IMX415 路由位置。CM5 使用自己的板级配置。

## 安装

连接摄像头后启动旧系统。在含有 `2026.11.30-1` 的 DShanPI 签名软件源上执行：

```bash
sudo apt update
sudo apt install dshanpi-a1-ov13850
sudo reboot
```

APT 会处理匹配的板级支持包和桌面发行元包。安装脚本启用 CSI3，并保存原有镜头 IQ 链接和 RKAIQ 服务状态。

## 拍照

重启后使用普通用户执行：

```bash
a1cam
```

照片按时间命名，保存到当前目录。需要指定文件名时可用 `a1cam ~/ov13850-full.jpg`，请使用新文件名。拍摄期间程序通过 sudo 切换 RKAIQ 服务，等待曝光稳定后保存 4224×3136 的原方向 JPEG，然后恢复 2112×1568 预览。

## 卸载

```bash
sudo apt remove dshanpi-a1-ov13850
sudo reboot
```

卸载恢复安装前的镜头 IQ 和本包管理的 CSI3 选项。完整系统版本回退可用 `dspi-config update list` 查看当前渠道仍提供的旧版本，并选择目标桌面发行版。
