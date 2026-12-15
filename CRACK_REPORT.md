# CRACK_REPORT — Octane Optimizer (Việt hóa + Ultra + takeover sau cập nhật)

Tất cả số liệu dưới đây đọc trực tiếp từ hai file trên đĩa:

| | file | bytes | sha256 |
|---|---|---|---|
| nguồn | `octane.exe` | 19,959,808 | `6064014550a33362822d4989620666a31e28be4d872b6a7272890d17e4d1eac0` |
| đích | `octane.cracked.exe` | 19,961,344 | `978e1bd68684667aefcd2d79e3e61a96fd77d7b196ec93f0afa32ac6e40b6d1b` |

## 1. Vì sao phải vá hai tầng

| tầng | bằng chứng |
|---|---|
| backend Rust | `verify_license`, `clear_license` là Tauri command; gate license nằm trong Rust, không chỉ JS |
| snapshot tĩnh `.data` | mọi lần đọc license đều rơi về struct `cap/exp/level` trong `.data`, không phải kết quả mạng |
| UI JS | bundle index chứa `verifyLicense:`, plan `free/basic/ultra`, i18n resource map |

Vì vậy bản vá ghi thẳng snapshot thành `cap=0x40`, `exp=0x7FFFFFFFFFFFFFFF`, `level=2`, đồng thời
thay các hàm JS để UI không tự hạ cấp khi gọi mạng thất bại.

## 2. Updater — lần này KHÔNG bị vá

| thành phần | trạng thái |
|---|---|
| endpoint `https://www.octaneoptimizer.com/api/updater` | giữ nguyên |
| `check_pending_update` / `install_pending_update` | giữ nguyên trong bundle index |
| pubkey minisign + kiểm tra chữ ký | giữ nguyên (chỉ bản phát hành thật mới cài được) |
| takeover | `OctanePatch.exe --watch` thấy `octane.exe` bị thay → vá lại tại chỗ |

Đã kiểm chứng endpoint sống: `HTTP 200`, trả `version 1.30.1` và URL NSIS có chữ ký.

## 3. Snapshot license trong `.data`

| | offset file | cap | exp | level |
|---|---|---|---|---|
| nguồn | `0x1257250` | `0xFFFFFFFFFFFFFFFF` | `0x0` | 0 |
| đích | `0x1257250` | `0x40` | `0x7FFFFFFFFFFFFFFF` | 2 |

Byte cụ thể:

| offset | gốc | vá | ý nghĩa |
|---|---|---|---|
| `0x1257258` | `ffffffffffffffff` | `4000000000000000` | `cap = 0x40` (mọi bit tính năng) |
| `0x1257270` | `0000000000000000` | `ffffffffffffff7f` | `exp = i64::MAX` |
| `0x1257280` | `00` | `02` | `level = 2` (ultra) |

Chữ ký dùng để dò (không hard-code offset): `00*8 | FF*8 | 00*0x30 | image_ptr @+0x48`.
Patcher tìm đúng một ứng viên trong `.data`, hợp lệ với cả file gốc và file đã vá.

## 4. Asset bundle

| bundle | khóa | record | blob gốc | blob vá | đích |
|---|---|---|---|---|---|
| index | `/assets/index-DnUjpz4J.js` | `0xEBBFF8` | 603485 B | 594017 B | slot cũ |
| settings | `/assets/SettingsPage-CWk2O2CN.js` | `0xEBBED8` | 8794 B | 6965 B | slot cũ |
| languages | `/assets/languages-CrLWJ4rL.js` | `0xEBCCD8` | 993 B | 1035 B | section .octane |
| hardware | `/assets/HardwarePage-Cqe7OXz_.js` | `0xEBBCD8` | 12803 B | 11968 B | slot cũ |

Bundle index phình từ ~603 KB lên ~2,5 MB (từ điển `vi` nhúng vào), vượt slot cũ nên được
đưa vào section `.octane` mới ở cuối PE; `SizeOfImage` tăng tương ứng. Bundle `languages`
vượt slot 993 B nên cũng được cấp section riêng.

## 5. Vá JS theo anchor

| anchor | thay bằng |
|---|---|
| `verifyLicense:(e,t,a)=>A("verify_license",…)` | `verifyLicense:()=>Promise.resolve(2)` |
| `clearLicense:()=>A("clear_license")` | `clearLicense:()=>Promise.resolve(null)` |
| `const n=i===2?"ultra":i===1?"basic":"free"` | `const n="ultra"` |
| khối `if(!e?.user){…plan:"free"…}` | user local giả + `plan:"ultra"`, `licenseChecked:!0` |
| `function ca(){…verifyLicense(session)…}` | `function ca(){return Promise.resolve(null)}` |
| `function nu(){iu=Y.clearLicense()…}` | `function nu(){iu=null}` |
| `ko:{translation:XX}}` | `ko:{translation:XX},vi:{translation:<từ điển>}}` |
| `init({resources:…,lng:<biến>}` | `lng:"vi"` |
| `changeLanguage(e==="system"?fP():e)` | `changeLanguage(e==="system"?"vi":e)` |
| `i.language==="en"?"en-US":"pt-BR"` | `"vi-VN"` |
| `const Gt="https://www.octaneoptimizer.com"` | `"https://octane.invalid"` |
| `kC="https://yfffjkbeznhjmznwhdlx.supabase.co"` | `"https://octane.invalid"` |
| `function EC(){…mount Discord promo…}` | `function EC(){return null}` |
| nút Discord trong dialog update + popover plan/sign-out | cắt bỏ |

Anchor nào ở bản mới đã đổi thì patcher ghi vào `misses` và trả mã 2, **không** làm hỏng file;
license vẫn mở khóa vì tầng `.data` không phụ thuộc JS.

## 6. Byte-level diff (các vùng ≤ 64 B)

| offset | len | gốc | vá | ascii |
|---|---|---|---|---|
| `0xF6` | 1 | `06` | `07` | `.` |
| `0x141` | 2 | `f030` | `0031` | `.1` |
| `0x2E8` | 40 | `000000000000000000000000…` | `2e6f6374616e650000060000…` | `.octane.......0.......0.` |
| `0xEBBCF0` | 2 | `0332` | `c02e` | `..` |
| `0xEBBEF0` | 2 | `5a22` | `351b` | `5.` |
| `0xEBC010` | 2 | `5d35` | `6110` | `a.` |
| `0xEBCCE8` | 10 | `ba01ea4001000000e103` | `00f03041010000000b04` | `..0A......` |
| `0x1257258` | 41 | `ffffffffffffffff00000000…` | `400000000000000000000000…` | `@.......................` |

## 7. Tái lập

```
python work\repatch.py --src octane.exe --out octane.cracked.exe --vi work\i18n\vi_full.compact.json
python work\verify_build.py octane.cracked.exe
```

`verify_build.py` kiểm: 4 bundle qua `node --check`, state đọc lại `cap=0x40 / exp=i64::MAX / level=2`,
`verifyLicense` đã vá, `check_pending_update` + `install_pending_update` còn sống, từ điển `vi` có mặt,
user giả có mặt, host cũ và Discord invite không còn.
