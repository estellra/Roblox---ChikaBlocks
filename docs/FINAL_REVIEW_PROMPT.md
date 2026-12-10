# Prompt: review và test tổng quát lần cuối trước khi publish

Dán toàn bộ phần dưới đường kẻ cho agent review (mở trong thư mục `D:\RobloxModule\ChikaBlock`, Studio đang mở place ChikaBlocks và Rojo đã Connect).

---

Bạn là reviewer và tester cuối cùng của **ChikaBlocks**, một game xếp khối 8×8 trên Roblox (Luau, Rojo + git) có solo, Co-op 2 người, PVP Ranked, tutorial nhiều bước, skin khối, âm thanh, Developer Product và badge. Đây là lượt kiểm tra **tổng quát lần cuối trước khi publish**. Mục tiêu: tìm lỗi có thể làm hỏng trải nghiệm, mất dữ liệu, mất tiền của người chơi hoặc bị khai thác, và xác nhận những gì đã được test và những gì chưa.

## 0. Đọc trước

1. `README.md`, `docs/PLAN.md` (quyết định đã chốt, kiến trúc), `docs/LAUNCH.md` (checklist trước khi public), `docs/QA.md` (cách publish và bảng kiểm tra).
2. `docs/PHASE1.md` … `docs/PHASE8.md`: mỗi phase có mục "Khác plan", "Ghi nhận", "Debug (chỉ Studio)" và kết quả test. Dùng chúng để biết hành vi mong muốn và lệnh debug.
3. Trước khi review hay viết code Roblox, nạp các skill Roblox liên quan (ít nhất `roblox-code-review`, `roblox-security`, `roblox-data-stores`, `roblox-monetization`, `roblox-networking`, `roblox-testing`, `roblox-studio-mcp`; skill `rbx-device-simulator-lua` của Studio khi thử màn điện thoại). Nếu skill khuyên khác với code hiện tại, ghi lại và hỏi chủ dự án, đừng tự đổi kiến trúc.

## 1. Quy tắc

- Branch làm việc là `dev` (đang hơn `main` nhiều commit). Không commit lên `main`, không merge, không push, không publish, không đổi cài đặt Creator Hub, không mua thật, không gọi Open Cloud tốn Robux hoặc không đảo ngược được.
- Code sửa trong `src/` trên đĩa, Rojo sync sang Studio. **Không sửa script trong Studio** (Rojo ghi đè). Khi `rojo serve` đang chạy, ghi file trực tiếp, không qua file tạm rồi đổi tên (Rojo 7.7 crash, xem README).
- Dữ liệu trong Studio dùng store `PlayerData_Dev`, không đụng dữ liệu thật. Lệnh `resetdata` chỉ dùng trên tài khoản thử.
- Commit (nếu có) chỉ mang tên chủ dự án: **không** thêm dòng `Co-Authored-By` hay nhắc tới AI trong commit, PR hoặc file được push.
- Mặc định: **báo cáo trước, sửa sau**. Chỉ tự sửa lỗi rõ ràng và nhỏ (vài dòng, không đổi kiến trúc hay dữ liệu đã lưu), mỗi lỗi một commit, kèm test nếu là logic. Lỗi lớn hơn thì mô tả và đề xuất, chờ chủ dự án quyết định.
- Không đổi `id` của mốc, badge, product hay trường dữ liệu đã lưu (dữ liệu người chơi tham chiếu tới chúng).

## 2. Kiểm tra tự động

Chạy và ghi lại kết quả:

```powershell
lune run tests/run.luau
stylua --check src tests
selene src
rojo build -o $env:TEMP\chika-check.rbxl
```

Mốc hiện tại: **529 pass, 0 fail**; stylua sạch; selene 0 lỗi, **2 cảnh báo có sẵn** ở `src/client/Views/MenuView.luau` (không phải lỗi mới). Nếu có luau-lsp, chạy kiểm kiểu `--!strict` và báo lỗi kiểu đáng chú ý (không bắt buộc sửa).

## 3. Review code (xếp theo mức nghiêm trọng)

Đọc toàn bộ `src/server`, `src/shared`, `src/client`, ưu tiên theo thứ tự:

1. **Bảo mật / chống khai thác:** mọi `RemoteEvent`/`RemoteFunction` trong `Net` phải kiểm kiểu, giới hạn (NaN, số âm, chuỗi dài, instance giả), giới hạn tần suất; server giữ quyền quyết định ở solo (`GameService`), Co-op (`CoopService`, `CoopRuns`, lockstep) và PVP (`PvpService`, `PvpMatches`, garbage, forfeit, Elo). Client không thể tự cộng điểm, EXP, lượt xoay, hồi sinh, Elo hay badge.
2. **Mất dữ liệu:** `PlayerData` (ProfileStore, khoá phiên, migration theo `version`), lưu khi rời game và khi server tắt, `Leaderboards`, `Erasure` / `scripts/erase-user.luau` (quyền được quên).
3. **Tiền:** `Purchases` và `ProcessReceipt` phải idempotent (không cấp trùng, không mất khi thoát ngay sau khi mua), đúng product: hồi sinh `3727116317 / 3727116434 / 3727116486`, gói xoay `3727205638`, donate (`Config.DONATE_PRODUCTS`); hồi sinh trong Co-op.
4. **Vòng đời và rò rỉ:** connection, thread, bảng theo người chơi được dọn khi rời game, rời phòng, hết trận; người chơi rời giữa Co-op/PVP/tutorial; server có 12–16 người.
5. **Đúng gameplay:** sinh khối công bằng (luôn có ít nhất 1 khối đặt được), tính điểm, combo, game over, hồi sinh (tối đa 2 lần), xoay, đồng bộ client/server (resync).
6. **Hiệu năng và API cũ:** vòng lặp nặng, tween/instance tạo liên tục, API đã deprecated.
7. **Cấu hình:** `src/shared/Config.luau` và `src/client/Views/Theme.luau`. Code chỉ dành cho Studio (`DebugService`, `DebugController`, lệnh debug) phải bị chặn bằng `RunService:IsStudio()`.

**Quyết định có chủ đích, không báo là lỗi:** `PVP.ENABLED = true` nhưng `SEASONS_ENABLED` và `RANK_ICONS_ENABLED` = false, `TIER_BADGES` = 0 (hoãn ngày 2026-11-26); 9 badge mốc đã có ID (2026-12-05), badge cuối trên Roblox tên "Block Expert" còn danh hiệu trong game là "Block Master"; rủi ro tên "ChikaBlocks" là quyết định kinh doanh (chỉ nhắc lại nếu thấy cần).

## 4. Test trong Studio (qua Studio MCP)

Cầu debug chỉ có trong Studio: client `PlayerScripts.ChikaDebug:Invoke(lệnh, ...)` (chạy `execute_luau` ở context Client), server `ServerStorage.ChikaServerDebug` (context Server). Danh sách lệnh ở các mục "Debug (chỉ Studio)" trong `docs/PHASE*.md` (ví dụ `state`, `layout`, `autoplay n`, `playdrag n`, `stats`, `resetdata`, `fakepurchase`, `coopbot`, `pvpbot`, `queue`, `sounds`, `wardrobe`, `pvptutorial`, `cooptutorial`).

Lưu ý `user_mouse_input`: toạ độ là không gian GUI (như `AbsolutePosition`), nằm **dưới phần top bar 58 px**, không phải pixel của ảnh `screen_capture` (ảnh bị phóng lên: 1596 px rộng cho viewport 1276 px). Đổi: `x = img_x * viewport_w / img_w`, `y = img_y * viewport_w / img_w - 58`. Lệnh `dragpoint <slot> <x> <y>` trả sẵn toạ độ GUI.

Đi qua, mỗi mục ghi đạt/không đạt và lỗi trong Output (đỏ và vàng):

- **Người mới:** `resetdata` → vào game: tutorial solo hiện ngay; đi hết 7 bài; Skip; Menu giữa chừng.
- **Solo:** chơi hết ván bằng kéo thả thật và `autoplay`; Game Over đủ điểm, Best, EXP, Revive; hồi sinh qua `fakepurchase` (hai lần cùng `PurchaseId` không được cấp trùng); xoay khối (miễn phí, đã mua, hết lượt); Pause; vào lại thấy Best/level/EXP còn; level up và **badge mốc** (trong Studio `AwardBadgeAsync` có thể từ chối; ghi lại cảnh báo, đừng sửa nếu chỉ do Studio).
- **Leaderboard:** đủ các tab; Support/donate (chỉ tới hộp mua, không mua).
- **Co-op** với `coopbot`: mời, vào ván, đặt khối hai bên, xoay, hồi sinh, bạn chơi treo máy / rời / tiếp quản, chơi lại. **Pause của ván Co-op phải hiện "Leave run" và dòng "The board keeps going…"** (mới sửa, commit `b889263`). Tutorial Co-op 5 bài.
- **PVP:** Practice / bot (`pvpbot`, `queue`), Ranked khi chưa đủ level (nút khoá kèm lý do), đếm ngược, garbage gửi và nhận, hết giờ, Forfeit phải bấm hai lần, thắng/thua và Elo, Pause có Rules. Tutorial PVP 8 bài.
- **Skin khối, âm thanh, nhạc:** `wardrobe`, `sounds` (cue có asset id, không còn id rỗng), chỉnh âm lượng trong Settings.
- **Device Simulator** (`rbx-device-simulator-lua`): điện thoại dọc và ngang (Galaxy A06, iPhone), tablet, màn máy tính. Solo, Co-op, PVP, màn chờ ghép trận, Leaderboard, Support, panel Game Over và Pause. **Riêng ván PVP trên điện thoại ngang: nút xoay 🔄 không được đè lên dòng "Rotate: … (this match)"** (mới sửa, commit `b889263`, chưa ai xem lại); khối trong khay không quá nhỏ. Xem thêm chữ bị cắt, nút dưới 44 px, panel tràn khỏi màn.
- **Hai client** (Test → Clients and Servers, 2 người) nếu làm được: Co-op và Duel giữa hai người thật trong Studio.
- **Mạng yếu:** Network Simulator (3G / mất gói) trong một ván solo, Co-op và PVP: không bị đặt lại liên tục, không treo.
- **Rò rỉ:** `stats` trước và sau vài ván / vài lần vào ra Co-op và PVP; số instance, connection và bộ nhớ Lua không tăng mãi.

## 5. Ngoài khả năng của bạn

Không đánh dấu xong các việc cần tài khoản thật, Robux thật, điện thoại thật hay bản đã publish (mua thật, hai tài khoản thật trên server, Invite friends, F9 trên server thật, Analytics, Creator Hub). Liệt kê chúng trong báo cáo là "chờ test thủ công sau khi publish", đối chiếu với `docs/LAUNCH.md` mục A1–A5.

## 6. Kết quả cần giao

Ghi vào `docs/FINAL_REVIEW.md` (tiếng Việt, ngắn gọn):

1. **Kết luận:** sẵn sàng publish / chỉ publish Private để test / chưa được, kèm lý do một đoạn.
2. **Bảng lỗi** xếp theo mức (Chặn publish / Nên sửa / Nhỏ): file:dòng, mô tả, cách tái hiện, đề xuất sửa, trạng thái (đã sửa ở commit nào / chờ quyết định).
3. **Đã test:** từng mục ở phần 2 và 4, kết quả, thiết bị / chế độ.
4. **Chưa test được** và lý do; danh sách test thủ công sau khi publish.
5. Cập nhật `docs/LAUNCH.md`: chỉ tick những việc bạn đã thật sự xác nhận, thêm lỗi mới tìm được vào phần B.

Khi xong, tóm tắt kết luận và các lỗi "Chặn publish" trong câu trả lời, nói rõ đã commit gì (chưa push) và việc gì chờ chủ dự án quyết định.
