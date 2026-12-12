<div align="center">

# 🟣 opencode-v

**Native OpenCode Installer for Termux** — glibc/musl dual-variant, zero-dependency bootstrapper

[![Version](https://img.shields.io/github/v/release/As-ok99/opencode-v?color=8b5cf6&label=version&style=flat-square)](https://github.com/As-ok99/opencode-v/releases)
[![Platform](https://img.shields.io/badge/platform-Termux%20(aarch64)-8b5cf6?style=flat-square)](https://termux.dev)
[![License](https://img.shields.io/badge/license-MIT-8b5cf6?style=flat-square)](LICENSE)
[![Build](https://img.shields.io/badge/build-passing-8b5cf6?style=flat-square)](#)

</div>

---

## 🎯 ภาพรวม

`opencode-v` คือระบบติดตั้ง **OpenCode** แบบ native บน Termux (ARM64) ที่:

| คุณสมบัติ | รายละเอียด |
|-----------|------------|
| **Dual Variant** | รองรับ **glibc** (default) และ **musl** (ต้องมี musl loader) |
| **Auto Version** | ดึง version ล่าสุดจาก GitHub API `releases/latest` อัตโนมัติ |
| **Native Bootstrapper** | C helper (`helper.c`) → `execve` ผ่าน dynamic linker ที่ตรง variant |
| **Serve-Guardian** | Wrapper `serve` inject `OPENCODE_DISABLE_FILEWATCHER=1` + sanitize env |
| **Full Env Sanitizer** | `unsetenv()` 9 ตัวแปร (LD_PRELOAD, LD_LIBRARY_PATH, LD_AUDIT, …) |
| **SSL/TLS Ready** | `SSL_CERT_FILE` ชี้ไปที่ Termux `cert.pem` |
| **SHA256 Verified** | ตรวจสอบ checksum ก่อนแตกไฟล์ทุกครั้ง |
| **Clean Lifecycle** | Install / Update / Uninstall — ไม่มีไฟล์ค้าง |
| **Completions** | bash, zsh, fish ติดตั้งอัตโนมัติ |
| **Manpage** | `man opencode-v` พร้อมใช้งาน |
| **Config Migration** | `opencode-v migrate` ย้าย config รุ่นเก่า → ใหม่ |

---

## 🟣 Visual Brand Direction

> **Color Palette** — *Unified across docs, CLI, diagrams*

| Role | Hex | Usage |
|------|-----|-------|
| **Primary** | `#8b5cf6` | Headers, accents, links, badges |
| **Primary Dark** | `#7c3aed` | Hover/active states |
| **Surface** | `#1e1e2e` | Code blocks, terminals |
| **Surface Light** | `#282a36` | Tables, cards |
| **Text** | `#cdd6f4` | Body text |
| **Muted** | `#6c7086` | Secondary info |
| **Success** | `#a6e3a1` | Pass/check marks |
| **Warning** | `#f9e2af` | Warnings |
| **Error** | `#f38ba8` | Failures |

**Typography**: JetBrains Mono / Fira Code (monospace), Inter (UI)  
**Icon Style**: Lucide / Phosphor — clean, 2px stroke  
**Diagram Theme**: Dark mode first, rounded nodes, glow accents

---

## 🏗️ สถาปัตยกรรมระบบ (3D System View)

```mermaid
flowchart TB
    subgraph USER["👤 User Space"]
        CLI["🟣 opencode-v<br/>CLI Entry Point"]
    end

    subgraph SHELL["📦 Modular Shell Layer"]
        direction TB
        ENV["lib/env.sh<br/>OT_* namespace<br/>variant detection"]
        DL["lib/download.sh<br/>GitHub API + SHA256<br/>variant-aware asset"]
        CMP["lib/compile.sh<br/>clang + OT_* macros<br/>variant define"]
        COMP["lib/completions.sh<br/>bash/zsh/fish"]
        DOC["lib/doctor.sh<br/>health checks<br/>variant-aware"]
        MIG["lib/migrate.sh<br/>config migration"]
    end

    subgraph BOOT["⚙️ Native C Bootstrapper"]
        direction TB
        HELPER["src/helper.c<br/>runtime variant detect<br/>9× unsetenv + SSL"]
        EXEC["execve()<br/>glibc / musl linker"]
    end

    subgraph BIN["📦 opencode Binary"]
        direction TB
        BIN_MAIN["opencode<br/>ARM64 binary"]
        BIN_SERVE["serve<br/>Serve-Guardian wrapper<br/>dynamic linker detect"]
    end

    subgraph FS["💾 Installed Filesystem"]
        direction TB
        PREFIX_BIN["$PREFIX/bin/opencode<br/>native bootstrapper"]
        PREFIX_LIB["$PREFIX/lib/opencode-v/<br/>bin/, lib/, VERSION"]
        PREFIX_MAN["$PREFIX/share/man/man1/<br/>opencode-v.1"]
        PREFIX_COMP["$PREFIX/share/bash-completion/<br/>completions/opencode*"]
    end

    CLI --> ENV
    ENV --> DL
    ENV --> CMP
    ENV --> COMP
    ENV --> DOC
    ENV --> MIG
    DL --> BIN
    CMP --> HELPER
    HELPER --> EXEC
    EXEC --> BIN_MAIN
    EXEC --> BIN_SERVE
    BIN_MAIN --> PREFIX_LIB
    BIN_SERVE --> PREFIX_LIB
    HELPER -.-> PREFIX_BIN
    COMP -.-> PREFIX_COMP
    DOC -.-> PREFIX_LIB
    MIG -.-> PREFIX_LIB
    ENV -.-> PREFIX_MAN

    classDef primary fill:#8b5cf6,color:#1e1e2e,stroke:#7c3aed,stroke-width:2px,rx:8px;
    classDef shell fill:#282a36,color:#cdd6f4,stroke:#8b5cf6,stroke-width:1.5px,rx:6px;
    classDef boot fill:#1e1e2e,color:#a6e3a1,stroke:#a6e3a1,stroke-width:2px,rx:6px;
    classDef bin fill:#282a36,color:#f9e2af,stroke:#f9e2af,stroke-width:1.5px,rx:6px;
    classDef fs fill:#1e1e2e,color:#6c7086,stroke:#6c7086,stroke-width:1px,rx:6px,stroke-dasharray: 4 4;

    class CLI primary;
    class ENV,DL,CMP,COMP,DOC,MIG shell;
    class HELPER,EXEC boot;
    class BIN_MAIN,BIN_SERVE bin;
    class PREFIX_BIN,PREFIX_LIB,PREFIX_MAN,PREFIX_COMP fs;
```

<details>
<summary>🔍 <strong>Legend / คำอธิบายโหนด</strong></summary>

| Layer | Node | Role |
|-------|------|------|
| **Shell** | `lib/env.sh` | Single source of truth: `OT_*` vars, variant auto-detect, version init |
| | `lib/download.sh` | Fetch binary + SHA256, generate **dynamic** Serve-Guardian wrapper |
| | `lib/compile.sh` | Clang compile `helper.c` with `-DOT_VARIANT_MUSL=0/1` |
| | `lib/completions.sh` | Generate bash/zsh/fish completions |
| | `lib/doctor.sh` | Health checks (libc, paths, versions, network, serve wrapper) |
| | `lib/migrate.sh` | Config migration v1→v2, backup/restore |
| **Bootstrapper** | `src/helper.c` | Runtime variant detect → pick linker → `unsetenv` 9 vars → `execve` |
| **Binary** | `opencode` | ARM64 binary (glibc, หรือ musl เมื่อมี loader) |
| | `serve` | Wrapper: detects linker at runtime, sanitizes env, disables filewatcher |
| **Filesystem** | `$PREFIX/bin/opencode` | Installed native bootstrapper |
| | `$PREFIX/lib/opencode-v/` | Binary, libs, VERSION, doctor.sh, migrate.sh |
| | `$PREFIX/share/man/man1/opencode-v.1` | Manual page |
| | `$PREFIX/share/bash-completion/completions/` | Shell completions |

</details>

---

## 🚀 ติดตั้ง

### One-liner (แนะนำ)
```bash
curl -fsSL https://raw.githubusercontent.com/As-ok99/opencode-v/master/install.sh | bash
```
> `install.sh` ตรวจพบว่าไม่มีโฟลเดอร์ `lib/` ข้างไฟล์ (กรณี pipe) แล้วจะ clone repo
> ลง temp dir และรันตัวติดตั้งจริงให้อัตโนมัติ (ต้องมี `git`)

### หรือ Clone แล้วรัน
```bash
git clone https://github.com/As-ok99/opencode-v.git
cd opencode-v
./install.sh
```

### ตัวเลือก Variant (glibc / musl)
```bash
# glibc (default, ใช้ glibc dynamic linker จาก glibc-repo)
./install.sh

# musl (ต้องมี musl loader ในเครื่องก่อน)
OT_VARIANT=musl ./install.sh
```

> **หมายเหตุสำคัญ**: binary musl ของ upstream เป็น **dynamic link** (PT_INTERP =
> `/lib/ld-musl-aarch64.so.1`) ไม่ใช่ static — Termux ใช้ bionic จึงไม่มีความสามารถนี้
> โดยปริยาย `./install.sh` จะ **fail-hard** พร้อมข้อความชัดเจน ถ้าเลือก `OT_VARIANT=musl`
> แล้วไม่มี loader ที่ `$PREFIX/lib/ld-musl-aarch64.so.1`
> วิธีที่แนะนำคือใช้ glibc variant (ค่าเริ่มต้น)

---

## 🔄 อัปเดต
```bash
./update.sh          # อัปเดตเมื่อมีเวอร์ชันใหม่
./update.sh --force  # ดาวน์โหลดซ้ำ + refresh scripts/completions
```
*ตรวจสอบเวอร์ชันล่าสุดจาก GitHub API อัตโนมัติ + variant-aware*

> เวอร์ชันที่ติดตั้งจริงถูกบันทึกไว้ที่ `$PREFIX/lib/opencode-v/VERSION`
> ถ้า API ใช้งานไม่ได้ จะ fallback ไปที่ไฟล์ `VERSION` ใน repo
> ต้องการล็อกเวอร์ชันเอง: `OT_VERSION=2.5.1 ./install.sh`

---

## 🗑️ ถอนการติดตั้ง
```bash
./uninstall.sh
```
*ล้างไฟล์ทั้งหมด: binary, libs, completions, manpage, config migration scripts*

---

## 🛠️ คำสั่งหลัก

| คำสั่ง | ฟังก์ชัน |
|---------|----------|
| `opencode` | รัน OpenCode (ผ่าน native bootstrapper) |
| `opencode serve` | รันผ่าน Serve-Guardian wrapper |
| `opencode doctor` | Health check ระบบครบวงจร |
| `opencode migrate` | Config migration (status / run / rollback) |
| `opencode --version` | แสดงเวอร์ชัน |
| `opencode --help` | แสดงความช่วยเหลือ |
| `man opencode-v` | อ่านคู่มือ |

---

## 🐚 Shell Completions
ติดตั้งอัตโนมัติตอน `./install.sh`:
- **bash** → `$PREFIX/share/bash-completion/completions/opencode`
- **zsh** → `$PREFIX/share/zsh/site-functions/_opencode`
- **fish** → `$PREFIX/share/fish/vendor_completions.d/opencode.fish`

```bash
opencode <TAB>           # แสดงคำสั่งย่อย
opencode --log-level <TAB>  # แสดงระดับ log
opencode debug <TAB>     # แสดง debug subcommands
```

---

## 📂 โครงสร้างไฟล์ที่ติดตั้ง

```
$PREFIX/
├── bin/
│   └── opencode                 # 🟣 Native C bootstrapper
├── lib/opencode-v/
│   ├── bin/
│   │   ├── opencode             # ARM64 binary (glibc/musl)
│   │   └── serve                # Serve-Guardian wrapper
│   ├── lib/
│   │   ├── colors.sh            # ANSI color codes
│   │   ├── env.sh               # OT_* namespace (SSOT)
│   │   ├── logging.sh           # Logging functions
│   │   ├── doctor.sh            # Health check script
│   │   └── migrate.sh           # Config migration script
│   └── VERSION                  # Version file
├── share/
│   ├── man/man1/
│   │   └── opencode-v.1         # 📖 Manual page
│   └── bash-completion/completions/
│       └── opencode             # bash
├── share/zsh/site-functions/
│   └── _opencode                # zsh
├── share/fish/vendor_completions.d/
│   └── opencode.fish            # fish
└── etc/tls/cert.pem             # SSL cert (Termux default)
```

---

## ⚙️ Variant Architecture Deep Dive

```mermaid
sequenceDiagram
    participant User
    participant CLI as opencode-v (bootstrapper)
    participant Helper as helper.c
    participant Linker as Dynamic Linker
    participant Binary as opencode binary

    User->>CLI: opencode [args]
    CLI->>Helper: execve(helper)
    Helper->>Helper: detect_variant()<br/>(check ld-musl / ld-linux)
    alt musl variant
        Helper->>Linker: ld-musl-aarch64.so.1
        Linker->>Binary: exec (musl dynamic)
    else glibc variant
        Helper->>Linker: ld-linux-aarch64.so.1
        Linker->>Binary: exec (glibc)
    end
    Binary-->>User: OpenCode running

    Note over Helper: unsetenv 9 vars<br/>LD_PRELOAD, LD_LIBRARY_PATH,<br/>LD_AUDIT, LD_DEBUG,<br/>LD_DEBUG_OUTPUT, LD_BIND_NOW,<br/>LD_PROFILE, LD_ASSUME_KERNEL,<br/>GLIBC_TUNABLES
    Note over Helper: setenv SSL_CERT_FILE<br/>OPENCODE_DISABLE_FILEWATCHER=1
```

---

## 🩺 Doctor — Health Check

```bash
opencode doctor
# หรือ
bash "$PREFIX/lib/opencode-v/doctor.sh"
```

**Checks performed:**
- ✅ Architecture (aarch64)
- ✅ Termux PREFIX
- ✅ libc availability (glibc & musl)
- ✅ Required binaries (clang, curl, tar)
- ✅ Installation paths (binary, libs, bootstrapper)
- ✅ Shell completions (bash/zsh/fish)
- ✅ VERSION file consistency
- ✅ GitHub API / Releases connectivity
- ✅ Serve-Guardian wrapper (env sanitization + linker)
- ✅ Version up-to-date check

---

## 🔧 Troubleshooting

| ปัญหา | วิธีแก้ |
|--------|---------|
| **glibc not found** | ติดตั้ง `pkg install glibc` (ต้องเพิ่ม glibc-repo) |
| **musl loader missing** | ใช้ glibc variant (default) — musl build ของ upstream เป็น dynamic link ต้องมี loader ที่ `$PREFIX/lib/ld-musl-aarch64.so.1` |
| **permission denied** | `chmod +x` ไฟล์ใน `lib/` และ `src/helper.c` compile ใหม่ |
| **TUI เพี้ยน/ไม่มีสี** | ติดตั้ง `xterm-256color` หรือใช้ terminal ที่รองรับ 256-color |
| **SHA256 mismatch** | ตรวจสอบอินเทอร์เน็ต/proxy แล้วรันใหม่ (ไฟล์ดาวน์โหลดอยู่ใน temp dir ที่ถูกลบอัตโนมัติ) |
| **serve restart loop** | Serve-Guardian จัดการ `OPENCODE_DISABLE_FILEWATCHER=1` ให้อัตโนมัติ |
| **completion ไม่ทำงาน** | `source $PREFIX/share/bash-completion/completions/opencode` หรือ restart shell |
| **`jq: command not found`** | `pkg install jq` (จำเป็นสำหรับ `opencode migrate`) |
| **update.sh บอก up-to-date ตลอด** | ตรวจ `$PREFIX/lib/opencode-v/VERSION` และ network ไป `api.github.com` |
| **man page not found** | `mandb` หรือ reinstall `./install.sh` |

---

## 🔗 Related Projects

| Project | Description |
|---------|-------------|
| [opencode-office-3d](https://github.com/As-ok99/opencode-office-3d) | 3D Observatory for OpenCode sessions |
| [bd-loser/opencode-bionic](https://github.com/bd-loser/opencode-bionic) | Native Bionic builds |
| [Spectra010s/opencode-termux](https://github.com/Spectra010s/opencode-termux) | Native bionic builds |

---

## 📄 License

MIT — see [LICENSE](LICENSE) for details.

---

<div align="center">

**Made with 🟣 for Termux** • [Report Issue](https://github.com/As-ok99/opencode-v/issues) • [Discussions](https://github.com/As-ok99/opencode-v/discussions)

</div>