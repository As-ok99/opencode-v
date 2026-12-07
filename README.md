# opencode-v

## 📖 โปรเจกต์นี้ทำอะไร
opencode-v เป็นระบบติดตั้งและรันโปรแกรม `opencode` แบบ native บน Termux โดยใช้ `glibc` เพื่อให้สามารถใช้งานโปรแกรมที่เป็น ARM64 binary ได้โดยตรง

```
┌─────────────────────────────────────────────┐
│  Modular Shell (install/update/uninstall)   │
│              ↓                              │
│  Native C Bootstrapper (execve + glibc)     │
│              ↓                              │
│  opencode (ARM64 binary + .so)              │
└─────────────────────────────────────────────┘
```

## 🚀 ติดตั้ง
ใช้คำสั่งเดียว:
```bash
./install.sh
```

## 🔄 อัปเดต
```bash
./update.sh
```

## 🗑️ ถอนการติดตั้ง
```bash
./uninstall.sh
```

## 🛠️ การใช้งานเบื้องหลัง
โปรแกรมจะถูกติดตั้งที่ `$PREFIX/lib/opencode-v` และตัวสั่งการ (`helper`) จะอยู่ที่ `$PREFIX/bin/opencode` ซึ่งจะรันผ่าน `glibc` dynamic linker โดยอัตโนมัติ

## ❓ Troubleshooting
1. **glibc not found**: ตรวจสอบว่าได้ติดตั้ง `glibc` แล้ว (ต้องใช้ glibc-repo)
2. **permission denied**: ตรวจสอบว่าไฟล์ใน `lib/` มีสิทธิ์การรัน (chmod +x)
3. **TUI เพี้ยน / ไม่มีสี**: ติดตั้ง `xterm-256color` หรือใช้เทอร์มินัลที่รองรับ
4. **SHA256 mismatch**: ตรวจสอบการเชื่อมต่ออินเทอร์เน็ต หรือลบไฟล์ใน `/tmp` แล้วลองใหม่

## 📄 License
MIT
