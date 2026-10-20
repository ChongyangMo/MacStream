#pragma once

#include <cstdint>

// Windows 扫描码（set 1，extended 表示 E0 前缀）→ macOS 虚拟键码（kVK_*），与键盘布局无关。
// ctrlAsCommand：Ctrl→⌘、Win→Control；否则 Ctrl→Control、Win→⌘。Alt 始终是 Option。
// 返回 -1 表示不转发。
inline int MacKeyFromScanCode(unsigned scan, bool extended, bool ctrlAsCommand) {
    if (extended) {
        switch (scan) {
            case 0x1C: return 0x4C;  // 小键盘 Enter
            case 0x1D: return ctrlAsCommand ? 0x36 : 0x3E;  // 右 Ctrl
            case 0x35: return 0x4B;  // 小键盘 /
            case 0x37: return 0x69;  // PrtSc → F13
            case 0x38: return 0x3D;  // 右 Alt → 右 Option
            case 0x45: return 0x47;  // NumLock → Clear
            case 0x47: return 0x73;  // Home
            case 0x48: return 0x7E;  // ↑
            case 0x49: return 0x74;  // PageUp
            case 0x4B: return 0x7B;  // ←
            case 0x4D: return 0x7C;  // →
            case 0x4F: return 0x77;  // End
            case 0x50: return 0x7D;  // ↓
            case 0x51: return 0x79;  // PageDown
            case 0x52: return 0x72;  // Insert → Help
            case 0x53: return 0x75;  // Delete → 向前删除
            case 0x5B: return ctrlAsCommand ? 0x3B : 0x37;  // 左 Win
            case 0x5C: return ctrlAsCommand ? 0x3E : 0x36;  // 右 Win
            case 0x20: return 0x4A;  // 静音
            case 0x2E: return 0x49;  // 音量 −
            case 0x30: return 0x48;  // 音量 +
            default: return -1;
        }
    }
    switch (scan) {
        case 0x01: return 0x35;  // Esc
        case 0x02: return 0x12;  // 1
        case 0x03: return 0x13;  // 2
        case 0x04: return 0x14;  // 3
        case 0x05: return 0x15;  // 4
        case 0x06: return 0x17;  // 5
        case 0x07: return 0x16;  // 6
        case 0x08: return 0x1A;  // 7
        case 0x09: return 0x1C;  // 8
        case 0x0A: return 0x19;  // 9
        case 0x0B: return 0x1D;  // 0
        case 0x0C: return 0x1B;  // -
        case 0x0D: return 0x18;  // =
        case 0x0E: return 0x33;  // Backspace → Delete
        case 0x0F: return 0x30;  // Tab
        case 0x10: return 0x0C;  // Q
        case 0x11: return 0x0D;  // W
        case 0x12: return 0x0E;  // E
        case 0x13: return 0x0F;  // R
        case 0x14: return 0x11;  // T
        case 0x15: return 0x10;  // Y
        case 0x16: return 0x20;  // U
        case 0x17: return 0x22;  // I
        case 0x18: return 0x1F;  // O
        case 0x19: return 0x23;  // P
        case 0x1A: return 0x21;  // [
        case 0x1B: return 0x1E;  // ]
        case 0x1C: return 0x24;  // Enter
        case 0x1D: return ctrlAsCommand ? 0x37 : 0x3B;  // 左 Ctrl
        case 0x1E: return 0x00;  // A
        case 0x1F: return 0x01;  // S
        case 0x20: return 0x02;  // D
        case 0x21: return 0x03;  // F
        case 0x22: return 0x05;  // G
        case 0x23: return 0x04;  // H
        case 0x24: return 0x26;  // J
        case 0x25: return 0x28;  // K
        case 0x26: return 0x25;  // L
        case 0x27: return 0x29;  // ;
        case 0x28: return 0x27;  // '
        case 0x29: return 0x32;  // `
        case 0x2A: return 0x38;  // 左 Shift
        case 0x2B: return 0x2A;  // 反斜杠
        case 0x2C: return 0x06;  // Z
        case 0x2D: return 0x07;  // X
        case 0x2E: return 0x08;  // C
        case 0x2F: return 0x09;  // V
        case 0x30: return 0x0B;  // B
        case 0x31: return 0x2D;  // N
        case 0x32: return 0x2E;  // M
        case 0x33: return 0x2B;  // ,
        case 0x34: return 0x2F;  // .
        case 0x35: return 0x2C;  // /
        case 0x36: return 0x3C;  // 右 Shift
        case 0x37: return 0x43;  // 小键盘 *
        case 0x38: return 0x3A;  // 左 Alt → Option
        case 0x39: return 0x31;  // 空格
        case 0x3A: return 0x39;  // CapsLock
        case 0x3B: return 0x7A;  // F1
        case 0x3C: return 0x78;  // F2
        case 0x3D: return 0x63;  // F3
        case 0x3E: return 0x76;  // F4
        case 0x3F: return 0x60;  // F5
        case 0x40: return 0x61;  // F6
        case 0x41: return 0x62;  // F7
        case 0x42: return 0x64;  // F8
        case 0x43: return 0x65;  // F9
        case 0x44: return 0x6D;  // F10
        case 0x45: return 0x71;  // Pause → F15
        case 0x46: return 0x6B;  // ScrollLock → F14
        case 0x47: return 0x59;  // 小键盘 7
        case 0x48: return 0x5B;  // 小键盘 8
        case 0x49: return 0x5C;  // 小键盘 9
        case 0x4A: return 0x4E;  // 小键盘 -
        case 0x4B: return 0x56;  // 小键盘 4
        case 0x4C: return 0x57;  // 小键盘 5
        case 0x4D: return 0x58;  // 小键盘 6
        case 0x4E: return 0x45;  // 小键盘 +
        case 0x4F: return 0x53;  // 小键盘 1
        case 0x50: return 0x54;  // 小键盘 2
        case 0x51: return 0x55;  // 小键盘 3
        case 0x52: return 0x52;  // 小键盘 0
        case 0x53: return 0x41;  // 小键盘 .
        case 0x56: return 0x0A;  // ISO 键（§）
        case 0x57: return 0x67;  // F11
        case 0x58: return 0x6F;  // F12
        default: return -1;
    }
}
