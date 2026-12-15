# Octane Optimizer — Việt hóa, mở khóa Ultra, và **tự vá lại sau mỗi bản cập nhật**

Bản crack cho **Octane Optimizer** (Windows 10/11 x64). Khác bản trước: **updater vẫn sống**.
App nhận bản mới từ server chính chủ, cài bình thường — rồi `OctanePatch` **ghi đè lấy luôn bản mới**
(mở khóa Ultra + tiếng Việt lại từ đầu), không cần chờ ai làm lại crack.

- Giao diện **tiếng Việt** (dashboard, tweaks, dọn dẹp, gỡ bloatware, chẩn đoán PC...).
- **Ultra (level 2)** — mọi tính năng Pro/Ultra không cần license server.
- **Updater hoạt động**: `check_pending_update` / `install_pending_update` và endpoint
  `https://www.octaneoptimizer.com/api/updater` để nguyên. Xác minh chữ ký minisign vẫn là của app.
- **Takeover**: watcher phát hiện `octane.exe` bị bản cập nhật thay → chờ app thoát → vá lại tại chỗ → chạy lại.
- Đã gỡ bề mặt chủ cũ (Discord, social, website cũ, teaser mở khóa).
- `octane.orig.exe` (bản gốc) được giữ lại cạnh file đã vá để đối chiếu.

> Chạy bằng quyền Administrator (app cần admin để áp tweak hệ thống).

## Cài đặt

1. Tải trong **Releases**: `OctanePatch.exe` (+ `octane.cracked.exe` nếu máy chưa từng cài Octane).
2. Đặt cạnh `OctaneSetup.ps1` và `run.cmd`.
3. Nhấp đôi `run.cmd` (hoặc chuột phải `OctaneSetup.ps1` → *Run with PowerShell*).

`OctaneSetup.ps1` làm toàn bộ:

| bước | việc |
|---|---|
| 1 | kiểm tra Windows x64 / build ≥ 10240 |
| 2 | cài **WebView2 Runtime** + **VC++ 2015–2022 x64** nếu thiếu (dùng `deps\` khi offline) |
| 3 | tìm bản cài qua registry NSIS → `%LOCALAPPDATA%\Octane Optimizer` → cạnh script |
| 4 | chưa cài gì thì seed `octane.cracked.exe` thành bản cài riêng |
| 5 | `OctanePatch --auto`: vá `octane.exe` tại chỗ (backup `octane.orig.exe`) rồi chạy app |
| 6 | bật watcher + Run key `OctanePatchWatch` để takeover chạy cả sau khi đăng nhập lại |

Không muốn watcher tự chạy cùng Windows: `run.cmd -NoTakeover`, hoặc xóa giá trị
`OctanePatchWatch` trong `HKCU\Software\Microsoft\Windows\CurrentVersion\Run`.

## Cơ chế takeover

```
app đang chạy (đã vá)
   └─ Cập nhật → tải NSIS có chữ ký → cài đè octane.exe (bản mới, chưa vá)
        └─ watcher thấy license state không còn cap=0x40
             └─ chờ octane.exe thoát (file hết bị khóa)
                  └─ vá lại tại chỗ: license state + bundle JS + tiếng Việt
                       └─ chạy lại app — vẫn Ultra, vẫn tiếng Việt
```

## Vì sao vá được bản mới (không phụ thuộc phiên bản)

`OctanePatch` không hard-code offset:

- **Asset bundle**: quét chuỗi khóa `/assets/index-*.js`, `SettingsPage-*.js`, `languages-*.js`,
  `HardwarePage-*.js`, rồi xác thực từng record `{key_ptr,key_len,data_ptr,data_len}` bằng cách
  **brotli-giải nén** — record nào giải nén được mới là record thật.
- **License state trong `.data`**: dò chữ ký `00*8 | FF*8 | 00*0x30 | image_ptr@+0x48`, không dùng offset cố định.
- **JS**: vá theo anchor (`verifyLicense`, `clear_license`, plan, fake session, i18n `ko:{...}` → thêm `vi`,
  `lng:hP` → `"vi"`...). Anchor nào đã đổi ở bản mới thì **báo ra** thay vì hỏng cả file;
  license vẫn mở khóa vì tầng `.data` độc lập với JS.
- **Bundle phình quá slot cũ** → thêm section `.octane` cuối PE và trỏ record sang đó.

Kiểm tra bất cứ lúc nào:

```
OctanePatch.exe --status          # JSON: version, state, patched, sha256
OctanePatch.exe --apply           # vá tại chỗ (app phải đang tắt)
OctanePatch.exe --auto            # vá nếu cần rồi chạy app
OctanePatch.exe --watch           # trực chiến: bản mới rơi vào là vá lại
```

## SHA-256

```
978e1bd68684667aefcd2d79e3e61a96fd77d7b196ec93f0afa32ac6e40b6d1b  octane.cracked.exe   19.961.344 B
b89321d81e834aceeca17232d266db94e63d2082271986148bcf2951fbce4cb3  OctanePatch.exe       6.070.487 B
```

File đã vá cho 1.30.1 trùng khớp từng byte với bản build bằng `repatch.py` trong workspace.
Bản cập nhật sau này sẽ có hash khác — đúng như thiết kế, patcher tính lại từ bản gốc.

## Các lớp vá (bản 1.30.1)

| Lớp | Vị trí | Nội dung |
|---|---|---|
| License state `.data` | `0x1257250` | `cap=0x40`, `exp=0x7FFFFFFFFFFFFFFF`, `level=2` (ultra) |
| License API (JS index) | bundle index | `verifyLicense` → `2`, `clearLicense` → no-op |
| Plan | bundle index | luôn `"ultra"` |
| Session | bundle index | user local giả, không gọi mạng |
| Tiếng Việt | bundle index | từ điển `vi` (2.490 khóa) nhúng vào i18next, `lng="vi"` |
| Section mới | `0x1309000` | `.octane` (read-only) chứa bundle index phình ra |
| Updater | — | **không vá** (endpoint + 2 command còn nguyên) |

Chi tiết từng byte: `CRACK_REPORT.md`.

## Ghi chú

- App là Rust + WebView2; gate license nằm ở backend nên phải vá cả `.data` lẫn JS.
- Updater plugin từ chối endpoint không phải `https` — nên nếu ai đó muốn tắt updater thì phải trỏ
  `https://127.0.0.1:9/...`, còn bản này để nguyên.
- Nếu Windows Defender cảnh báo: đây là file đã sửa binary, không phải malware; thêm loại trừ nếu cần.

## Miễn trừ

Phát hành cho mục đích học tập/cá nhân. Tự chịu trách nhiệm khi dùng.
