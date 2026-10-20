#include "net.h"

#include <bcrypt.h>
#include <iphlpapi.h>
#include <netioapi.h>

bool RouteIsWireless(const sockaddr* address) {
    DWORD index = 0;
    if (GetBestInterfaceEx(const_cast<sockaddr*>(address), &index) != NO_ERROR) return false;
    MIB_IF_ROW2 row{};
    row.InterfaceIndex = index;
    return GetIfEntry2(&row) == NO_ERROR && row.Type == IF_TYPE_IEEE80211;
}

Connection::~Connection() {
    if (socket_ != INVALID_SOCKET) {
        closesocket(socket_);
    }
}

bool HmacSha256(const std::string& key, const uint8_t* data, size_t size, uint8_t out[32]) {
    return BCRYPT_SUCCESS(BCryptHash(BCRYPT_HMAC_SHA256_ALG_HANDLE, reinterpret_cast<PUCHAR>(const_cast<char*>(key.data())),
                                     static_cast<ULONG>(key.size()), const_cast<PUCHAR>(data), static_cast<ULONG>(size), out, 32));
}

bool Connection::Connect(const std::wstring& host, uint16_t port, const std::string& token, const ClientDisplay& display,
                         ServerInfo& info, std::wstring& error) {
    ADDRINFOW hints{};
    hints.ai_family = AF_INET;
    hints.ai_socktype = SOCK_STREAM;
    hints.ai_protocol = IPPROTO_TCP;
    ADDRINFOW* result = nullptr;
    if (GetAddrInfoW(host.c_str(), std::to_wstring(port).c_str(), &hints, &result) != 0 || result == nullptr) {
        error = L"无法解析地址 " + host;
        return false;
    }
    wireless_ = RouteIsWireless(result->ai_addr);
    socket_ = socket(result->ai_family, result->ai_socktype, result->ai_protocol);
    if (socket_ == INVALID_SOCKET) {
        FreeAddrInfoW(result);
        error = L"创建套接字失败";
        return false;
    }

    // 非阻塞连接 + 3 秒超时，之后切回阻塞模式。
    u_long nonBlocking = 1;
    ioctlsocket(socket_, FIONBIO, &nonBlocking);
    connect(socket_, result->ai_addr, static_cast<int>(result->ai_addrlen));
    FreeAddrInfoW(result);
    fd_set writable, failed;
    FD_ZERO(&writable);
    FD_ZERO(&failed);
    FD_SET(socket_, &writable);
    FD_SET(socket_, &failed);
    timeval timeout{3, 0};
    if (select(0, nullptr, &writable, &failed, &timeout) <= 0 || FD_ISSET(socket_, &failed)) {
        error = L"连接 " + host + L":" + std::to_wstring(port) + L" 失败（Mac 端 MacStream 是否在运行？）";
        return false;
    }
    nonBlocking = 0;
    ioctlsocket(socket_, FIONBIO, &nonBlocking);

    BOOL noDelay = TRUE;
    setsockopt(socket_, IPPROTO_TCP, TCP_NODELAY, reinterpret_cast<const char*>(&noDelay), sizeof noDelay);
    int bufferSize = 8 * 1024 * 1024;
    setsockopt(socket_, SOL_SOCKET, SO_RCVBUF, reinterpret_cast<const char*>(&bufferSize), sizeof bufferSize);
    DWORD handshakeTimeout = 5000;
    setsockopt(socket_, SOL_SOCKET, SO_RCVTIMEO, reinterpret_cast<const char*>(&handshakeTimeout), sizeof handshakeTimeout);

    uint8_t type = 0;
    std::vector<uint8_t> payload;
    if (!Read(type, payload) || type != MsgServerHello || payload.size() < 36) {
        error = L"握手失败：服务端没有正确响应";
        return false;
    }
    uint32_t version = ReadU32(payload.data());
    if (version != kProtocolVersion) {
        error = L"协议版本不一致（Mac 端 " + std::to_wstring(version) + L"）";
        return false;
    }
    uint8_t mac[32];
    if (!HmacSha256(token, payload.data() + 4, 32, mac)) {
        error = L"计算认证码失败";
        return false;
    }
    Writer auth;
    auth.append(mac, sizeof mac);
    auth.u32(kProtocolVersion);
    auth.u16(display.viewWidth);
    auth.u16(display.viewHeight);
    auth.u16(display.monitorWidth);
    auth.u16(display.monitorHeight);
    auth.u16(display.refresh);
    auth.u8(wireless_ ? 1 : 0);
    Send(MsgClientAuth, auth.bytes.data(), auth.bytes.size());

    if (!Read(type, payload) || type != MsgAuthResult || payload.empty() || payload[0] != 1 || payload.size() < 7) {
        error = L"认证失败：token 不匹配";
        return false;
    }
    info.width = ReadU16(payload.data() + 1);
    info.height = ReadU16(payload.data() + 3);
    info.fps = ReadU16(payload.data() + 5);

    DWORD noTimeout = 0;
    setsockopt(socket_, SOL_SOCKET, SO_RCVTIMEO, reinterpret_cast<const char*>(&noTimeout), sizeof noTimeout);
    return true;
}

bool Connection::ReadExact(void* buffer, size_t size) {
    auto p = static_cast<char*>(buffer);
    while (size > 0) {
        int n = recv(socket_, p, static_cast<int>(std::min<size_t>(size, 1 << 20)), 0);
        if (n <= 0) {
            return false;
        }
        p += n;
        size -= static_cast<size_t>(n);
    }
    return true;
}

bool Connection::Read(uint8_t& type, std::vector<uint8_t>& payload) {
    uint8_t header[5];
    if (!ReadExact(header, sizeof header)) {
        return false;
    }
    uint32_t length = ReadU32(header);
    if (length > 32 * 1024 * 1024) {
        LogLine("消息过大：%u 字节", length);
        return false;
    }
    type = header[4];
    payload.resize(length);
    return length == 0 || ReadExact(payload.data(), length);
}

bool Connection::Send(uint8_t type, const void* data, size_t size) {
    std::vector<uint8_t> frame(5 + size);
    frame[0] = static_cast<uint8_t>(size);
    frame[1] = static_cast<uint8_t>(size >> 8);
    frame[2] = static_cast<uint8_t>(size >> 16);
    frame[3] = static_cast<uint8_t>(size >> 24);
    frame[4] = type;
    if (size > 0) {
        memcpy(frame.data() + 5, data, size);
    }
    std::lock_guard lock(sendMutex_);
    const char* p = reinterpret_cast<const char*>(frame.data());
    size_t remaining = frame.size();
    while (remaining > 0) {
        int n = send(socket_, p, static_cast<int>(remaining), 0);
        if (n <= 0) {
            return false;
        }
        p += n;
        remaining -= static_cast<size_t>(n);
    }
    return true;
}

void Connection::Shutdown() {
    if (socket_ != INVALID_SOCKET) {
        shutdown(socket_, SD_BOTH);
    }
}
