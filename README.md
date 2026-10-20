# MacStream

通过局域网在 Windows 上查看和控制 Mac 桌面。macOS 被控端使用 Swift，Windows 控制端使用 C++ / Win32。

- ScreenCaptureKit 采集、VideoToolbox H.264 编码，Windows D3D11 解码与显示。
- 支持键鼠、文本剪贴板、自动发现和断线重连。
- 支持虚拟显示器、HiDPI、变化图块和静止无损补全。
- macOS 菜单栏提供状态、设置和登录自启动。

## 构建和配置

Windows 运行 `windows/build.cmd`。脚本使用 Visual Studio 18 Professional 的工具链路径，其他安装位置需调整脚本中的 `vcvars64.bat` 路径。

将 `windows/client.ini.example` 复制为 `windows/build/client.ini`，在 `token` 中填写 Mac 的配对口令。模板不含真实口令。

Mac 构建脚本固定从 `~/MacStream/src` 读取源码：将仓库的 `mac/` 内容放入该目录后运行 `bash ~/MacStream/src/build.sh`。可先执行 `signing-setup.sh` 建立本机签名身份。

首次运行需在 macOS 系统设置中授予屏幕录制和辅助功能权限。配置位于 `~/Library/Application Support/MacStream/config.json`，Windows 与 Mac 使用同一配对口令。

默认桌面端口为 TCP 7300，发现端口为 UDP 7301。协议细节见 [PROTOCOL.md](PROTOCOL.md)。

## 使用边界

当前为 Windows 控制 Mac，不包含 Windows 被控端。Windows 控制 Windows 见 [WindowsStream](https://github.com/ChongyangMo/WindowsStream)。

协议提供口令认证，消息体未加密，适用于受信任局域网。真实配置、签名钥匙串、日志及编译产物不随源码上传。
