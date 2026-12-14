# Octane Optimizer 1.30.1 — bản Việt hóa, mở khóa Ultra, chặn tự cập nhật

Bản crack cho **Octane Optimizer 1.30.1** (Windows 10/11 x64):
- Giao diện **tiếng Việt** (menu, dashboard, tweaks, dọn dẹp, gỡ bloatware, chẩn đoán PC...).
- **Mở khóa Ultra** (level 2) — mọi tính năng Pro/Ultra chạy không cần license server.
- **Chặn hoàn toàn tự cập nhật** — updater không tải được và không ghi đè được bản đã vá.
- **Gỡ bề mặt chủ cũ** — Discord, mạng xã hội, website cũ, quảng cáo/teaser mở khóa.
- `octane.exe` gốc **không bị thay đổi**.

> Chạy bằng quyền Administrator (app cần quyền admin để áp tweak hệ thống).

## Cài đặt nhanh

1. Tải `octane.cracked.exe` trong mục **Releases** (hoặc để sẵn cạnh `OctaneSetup.ps1`).
2. Nhấp đôi `run.cmd` (hoặc chuột phải `OctaneSetup.ps1` → *Run with PowerShell*).

`OctaneSetup.ps1` tự kiểm tra và cài phần còn thiếu:
- Windows x64
- **Microsoft Edge WebView2 Runtime** (app dùng WebView2 để vẽ giao diện)
- **Microsoft Visual C++ 2015–2022 Redistributable (x64)** (bản Rust cần)

Nếu máy offline: đặt sẵn 2 bộ cài vào thư mục `deps\` cạnh script:
`deps\MicrosoftEdgeWebview2Setup.exe` và `deps\VC_redist.x64.exe`.
Script tự dùng bản offline trước khi tải từ Microsoft.

Script kiểm tra SHA-256 của `octane.cracked.exe`, yêu cầu quyền admin, rồi khởi chạy app.

## SHA-256

```
a0cfdb698b06db2dbbc1d564d0ce3c62c5a5c6504256176229f86a647293b8c2  octane.cracked.exe
```

Dung lượng: 20.554.240 bytes (có section `.octane` thêm vào cuối PE).

## Bản vá gồm những gì

| Lớp | Vị trí (file offset) | Nội dung |
|---|---|---|
| License state `.data` | `0x1257258` | cap `0x40`, expiry `0x7FFFFFFFFFFFFFFF`, level `2` (ultra) — mọi gate đọc snapshot tĩnh này |
| License API (JS index) | bundle index | `verifyLicense` trả `2`, `clearLicense` thành no-op |
| Tự cập nhật (JS) | bundle index | `checkPendingUpdate` / `installPendingUpdate` luôn trả `null` |
| Updater endpoint (Rust) | `0xB10736` | `https://127.0.0.1:9/octane-no-self-update-v` |
| AMD driver endpoint (Rust) | `0xB1875F` | `http://127.0.0.1:9/octane-no-amd-drivers-lookup` |
| CSP / capability hosts | `.rdata` | host cũ bị xóa trắng, Discord/social/website cũ không còn |
| Teaser mở khóa ở trang BIOS | bundle hardware | nhánh "locked" bị vô hiệu, teaser Discord không bao giờ mount |
| Tiếng Việt | bundle index | từ điển `vi` nhúng vào i18next, ép ngôn ngữ khởi động = `vi`, thêm mục chọn Tiếng Việt |
| Section mới | `0x1309000` | `.octane` (RVA `0x130F000`, read-only) chứa bundle index mở rộng vì vượt slot cũ |
| Di dời bundle languages | `0xC7205E` | key + blob nằm trong slot index cũ đã zero (không còn chuỗi host/Discord trong slot đó) |

Chi tiết đầy đủ từng byte sửa: xem `CRACK_REPORT.md` trong repo.

## Ghi chú kỹ thuật

- Backend là Rust; gate license nằm trong backend, nên phải vá cả `.data` lẫn JS. Gate so `cap != -1` và `now < expiry` và `level >= yêu cầu`.
- Updater plugin từ chối endpoint không phải `https` — vì vậy endpoint được trỏ về `https://127.0.0.1:9/...` (cổng đóng) chứ không xóa chuỗi.
- Bundle index lớn hơn slot 603.485 B nên được đưa vào section `.octane` thêm cuối file; `SizeOfImage` tăng tương ứng.
- `octane.orig.exe` là bản gốc giữ nguyên để đối chiếu.

## Miễn trừ

Repo phát hành cho mục đích học tập/cá nhân. Tự chịu trách nhiệm khi dùng.
