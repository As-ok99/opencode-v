# WORKLOG — opencode-v (ตรวจซ่อม)

> บันทึกชั่วโมงทำงาน, การวนซ้ำ (loop), การส่งต่อ subagent และผลประเมินภาพรวม
> วันที่: 2026-12-12 · โปรเจกต์: `/data/data/com.termux/files/home/opencode-v`
> สภาพแวดล้อม: Termux ARM64 (aarch64), PREFIX=`/data/data/com.termux/files/usr`, glibc-repo

---

## 1) ชั่วโมงการทำงาน (Wall-clock log)

เวลาเป็นเวลาท้องถิ่น (+07) และเป็นการประมาณจาก timestamp ของไฟล์/ล็อกจริง (ไม่ใช่การจับเวลาด้วยนาฬิกาแยก)

| # | ช่วงเวลา | ระยะเวลา | งานที่ทำ |
|---|----------|----------|----------|
| P0 | 20:56 – 21:02 | ~6 นาที | Audit: อ่านทุกไฟล์, รัน `bash -n`, `shellcheck`, `clang`, ตรวจ Git log/installed state, ตรวจ GitHub release assets จริง (v2.5.1 + SHA256SUMS) |
| P1 | 21:02 – 21:04 | ~2 นาที | ซ่อม SSOT: `lib/env.sh` (ลบ `init_version` ซ้ำ, เลิก hardcode version, เลิกยิง network ตอน source, เพิ่ม path SSOT) |
| P2 | 21:04 – 21:07 | ~3 นาที | ซ่อม download/compile: SHA256 fail-hard, ลบ `local` ซ้ำ, ลบ nested `lib/lib`, Serve-Guardian template, `mkdir -p` ก่อน compile |
| P3 | 21:07 – 21:09 | ~2 นาที | ซ่อม lifecycle: `install.sh` (bootstrap mode/`set -E`/manpage), `update.sh` (installed VERSION/`--force`), `uninstall.sh` (ลบครบ), `lib/deps.sh` (jq/glibc-repo) |
| P4 | 21:09 – 21:13 | ~4 นาที | ทดสอบจริง: sandbox install → uninstall, real install รอบ 2, `opencode doctor`, migrate, serve wrapper (HTTP 200) |
| P5 | 21:13 – 21:15 | ~2 นาที | ซ่อมต่อ: `SCRIPT_DIR` collision ใน lib, ตรวจ musl binary จริง (PT_INTERP), เพิ่ม fail-hard guard, แก้ README/man/LICENSE/VERSION, แก้ CI paths |
| P6 | 21:15 – 21:17 | ~2 นาที | รอบ 3: update → uninstall → reinstall → serve (port 4098) + เก็บ evidence |
| P7 | 21:17 – 21:22 | ~5 นาที | เขียน WORKLOG, รับผลตรวจอิสระจาก subagent, สรุป % |

**รวมเวลาทำงานจริง (wall-clock): ~25–27 นาที** (ไม่รวมเวลารอ subagent ที่ทำงานเบื้องหลัง)

> หมายเหตุ: งานส่วนใหญ่เป็น I/O (อ่านไฟล์/ดาวน์โหลด 126 MB ที่ ~50–75 MB/s) จึงไม่ใช่เวลาคิดล้วน

---

## 2) Loop tracking (เกณฑ์: วนแก้พื้นที่เดิมเกิน 3 รอบ → หยุด + ส่ง @general)

| พื้นที่ | จำนวนรอบที่แก้ | สถานะ | รายละเอียด |
|---------|----------------|--------|------------|
| install/compile (output dir) | 2 | ✅ ปิด | รอบ 1: `clang` เขียน `$PREFIX/bin` ไม่มี dir → รอบ 2: `mkdir -p` ใน `lib/compile.sh` |
| version flow (API ↔ VERSION ↔ installed) | 2 | ✅ ปิด | รอบ 1: en เลิก hardcode + resolve ตอนเรียกใช้; รอบ 2: เขียน installed VERSION หลังติดตั้ง |
| nested `lib/lib` | 1 | ✅ ปิด | เปลี่ยนจาก `cp -a lib lib` เป็น copy ไฟล์รายตัว |
| completion paths | 1 | ✅ ปิด | zsh/fish ย้ายไป path ที่ shell โหลดจริง |
| `SCRIPT_DIR` collision ข้าม lib | 1 | ✅ ปิด | เปลี่ยนเป็น `DOCTOR_DIR` / `MIGRATE_DIR` / `COMPLETIONS_DIR` |
| musl variant | 2 | ✅ ปิด (ด้วย guard) | รอบ 1: ตรวจ binary จริงพบเป็น dynamic link; รอบ 2: fail-hard + แก้ docs (ไม่ติดตั้ง binary ที่รันไม่ได้) |
| uninstall hygiene | 2 | ✅ ปิด | รอบ 1: ลบไฟล์ครบ; รอบ 2: ตรวจ empty dir ที่ใช้ร่วมกับแพ็กเกจอื่น → คงไว้ถูกต้อง |
| serve test harness | 2 | ✅ ปิด | รอบ 1: `pkill -f` ฆ่า shell ตัวเอง; รอบ 2: kill by PID only (บันทึกไว้ในคำสั่งของ general) |
| CI workflow YAML | 1 | ⚠️ ยังไม่ validate | เครื่องนี้ไม่มี `pyyaml`/`yamllint`; ตรวจด้วยตา + แก้ path/output แล้ว |
| **สรุป** | **ไม่มีพื้นที่ใดเกิน 3 รอบ** | — | จึง **ไม่ต้อง escalate** ตามเกณฑ์; แต่สั่ง `@explore` (audit) และ `@general` (verification) เพื่อตรวจอิสระ |

### Escalation protocol ที่ใช้
1. ถ้าพื้นที่ใดต้องแก้รอบที่ 4 → หยุดแตะพื้นที่นั้นทันที
2. ส่ง `@general` พร้อม log ของ 3 รอบที่ล้มเหลว + ขอบเขตไฟล์
3. รอผลตรวจ, บันทึกว่าติด loop ที่ใด, แล้วประเมิน % ใหม่
4. สถานะจริงครั้งนี้: **ไม่ถึงเกณฑ์** (max = 2 รอบ/พื้นที่)

### Subagents
| Agent | Session | บทบาท | ผล |
|-------|---------|-------|-----|
| explore | `ses_d95693e90ffeYPV92wyfFyJV83` | audit อ่านอย่างเดียว หา defect/จุดเสี่ยง loop | (รอผล — จะอัปเดตไฟล์นี้) |
| general | `ses_d956377ecffe6pYB06K9hqwcXb` | รันตรวจซ้ำ + ประเมิน % อิสระ | (รอผล — จะอัปเดตไฟล์นี้) |

---

## 3) Defects ที่ซ่อมแล้ว (สรุป)

### P0 (ทำให้ติดตั้ง/ใช้งานพัง)
1. `lib/env.sh` — นิยาม `init_version` ซ้ำ 2 ครั้ง (ตัวแรกถูกทับ) และ hardcode `OT_VERSION="2.4.5"` → `update.sh` ไม่มีวันอัปเดต
2. `lib/download.sh` — `cp -a "$DL_DIR" "$parent_dir/lib"` สร้าง `lib/opencode-v/lib/lib/` (ยืนยันของจริงในเครื่องก่อนซ่อม)
3. `lib/compile.sh` — ไม่มี `mkdir -p "$PREFIX/bin"` → build ล้มเมื่อ prefix ใหม่/sandbox
4. `install.sh` — one-liner `curl | bash` ใช้ไม่ได้ (ไม่มี `lib/` ข้างไฟล์) → เพิ่ม bootstrap mode (clone → รัน)
5. `update.sh` — เทียบ version ผิดไฟล์ (repo VERSION) → อ่าน `$PREFIX/lib/opencode-v/VERSION`
6. `uninstall.sh` — ไม่ลบ completions/manpage/doctor/migrate/VERSION (AC-6 ไม่ผ่าน)
7. `lib/migrate.sh` — ใช้ `/tmp` (ไม่มีในเครื่องนี้) และอ่าน+เขียนไฟล์ temp เดียวกันในสเต็ป 2 → JSON พัง
8. Serve-Guardian wrapper — hardcode `/data/data/...` (ผิด R-11) → resolve prefix จากตำแหน่งไฟล์
9. `lib/deps.sh` — ไม่ติดตั้ง `jq` (migrate พัง) และจัดการ glibc-repo ไม่ครบ

### P1
10. CI ทั้ง 3 workflow ใช้ `-DPREFIX` (โค้ดอ่าน `OT_PREFIX`) → แก้เป็น `-DOT_PREFIX`
11. CI `verify-checksums` source `env.sh` แล้ว `OT_BIN_URL` ว่าง (หลังเลิก init ตอน source) → เรียก `init_version`
12. `deb-build.yml` — zsh/fish completion ไปลง bash-completion, `prerm` path ผิด, ไม่มี runtime scripts/`VERSION`/manpage, job `publish-deb` อ่าน `needs...outputs.VERSION` ที่ไม่ได้ประกาศ
13. root `doctor.sh` — `source "$SCRIPT_DIR/env.sh"` ชี้ไฟล์ที่ไม่มี (พังทันที) และเป็นสำเนาเก่าของ `lib/doctor.sh` → ลบ
14. root `serve` — ไฟล์ placeholder ที่ทำให้สับสน → ลบ
15. `SCRIPT_DIR` ชนกันระหว่าง `install.sh` กับ `lib/*.sh` ที่ถูก source
16. musl variant — binary upstream เป็น dynamic link (`/lib/ld-musl-aarch64.so.1`) ไม่ใช่ static ตามที่ README อ้าง → fail-hard + แก้ docs
17. `LICENSE` มีแค่คำว่า `MIT` (4 ไบต์) → ใส่ MIT ฉบับเต็ม
18. `VERSION` ค้าง 2.4.5 ขณะ upstream 2.5.1 → อัปเดตเป็น fallback pin 2.5.1
19. `man/opencode-v.1` — SYNOPSIS ใช้ `opencode-v` (ไม่มีคำสั่งนี้), hardcode version, path completion เก่า
20. README one-liner ชี้ branch `main` แต่ default branch คือ `master` → แก้ทั้ง README/workflows/apt-repo

### P2
21. `lib/download.sh` — `local expected_hash` ซ้ำ, ใช้ `grep` แบบ substring → `grep -F " $OT_ASSET_NAME"`
22. `lib/migrate.sh` — prompt กิน stdin ในโหมด non-interactive, `$?` หลัง assignment, backups header ซ้ำ
23. `lib/doctor.sh` — `local` ซ้ำในสโคปเดียว, path completion เก่า, ไม่ตรวจ `jq`
24. `lib/doctor.sh` — หา VERSION ไม่เจอเมื่อติดตั้งจริง (ขาด `$script_dir/VERSION`)
25. `src/helper.c` — ไม่ include `<alloca.h>`, คำนวณ ld path ซ้ำ, ไม่มีข้อความ error เมื่อ binary หาย
26. `apt-repo/repo-setup.sh` — `REPO_URL` ชี้ release asset ที่ไม่มี → ชี้ GitHub Pages

---

## 4) ผลทดสอบ 3 รอบ (evidence)

| รอบ | ขอบเขต | ผล | Evidence |
|-----|--------|-----|----------|
| 1 | Static / Compile | **PASS** | `bash -n` ทุกไฟล์ OK · `shellcheck -S warning` clean · `clang -O2 -Wall -Wextra -Werror -fsyntax-only` clean |
| 2 | Fresh Install | **PASS** | `./install.sh` EXIT=0 (sandbox + real) · `opencode --version` → `opencode v2.5.1` · `opencode --help`/`debug paths` OK · `opencode doctor` → Passed 23 / Warnings 0 / Failed 0 · serve → HTTP 200 ทั้ง `/` และ `/global/health` |
| 3 | Update/Uninstall/Reinstall | **PASS** | `update.sh` → up-to-date (2.5.1) · `uninstall.sh` → ไม่มีไฟล์ค้างใน `$PREFIX` · reinstall EXIT=0 · `opencode --version` ใช้งานได้ · serve wrapper ทำงาน (port 4098) |

### Evidence เพิ่มเติม (negative tests)
- SHA256 mismatch → `[ERROR] Checksum mismatch` + exit 1 (ทดสอบด้วย curl shim + sums ปลอม)
- SHA256 ถูกต้อง → ติดตั้งสำเร็จ (ทดสอบชุดเดียวกัน)
- `OT_VARIANT=musl` โดยไม่มี loader → fail-hard พร้อมข้อความ (exit 1)
- musl asset จริง: `PT_INTERP=/lib/ld-musl-aarch64.so.1` (ยืนยันด้วย ELF parser)

---

## 5) ไฟล์ที่เปลี่ยน

```
 M .github/workflows/ci.yml
 M .github/workflows/deb-build.yml
 M .github/workflows/publish.yml
 M .github/workflows/release.yml
 M LICENSE
 M README.md
 M VERSION
 M apt-repo/repo-setup.sh
 M install.sh
 M lib/compile.sh
 M lib/completions.sh
 M lib/deps.sh
 M lib/doctor.sh
 M lib/download.sh
 M lib/env.sh
 M lib/migrate.sh
 M man/opencode-v.1
 M src/helper.c
 M uninstall.sh
 M update.sh
 D doctor.sh   (root — พัง/ซ้ำ)
 D serve       (root — placeholder)
?? WORKLOG.md
```

---

## 6) ประเมินภาพรวม (Completion %)

| ด้าน | % | เหตุผล |
|------|---|--------|
| Install flow | 97% | ผ่านจริงทั้ง sandbox/real/one-liner path (bootstrap ยังไม่ได้เทสต์ end-to-end เพราะโค้ดใหม่ยังไม่ถูก push) |
| Version / update flow | 95% | API ↔ VERSION ↔ installed VERSION สอดคล้อง; `--force` ทำงาน |
| Uninstall hygiene | 98% | ไม่มีไฟล์ค้าง; dir ที่ใช้ร่วมกับแพ็กเกจอื่นถูกเก็บอย่างถูกต้อง |
| Runtime (bootstrapper/serve/doctor) | 93% | glibc path ผ่าน; musl ถูก guard; TUI ยังไม่ได้ตรวจด้วยตา (headless) |
| Docs | 90% | README/man/LICENSE ตรงกับพฤติกรรมจริง; ยังไม่มี changelog entry |
| CI | 70% | แก้ path/output แล้ว แต่ YAML ยังไม่ถูก parse ด้วยเครื่องมือในเครื่องนี้ และ Pages/gh-pages สองกลไกยังขัดกัน |
| **รวม (ถ่วงน้ำหนักเท่างาน)** | **~92%** | งานติดตั้ง/เรียกใช้/ถอนสมบูรณ์; ความเสี่ยงเหลือที่ CI + การ push + apt-repo |

> % นี้จะถูกปรับหลังได้รับผลจาก `@general` (independent verification)

---

## 6.1) เซสชันแก้ซ้ำ 2026-12-13 — "เปิดไม่ขึ้น" + internal server spawn

**อาการ:** `opencode models` / `auth list` / `stats` รายงาน `Server process exited with code 127` และ stderr: `serve: error while loading shared libraries: serve: cannot open shared object file` — TUI (`opencode` เปล่า) ใช้ service เดียวกันจึง "เปิดไม่ขึ้น" ในทางปฏิบัติ

**Root cause (ยืนยันด้วย evidence จริง 3 ชั้น):**
1. Repro ตรง: `ld-linux-aarch64.so.1 --library-path ... serve` ให้ message + exit 127 เหมือนเป๊ะ
2. Bootstrapper เดิม exec ผ่าน loader → `/proc/self/exe` = **loader** (ไม่ใช่ binary)
3. แกะ JS ที่ฝังใน binary: opencode spawn บริการเบื้องหลังด้วย `realPath(process.execPath)` + hardlink + `[<execPath>, "serve"]` → เมื่อ execPath = loader จึงได้ `[loader, "serve"]` → loader หาไฟล์ชื่อ `serve` ไม่เจอ → 127

**Fix (3 ไฟล์):**
- `lib/download.sh` — เพิ่ม `patch_binary()`: patchelf ตั้ง PT_INTERP → `$PREFIX/glibc/lib/ld-linux-aarch64.so.1` และ RPATH → `$PREFIX/glibc/lib` (ทำหลังตรวจ SHA256 ตาม R-20; musl-aware)
- `src/helper.c` — เปลี่ยนเป็น **direct exec** `TARGET_BIN` (argv passthrough) เพื่อให้ `/proc/self/exe` = binary จริง; คง sanitize_env + ตรวจ error + errno ครบ (R-13)
- `lib/deps.sh` — เพิ่ม `patchelf` ในรายการแพ็กเกจ

**ผลทดสอบหลัง fix (evidence):**
| รอบ | ผล | Evidence |
|-----|-----|----------|
| Static | PASS | `bash -n` 13 ไฟล์ · `clang -O2 -Wall -Wextra -Werror -fsyntax-only` clean |
| Install (มี patch step) | PASS | `./install.sh` exit 0 · log: `Patching PT_INTERP/RPATH -> .../ld-linux-aarch64.so.1` |
| ฟังก์ชันที่เคยพัง | PASS | `models` exit 0 (ลิสต์ได้) · `auth list` · `stats` · `session list` · `mcp list` ทั้งหมด exit 0 |
| TUI (headless pty) | PASS | `script -qec "timeout 10 opencode"` → exit 124 (รันค้างจน timeout ไม่ crash) + render 10.4 KB escape codes, marker "OpenCode" ×9 |
| LLM roundtrip | PASS* | `opencode run -m opencode/mimo-v2.6-flash-free` → ถึง agent + model จริง ตอบ quota "Free usage limit reached" (error ระดับบริการ ไม่ใช่ crash) |
| serve | PASS | HTTP 200 ทั้ง `/` และ `/global/health` หลังแก้ + kill by PID |
| Lifecycle | PASS | `update.sh` up-to-date · `uninstall.sh` สะอาด 6/6 · reinstall exit 0 · `models` ใช้ได้ทันที |
| doctor | PASS | Passed 23 / Warnings 0 / Failed 0 |

**Loop tracking เพิ่มเติม:** PT_INTERP/spawn พื้นที่เดียว แก้ 2 รอบ (รอบ 1: patch อย่างเดียวยังพังเพราะ bootstrapper ยัง exec ผ่าน loader — LD_DEBUG เผย LD_PRELOAD ของ Termux ต้องการ libc.so เป็น linker script; รอบ 2: เปลี่ยน bootstrapper เป็น direct exec → ปิด) — ไม่ถึงเกณฑ์ escalate

**เกร็ดเทคนิค:** ทดสอบ binary patched แบบ exec ตรงจาก shell ต้อง `env -u LD_PRELOAD` — `libtermux-exec-ld-preload.so` (bionic) ถูก glibc loader โหลดแล้วไปตามหา `libc.so` ที่เป็น linker script → "invalid ELF header" ใน bootstrapper จริงไม่มีปัญหาเพราะ `sanitize_env()` unset LD_PRELOAD ก่อน execve อยู่แล้ว

---

## 7) งานที่ยังเหลือ / ความเสี่ยง

1. **ต้อง `git push`** — one-liner จาก raw URL จะยังได้โค้ดเก่าจนกว่าจะ push (repo default branch = `master`)
2. **CI YAML ยังไม่ validate** — เครื่องไม่มี pyyaml/yamllint; ควรให้ GitHub Actions รันจริง
3. **APT repo / GitHub Pages** — `deb-build.yml` ใช้ `peaceiris/actions-gh-pages` ขณะ `publish.yml` ใช้ `actions/deploy-pages` (Pages source ขัดกัน) ควรเลือกกลไกเดียว
4. **musl** — ถูกปิดด้วย guard; ถ้าจะรองรับจริงต้อง ship musl loader หรือใช้ proot
5. **TUI/สี** — ตรวจแบบ headless ไม่ได้; `TERM`/`COLORTERM` ถูก set ไว้แล้ว
6. **Config dir** — `~/.config/opencode-v` ถูกสร้างระหว่างทดสอบ (ค่าเริ่มต้น) และถูกเก็บตอน uninstall ตามดีไซน์
