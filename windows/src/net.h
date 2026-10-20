#pragma once

#include "common.h"

struct ServerInfo {
    int width = 0;
    int height = 0;
    int fps = 0;
};

struct ClientDisplay {
    uint16_t viewWidth = 0, viewHeight = 0;        // 客户区物理像素：Mac 按它输出画面
    uint16_t monitorWidth = 0, monitorHeight = 0;  // 显示器分辨率：Mac 据此创建匹配的虚拟屏
    uint16_t refresh = 0;                          // 显示器刷新率（Hz）
};

bool HmacSha256(const std::string& key, const uint8_t* data, size_t size, uint8_t out[32]);
// 到目标地址的最佳路由是否经过 Wi-Fi 网卡。
bool RouteIsWireless(const sockaddr* address);

// 与 Mac 端的一条 TCP 连接。Read 只在网络线程调用；Send 可在任意线程调用。
class Connection {
public:
    Connection() = default;
    Connection(const Connection&) = delete;
    Connection& operator=(const Connection&) = delete;
    ~Connection();

    bool Connect(const std::wstring& host, uint16_t port, const std::string& token, const ClientDisplay& display,
                 ServerInfo& info, std::wstring& error);
    bool Read(uint8_t& type, std::vector<uint8_t>& payload);
    bool Send(uint8_t type, const void* data = nullptr, size_t size = 0);
    void Shutdown();
    bool Wireless() const { return wireless_; }  // 到 Mac 的路由是否走无线网卡

private:
    bool ReadExact(void* buffer, size_t size);

    SOCKET socket_ = INVALID_SOCKET;
    bool wireless_ = false;
    std::mutex sendMutex_;
};
