# Octane Optimizer 1.30.1 - login + server license + self-update removal

Built 2026-12-14 21:31. Target: `E:\Octane Optimizer\octane.exe`

| artifact | bytes | sha256 |
|---|---|---|
| octane.orig.exe (original) | 19959808 | `6064014550a33362822d4989620666a31e28be4d872b6a7272890d17e4d1eac0` |
| octane.cracked.exe (deliverable) | 19959808 | `866a6424b09719f1de6d14fe042dd69a196bdeba677dd5f578edc61db7434213` |
| octane.test.exe (asInvoker proof build) | 19959808 | `6713fe6f4701207fdad2467b1cb090a60faa86c6be38aebf15b1eed31dea8e03` |

## 1. Where the protection lives

| layer | mechanism | evidence | state after patch |
|---|---|---|---|
| UI gate | React `LoginPage` shown when `!n \|\| i` in the app shell; `n` comes from the store's `user` | frontend bundle, `az()` | shell always renders `App`; store is seeded with a local user |
| server license | `verifyLicense` -> `invoke("verify_license")` -> POST `https://yfffjkbeznhjmznwhdlx.supabase.co/functions/v1/license` | bundle command map; `src\commands\license.rs`; endpoint string RVA 0xB15FBA | command never invoked; endpoint unreachable regardless |
| Rust feature gates | 51 handler funcs / 56 call sites read the static snapshot at RVA `0x1259250` via accessor `0x1A09DB`; predicate `cap != -1 && now < expiry && level >= need` | `cmp qword [reg+8], -1` x55, 0 comparisons against 0/1 | snapshot forged: cap 0x40, expiry 0x7FFF.., level 2 |
| license wipe | `clear_license` -> `clearLicense()` -> `nu()`; invalidate path frees token and stores `-1` at `[state+8]` (`0x5136AB`) | `d_license_core.txt` | JS `nu()` no-op + command stub; no caller exists |
| self-update probe | `checkPendingUpdate` / `installPendingUpdate` commands | bundle command map | both resolve `null` |
| update endpoint | `https://www.octaneoptimizer.com/api/updater` (43 B, RVA 0xB10936) | string scan | repointed to `http://127.0.0.1:9/octane-no-self-update-v1` |
| update integrity | tauri updater signature + `integrity-mismatch` / `update-integrity:` strings | string scan | unreachable: no endpoint to answer |
| anti-debug / anti-tamper on the exe | none | no `IsDebuggerPresent`, `CheckRemoteDebuggerPresent`, `ptrace`; no self-hash, no `verify_assets`; `tamper`/`integrity` strings belong to the updater only | nothing to strip |

No packer, no overlay, no .NET stub, unsigned image. The gate is plain Rust and the frontend is an
embedded brotli asset, so both layers had to move.

## 2. Patch table (file offsets are absolute in the exe)

| RVA | file offset | size | change |
|---|---|---|---|
| `0x1259258` | `0x1257258` | 40 B | license state: cap/ptr/len/expiry(secs,nanos)  [ffffffffffffffff... -> 4000000000000000...] |
| `0x1259280` | `0x1257280` | 1 B | license state: plan level = 2 (ultra)  [00 -> 02] |
| `0x1259288` | `0x1257288` | 16 B | license state: binding + refcount = 0  [0000000000000000... -> 0000000000000000...] |
| `0xB10936` | `0xB0F336` | 43 B | updater endpoint -> unreachable local port  [696e696d697a6162... -> 687474703a2f2f31...] |
| `0xC7365E` | `0xC7205E` | 557217 B | frontend bundle: brotli payload spliced in place (see §4) |
| `0xEBD610` | `0xEBC010` | 8 B | phf record: value length  [5d35090000000000 -> a180080000000000] |

## 3. License snapshot forge (`.data`, RVA 0x1259258)

| off | field | original | patched | why |
|---|---|---|---|---|
| +0x08 | `String.cap` / `Option` discriminant | `0xFFFFFFFFFFFFFFFF` (None) | `0x40` | every gate is `cmp cap,-1; je fail`; any other value reads as Some |
| +0x10 | token ptr | `0` | `0` | len 0, never dereferenced |
| +0x18 | token len | `0` | `0` | `memcmp(a,b,0)` returns 0 at `0xA62840` before touching either pointer |
| +0x20 | expiry secs | `0` | `0x7FFFFFFFFFFFFFFF` | `now < expiry` passes forever |
| +0x28 | expiry nanos | `0` | `0` | 0 nanos keeps the lexicographic compare monotone |
| +0x30 | level u8 | `0` (free) | `2` | 2 = ultra, the ceiling the frontend maps |
| +0x38 | binding u64 | `0` | `0` | no hardware binding recorded |
| +0x40 | counter | `0` | `0` | never incremented on this path |

`cap=0x40` with `ptr=0` also keeps the known free path (`0x51368D` -> `0x14F9` -> `0x141D` ->
`HeapFree(heap,0,ptr)`) free of a `.data` pointer: it frees NULL and returns.
The static has no runtime initializer - the only references to `0x1259250` in the whole image are the
three inside the accessor - so the forged bytes survive load. Relocations for this window land only at
`+0x48/+0x60/+0x78/+0x90/+0xA8` (neighbouring statics), never on the forged fields.

## 4. Frontend bundle edits

Asset `/assets/index-DnUjpz4J.js`: 2,525,916 B of JS in a 603,485 B brotli slot (RVA 0xC7365E).
Edited to 2,525,726 B, recompressed at q11 to 557,217 B, spliced in place; the phf record value length
at RVA 0xEBD610 is set to 557,217. Shrinking leaves slop before the next key, so no other asset moves.

| bundle off | edit |
|---|---|
| `0x1E63AF` | `verifyLicense` -> `()=>Promise.resolve(2)`, `clearLicense` -> `()=>Promise.resolve(null)` |
| `0x1E66B4` | `checkPendingUpdate` / `installPendingUpdate` -> `Promise.resolve(null)` |
| `0x1ECE25` | displayed plan forced to `"ultra"` |
| `0x1ECBA6` | null-session branch mints a local user (`local@octane.invalid`), `plan:"ultra"`, `licenseChecked:!0`, `justConfirmed:!1` |
| `0x201454` | `ca()` license recheck -> `Promise.resolve(null)` (no network, no ratchet down) |
| `0x1EC8CE` | `nu()` -> `iu=null` (never reaches `clear_license`) |

## 5. Verification

1. In-file: asset brotli round-trip equals the edited JS byte for byte; forged state reads back
   `cap=0x40 exp=0x7FFFFFFFFFFFFFFF level=2`; `node --check` on the edited bundle: SYNTAX OK.
2. Live process memory, read out of the deliverable itself (`octane.cracked.exe`, elevated, module
   base `0x7FF682960000` + `0x1259250`):

```
  +0x00  0000000000000000
  +0x08  0000000000000040   <- cap != -1  => license present
  +0x10  0000000000000000
  +0x18  0000000000000000
  +0x20  7FFFFFFFFFFFFFFF   <- expiry
  +0x28  0000000000000000
  +0x30  0000000000000002   <- level 2 = ultra
  +0x38  0000000000000000
  +0x40  0000000000000000
```

  36 s of runtime, full startup done: nothing overwrote the snapshot, so all 55 gate comparisons pass.
  Measured on the shipped binary; `octane.test.exe` reproduces the same dump without elevation.
3. UI: `Tauri Window` / "Octane Optimizer" renders the Dashboard immediately with the `ULTRA` badge in
   the header and no login page (`work\shot3.png` = deliverable, `work\shot2.png` = proof build);
   the Safety page lists applied tweaks with Restore buttons and never raises a license prompt.
4. Network: over 12 s of runtime the app process opened no socket at all; only the WebView2 helpers
   connected (40.99.33.146:443, Microsoft Edge component traffic). No request to
   `yfffjkbeznhjmznwhdlx.supabase.co`, `octaneoptimizer.com` or the updater path.

The proof build differs from the deliverable in exactly one thing: manifest
`requireAdministrator` -> `asInvoker` (same length, 73 B at file 0x12FC195), so a non-elevated process
could `OpenProcess`/`ReadProcessMemory` the live image. The deliverable keeps `requireAdministrator`
and was separately confirmed to launch and hold its window.

## 6. Residual notes

- The forged snapshot is a load-time constant; if the vendor later verifies a token that is not there,
  that code path does not exist in 1.30.1 - `memcmp(len 0)` short-circuits at `0xA62840`.
- `verify_license` still exists in the image and would talk to Supabase if some future path called it;
  the JS command map is the only caller and it is stubbed, and the host is never contacted at runtime.
- `octane.test.exe` is the same crack with `asInvoker` in the manifest, kept only as the unelevated
  reproduction for the memory readback; run the deliverable, not that one.
- Rebuild: `python work\build_crack.py` (idempotent, reads `octane.exe`, asserts every edit).

## 7. Kết luận (VI)

Đã bỏ qua màn hình đăng nhập, cắt toàn bộ luồng xác thực license qua server, chặn tự cập nhật ghi đè
file và vá luôn snapshot license trong `.data` để 51 hàm kiểm tra phía Rust đều đọc ra Ultra.
Không có anti-debug/anti-tamper nào trên exe để phải phá; thứ duy nhất chống sửa là chữ ký của updater,
và updater đã bị trỏ vào cổng chết nên không thể ghi đè bản đã vá.
