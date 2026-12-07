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

หรือ one-liner:
```bash
curl -fsSL https://raw.githubusercontent.com/As-ok99/opencode-v/main/install.sh | bash
```

## 🔄 อัปเดต
```bash
./update.sh
```
*ตรวจสอบเวอร์ชันล่าสุดจาก GitHub API อัตโนมัติ*

## 🗑️ ถอนการติดตั้ง
```bash
./uninstall.sh
```

## 🐚 Shell Completions
ติดตั้งอัตโนมัติตอน `./install.sh` รองรับ:
- **bash** → `$PREFIX/share/bash-completion/completions/opencode`
- **zsh** → `$PREFIX/share/bash-completion/completions/_opencode`
- **fish** → `$PREFIX/share/bash-completion/completions/opencode.fish`

ใช้งาน:
```bash
opencode <TAB>  # แสดงคำสั่งย่อย
opencode --log-level <TAB>  # แสดงระดับ log
opencode debug <TAB>  # แสดง debug subcommands
```

## 🛠️ การใช้งานเบื้องหลัง
โปรแกรมจะถูกติดตั้งที่ `$PREFIX/lib/opencode-v` และตัวสั่งการ (`helper`) จะอยู่ที่ `$PREFIX/bin/opencode` ซึ่งจะรันผ่าน `glibc` dynamic linker โดยอัตโนมัติ

โครงสร้างไฟล์ที่ติดตั้ง:
```
$PREFIX/lib/opencode-v/
├── bin/
│   ├── opencode      # ARM64 binary
│   └── serve         # Serve-Guardian wrapper
├── lib/              # shared libraries (ถ้ามี)
└── ...
$PREFIX/bin/opencode  # Native bootstrapper (C)
$PREFIX/share/bash-completion/completions/
├── opencode          # bash completion
├── _opencode         # zsh completion
└── opencode.fish     # fish completion
```

## ⚙️ Features

| Feature | Description |
|---------|-------------|
| **Auto-version detection** | ดึงเวอร์ชันล่าสุดจาก GitHub API `releases/latest` อัตโนมัติ |
| **Serve-Guardian** | Wrapper `serve` ที่ inject `OPENCODE_DISABLE_FILEWATCHER=1` + sanitize env |
| **Full Environment Sanitizer** | `unsetenv()` 9 ตัวแปร (LD_PRELOAD, LD_LIBRARY_PATH, etc.) |
| **SSL/TLS Ready** | `SSL_CERT_FILE` ชี้ไปที่ Termux cert.pem |
| **SHA256 Verified** | ตรวจสอบ checksum ก่อนแตกไฟล์ทุกครั้ง |
| **Clean Install/Update/Uninstall** | ไม่มีไฟล์ค้างใน $PREFIX |
| **Shell Completions** | bash, zsh, fish ติดตั้งอัตโนมัติ |

## ❓ Troubleshooting
1. **glibc not found**: ตรวจสอบว่าได้ติดตั้ง `glibc` แล้ว (ต้องใช้ glibc-repo)
2. **permission denied**: ตรวจสอบว่าไฟล์ใน `lib/` มีสิทธิ์การรัน (chmod +x)
3. **TUI เพี้ยน / ไม่มีสี**: ติดตั้ง `xterm-256color` หรือใช้เทอร์มินัลที่รองรับ
4. **SHA256 mismatch**: ตรวจสอบการเชื่อมต่ออินเทอร์เน็ต หรือลบไฟล์ใน `/tmp` แล้วลองใหม่
5. **serve restart loop**: ใช้ `OPENCODE_DISABLE_FILEWATCHER=1` (Serve-Guardian จัดการให้อัตโนมัติ)
6. **completion ไม่ทำงาน**: `source $PREFIX/share/bash-completion/completions/opencode` หรือ restart shell

## 🏗️ สถาปัตยกรรม

```
┌─────────────────────────────────────────────┐
│  Modular Shell (install/update/uninstall)   │
│  ├── lib/env.sh          (OT_* namespace)   │
│  ├── lib/download.sh     (GitHub API + SHA256)│
│  ├── lib/compile.sh      (clang + OT_* macros)│
│  ├── lib/completions.sh  (bash/zsh/fish)    │
│  └── ...                                  │
│              ↓                              │
│  Native C Bootstrapper (helper.c)           │
│  ├── Full Environment Sanitizer (9 unsetenv)│
│  ├── SSL_CERT_FILE + OPENCODE_DISABLE_*     │
│  └── execve via glibc dynamic linker        │
│              ↓                              │
│  opencode (ARM64 binary + Serve-Guardian)   │
└─────────────────────────────────────────────┘
```

## 🔗 Related Projects
- [opencode-office-3d](https://github.com/As-ok99/opencode-office-3d) - 3D Observatory for OpenCode sessions
- [bd-loser/opencode-bionic](https://github.com/bd-loser/opencode-bionic) - Native Bionic builds
- [Spectra010s/opencode-termux](https://github.com/Spectra010s/opencode-termux) - Native bionic builds

## 📄 License
MIT