# Kế hoạch sửa lỗi sau đợt review cuối

Lập ngày 2026-12-05 từ [FINAL_REVIEW.md](FINAL_REVIEW.md). Bản nháp để chủ dự án duyệt: **chưa sửa dòng code nào**.

## 0. Đã kiểm lại những gì

Mình đọc lại code cho cả 5 lỗi chặn publish và S1–S7, S14, S15: **đều có thật**, có hai điểm khác báo cáo:

- **B3:** tài liệu `UserService` không ghi giới hạn 200 ID mỗi lần gọi; giới hạn được ghi là **250 kết quả mỗi phút**. Hậu quả vẫn như báo cáo: lần đầu hỏi tới 360 ID (có trùng) nên bị từ chối, không tên nào được nhớ lại, và phút sau lại hỏi đủ 360.
- **S7:** `attackFor` trả 0 khi không có hàng thật nào, nên **không gửi rác sai**; lỗi chỉ ở hiệu ứng và tiếng "Board clear!".

S8–S13 (giao diện, agent đã chụp trong Device Simulator) và các mục M chưa được kiểm lại từng dòng; khi sửa sẽ đọc kỹ trước.

## 1. Nguyên nhân gốc

Phần lớn lỗi đến từ 5 nguyên nhân chung, nên sửa theo nhóm thay vì vá từng chỗ.

| Nhóm | Nguyên nhân | Lỗi |
|---|---|---|
| **N1. Thứ tự giữa các service khi người chơi rời và khi server tắt** | `init.server.luau` chạy các service theo thứ tự bảng hash (không cố định), mỗi service tự nối `PlayerRemoving` / `BindToClose`. Code lại ngầm giả định service này chạy trước service kia. Trên server thật, `ProfileStore` còn đăng ký `BindToClose` riêng, đóng phiên dữ liệu ngay lập tức, trước khi các service khác kịp chạy. | B1, B2, S5 |
| **N2. Không tôn trọng giới hạn của API Roblox** | Gọi API theo khối lớn không loại trùng, không chia lô, không tính ngân sách mỗi phút. | B3, S4 |
| **N3. Yield rồi dùng trạng thái cũ** | Kiểm điều kiện, rồi yield (MemoryStore, chờ dữ liệu, chờ lưu), rồi hành động như thể điều kiện vẫn đúng. | S2, S3, S6 |
| **N4. Giao diện cỡ pixel cố định** | Các màn làm sau cùng (hàng chờ, VS, Co-op có nút Duel, tab Leaderboard, Menu) dùng chiều rộng hoặc cỡ chữ cố định, chưa từng chạy trên điện thoại. | B4, S8, S9, S10, S11, S13, M2, M3 |
| **N5. Client không coi "trận PVP đã kết thúc" là một trạng thái** | Phía client của trận PVP thật không có `finished`, không đặt `isOver`; các hệ thống khác (tay cầm, kéo thả, xoay, Pause, Forfeit, âm đếm ngược) không biết trận đã xong hoặc chưa bắt đầu. | B5, S12, S14, S15, M4, M9 |
| Riêng lẻ | `Rooms.reply` không kiểm lại `canPlay` khi tạo phòng từ lời mời cũ. | S1 |

## 2. Đợt 1: lỗi chặn publish (làm trước, review rồi mới sang đợt 2)

### B1 + S5 + B2 (N1): người chơi rời và server tắt

Nguyên tắc: **mọi việc cần dữ liệu người chơi khi họ rời hay khi server tắt đều đi qua `DataService`**, vì chỉ `DataService` biết lúc nào dữ liệu còn và lúc nào sắp mất. Không dựa vào thứ tự `PlayerRemoving` của các service.

1. **B1, rời ván Co-op** (`CoopService.luau:556`): trong `PlayerRemoving` của `CoopService`, gọi `RoomService.leave(player)` **trước** `runs:remove(player)`. Việc rời phòng sẽ phát `onMemberLeft` → `runs:leave` chạy đủ (`release`, `takeover`, chốt `countedScore`). Nếu `RoomService` đã chạy trước thì lời gọi này không làm gì (người chơi không còn phòng). Cách làm giống `PvpService`, vốn đã tự xử lý trận trong `PlayerRemoving` của mình. *Cần kiểm khi sửa:* rời phòng lúc người chơi đang rời server không gửi gì lỗi cho họ.
2. **S5, ghi điểm BXH lần cuối** (`LeaderboardService.luau:504`): chuyển `flush` lúc rời game sang `DataService.beforeRelease` (hook đã có, `PvpService` đang dùng).
3. **B2, server tắt** (`DataService.luau`):
   - Thêm `DataService.beforeShutdown(callback)`: chạy **một lần**, khi profile đầu tiên phát `OnLastSave("Shutdown")`. Tín hiệu này chạy đồng bộ ngay trước lần lưu cuối, lúc mọi profile khác vẫn còn dữ liệu. Cũng chạy từ một `BindToClose` của `DataService`, làm dự phòng khi không có profile nào (và trong Studio, nơi `ProfileStore` dùng bộ nhớ giả, không lưu khi tắt).
   - `PvpService`: chuyển `cancelAll()` + `sendEnd` từ `BindToClose` sang `beforeShutdown`. Trận bị huỷ với lý do `"cancelled"`, `data.pvp.pending` được xoá, không ai bị trừ Elo. `cancelAll` gọi lần hai không làm gì, nên giữ `BindToClose` cũ cũng được.
   - `LeaderboardService`: ghi điểm của người chơi trong `beforeShutdown`. `BindToClose` hiện tại chỉ còn ghi các cặp Co-op và chờ các lệnh ghi xong.
   - `OnSessionEnd`: không kick khi `ProfileStore.IsClosing` (hết câu "Your data was opened on another server" lúc bảo trì).

Không có test tự động cho thứ tự service (cần server thật). Kiểm bằng: playtest Co-op với `coopbot leave` trong Studio cho B1; B2 chỉ thử được trên bản publish: Shut Down All Servers khi đang có trận Ranked giữa hai tài khoản, rồi vào lại xem Elo không đổi. Ghi vào `LAUNCH.md` mục A2.

### B3 (N2): tên trên Leaderboard

- Tách phần chọn ID sang hàm thuần trong `Leaderboards.luau` (có test): loại trùng, bỏ ID `<= 0` và ID đã biết tên, trả **tối đa 100 ID mỗi lần làm mới**. Người chơi trong server lấy tên ngay như hiện nay.
- `resolveNames` gọi API một lần với danh sách đó. Phần còn lại được hỏi ở các lần làm mới sau (mỗi 60 giây); tên đã biết được giữ suốt đời server nên chỉ chậm vài phút ở server mới mở.
- `shortcut:` tên đổi trên Roblox không được cập nhật cho tới khi server mới mở (giống hiện tại).

### B4 (N4): màn hàng chờ Ranked

- `QueueView.luau:234`: `card.Size` đổi từ 520 px cố định sang `UDim2.new(0.94, 0, 0, 0)` (vẫn tối đa 520 nhờ `UISizeConstraint` có sẵn).
- Màn thấp (điện thoại ngang): thêm một `UIScale` tên "Fit", thu nhỏ thẻ khi chiều cao vượt màn hình (giống cách `CoopView.fitCard` đang làm), tính lại khi đổi cỡ màn và khi hiện thêm 3 nút sau 20 giây. Giữ `UIScale` "Pop" cho hiệu ứng mở.
- Kiểm: Device Simulator, Galaxy A06 dọc và ngang, iPhone 17 Pro, trước và sau mốc 20 giây.

### B5 (N5): phím và tay cầm khi màn kết quả PVP mở

- `PvpRunController.luau:427`: thêm `finished = function() return sync ~= nil and sync.ended ~= nil end` vào `source`. `GameController.isFinished()` sẽ đúng, nên `GamepadController` tắt `InputContext` chơi và `GameController.pause()` không mở Pause sau màn kết quả. `tutorialSource` vẫn ghi đè `finished` của riêng nó.
- `PvpView.showResult` / `hideResult`: đặt và trả `GuiService.SelectedObject` về nút đầu tiên khi đang dùng tay cầm (như `Hud.showPause`).
- Kiểm: Studio, hết trận với `pvpbot`, lệnh `flow` báo `context=false`, bấm `P` không mở Pause.

## 3. Đợt 2: nên sửa

Mỗi dòng một commit nhỏ; dòng có "(test)" sẽ thêm test Lune.

| Lỗi | Sửa | Ghi chú |
|---|---|---|
| **S1** | `Rooms`: kiểm lại `canPlay` của cả hai người trong `formRoom` (dùng chung cho `reply` và nhánh mời lẫn nhau); từ chối thì trả `"targetNotReady"` / `"inviterNotReady"` như lúc mời. `PvpService.onRoomFormed`: gọi `leaveQueue` cho mọi phòng trước `if room.mode ~= "pvp"`. (test trong `Rooms.spec`) | Sửa tận gốc ở `Rooms` thay vì từng nơi gọi. |
| **S2** | `DataService.waitUntilSaved`: chờ `OnAfterSave` tối đa 10 giây rồi lưu lại (thay cho `OnAfterSave:Wait()` không giới hạn). | Lưu thất bại thì ProfileStore không phát `OnAfterSave`. |
| **S3** | `PvpService.matchQueue`: kiểm lại hai người còn trong server **sau** `isRated`; chỉ ghi telemetry `Matched` khi `RoomService.form` thành công; xoá `tickets` khi thất bại. | |
| **S4** | Thêm cờ `refreshing` để hai lần làm mới không chạy chồng; `refreshSoon()` (sau donate) chỉ đọc bảng `Supporters_all`. | **Cần bạn chọn:** cách này, hoặc chỉ nâng chu kỳ lên 90 giây (đơn giản hơn, BXH chậm hơn). |
| **S6** | `StartGame`: kiểm `mode` và bộ giới hạn tần suất trước `waitForData`, và bỏ yêu cầu khi người chơi đã có một yêu cầu đang chờ dữ liệu. | |
| **S7** | `PvpSession.place`: `move.boardCleared = move.boardCleared and lines > 0` trong nhánh `junk > 0`. (test trong `PvpSession.spec`) | Chỉ sai hiệu ứng/âm thanh. |
| **S8** | `CoopView`: màn hẹp (thẻ < 420 px) thu hai nút Duel/Invite còn khoảng 76 px, chữ co giãn; tên luôn giữ tối thiểu ~90 px. | **Cần bạn chọn:** thu nút, hoặc đưa hai nút xuống dòng thứ hai trên màn hẹp. |
| **S9** | Tab Leaderboard: `TextScaled` + `UITextSizeConstraint` (11–18), như `MenuView`. | |
| **S10** | Màn VS: `UIScale` co theo chiều rộng màn (hoặc xếp dọc ở màn dọc); `resultGui` và `PvpRulesView` tách nền (`ScreenInsets.None`) với nội dung (`CoreUISafeInsets`). | |
| **S11** | `MenuView`: chừa khoảng trên cho hàng nút góc (Support, ⚙, Tutorial) ở màn dọc; ở màn ngang thấp dời pill Level ra khỏi chỗ nút ⚙. Dọn luôn 2 cảnh báo selene (M13). | Cần thử nhiều máy trong Device Simulator. |
| **S12** | `MenuController.leaveForGame()` đóng `PvpRulesView` và popup PVP; mở Rules từ Pause thì `hud:holdPauseKeys(true)`, đóng thì trả lại; popup Duel tự đóng khi lời mời hết hạn hoặc bị rút. | |
| **S13** | `PvpView.pushBoard`: nhớ hướng của `pending[1]` và trả mũi tên về sau hiệu ứng. Cột IN: chừa lề trái trên tablet 4:3; màn dọc dùng chỉ báo gọn cạnh HUD. | Phần cột IN màn dọc là thiết kế mới nhỏ, cần bạn xem ảnh trước khi chốt. |
| **S14** | Đặt lại `forfeitArmedAt` trong `resume()`, `attachSource()`, `detachSource()`; callback `task.delay` kiểm còn đúng trận. | |
| **S15** | `PvpSync.rotate`: thêm `now < self.startAt` → từ chối (giống `canDrag`). Khi trận kết thúc hoặc khay bị khoá: `DragController.cancel()`. (test trong `PvpSync.spec`) | Server đã từ chối xoay sớm; client đang tự xoay rồi phải đồng bộ lại. |

## 4. Đợt 3: lỗi nhỏ

- **Làm cùng đợt 2 vì rẻ:** M1 (log donate), M2 (nút tutorial 44 px), M4 (âm "go" khi rời trận), M6 (ba lỗi phụ của `PvpService`, gồm chặn `PvpService.debug` ngoài Studio ngay đầu hàm), M7 (`Validate.integer` cho `runId`, `pcall` quanh `afterGrant`), M8 (`+ utcOffset()`, không hạ `version` khi rollback), M10, M11, M14 (sửa comment "Lessons 1 to 8", chặn NaN trong `addExp`).
- **Để sau publish Private, xem lại khi có số liệu:** M3 (ô khay 45 px trên A06 ngang: đã hết đè chữ, chỉ còn vùng chạm lấn nhẹ), M5 (cửa sổ 20–60 giây khi xoá dữ liệu GDPR, hiếm), M9 (resync đúng lúc kết thúc bài 6 tutorial PVP).
- **Làm cùng M36 (VFX):** M12 (`ReducedMotionEnabled`).

## 5. Cách làm và kiểm tra

- Làm trên `dev`, mỗi lỗi hoặc nhóm nhỏ một commit (chỉ tên bạn, không ghi tên AI), **không push** cho tới khi bạn review xong đợt.
- Sau mỗi đợt: `lune run tests/run.luau` (hiện 534 pass), `stylua --check src tests`, `selene src`, `rojo build`.
- Playtest trong Studio qua Rojo đang chạy: Co-op với `coopbot leave` (B1), hết trận PVP với `pvpbot` (B5, S14, S15), Device Simulator với A06 dọc/ngang, iPhone 17 Pro, iPad (B4, S8–S11, S13).
- Không kiểm được trong Studio, thêm vào `LAUNCH.md` mục A2/A3 để thử sau khi publish: B2 (tắt server khi đang có trận Ranked), B1 với hai tài khoản thật, B3 khi BXH đã đông người, tay cầm thật cho B5.
- Cập nhật `FINAL_REVIEW.md` (cột Trạng thái) và `LAUNCH.md` sau mỗi đợt.

## 6. Quyết định (2026-12-05)

1. B2: đồng ý cách sửa bằng `OnLastSave("Shutdown")`.
2. S4: tách `refreshSoon`, chỉ đọc bảng Supporters.
3. S8: nút Duel/Invite xuống dòng thứ hai trên màn hẹp.
4. Làm xong đợt 1 thì dừng để review, chưa sang đợt 2.

## 7. Kết quả đợt 1

| Lỗi | Commit | Đã kiểm |
|---|---|---|
| B1 | `79a2ede` | Đọc code; cần hai tài khoản thật (bot Co-op không phải `Player`) |
| S5 | `43e8648` | Đọc code |
| B2 | `20c8c53` | Một phần, xem dưới |
| B3 | `441912e` | Test `Leaderboards.namesToFetch` |
| B4 | `0687dd3` | Device Simulator, Galaxy A06 dọc và ngang, cả trạng thái 3 nút |
| B5 | `a363998` | Studio: hết trận với `pvpbot`, `flow` báo `context=false` |

Sai khác so với kế hoạch:

- **B4:** không dùng `UIScale` "Fit". Thử rồi: trên A06 ngang nút chỉ còn 26 px, dưới mức 44 px để bấm. Thay bằng phần thân `ScrollingFrame`; nút giữ 52 px, ở màn ngang thấp phải cuộn mới thấy Cancel (X và Esc vẫn huỷ).
- **B3:** giới hạn thật của `GetUserInfosByUserIdsAsync` là 250 kết quả mỗi phút, không phải 200 ID mỗi lần gọi; 100 ID mỗi lần làm mới (60 giây) nằm dưới cả hai.

**B2 còn mở.** Trong Studio, khi dừng Play, `PlayerRemoving` chạy **trước** `BindToClose` (đã in thứ tự: `PlayerRemoving` rồi mới `BindToClose DeveloperShutdown`). `DataService.beforeRelease` của `PvpService` vì vậy chốt trận là "left" và trừ Elo (thử: 983 → 964) trước khi `beforeShutdown` kịp huỷ trận. Phần đã sửa vẫn đúng: không còn kick sai câu, BXH được ghi trước khi dữ liệu bị nhả. Chưa biết server thật (Shut Down All Servers, cập nhật) có xoá người chơi trước `BindToClose` như Studio không; nếu có, cần thêm một cách nhận ra "rời vì server tắt" trước `PlayerRemoving`.

## 8. Kết quả đợt 2

21 commit trên `dev`, chưa push. 534 test pass, `selene` 0 cảnh báo, `stylua` và `rojo build` sạch.

| Lỗi | Commit | Đã kiểm |
|---|---|---|
| S1 | `722b561` | Test `Rooms.spec` (2 test mới) |
| S2 | `b5d3f6b` | Đọc code |
| S3 | `8300c77` | Đọc code |
| S4 | `9815f2d` | Đọc code |
| S6 | `06a40df` | Đọc code |
| S7 | `0008bf4` | Test mới, đã thấy fail khi bỏ phần sửa |
| S8 | `04791bf` | Device Simulator A06 dọc |
| S9 | `e82399d` | Device Simulator A06 dọc và ngang |
| S10 | `9837bf3` | Màn VS và màn kết quả trên A06 ngang: nền phủ kín, nội dung vừa màn |
| S11 | `b2f4ec5` | A06 dọc và ngang: `⚙` nằm cạnh Support us, không đè pill Level |
| S12 | `757af95` | Studio, A06 ngang: Pause → Rules; P không lọt xuống; Backspace đóng Rules mà Pause vẫn còn, Backspace lần nữa mới Resume |
| S13 | `9837bf3` | Cột `IN` hiện trên A06 dọc/ngang và iPad Pro 13" ngang |
| S14 | `f8ca557` | Đọc code |
| S15 | `be4cf65` | Test giữ hành vi xoay trước giờ bắt đầu |
| M1, M7 | `bf09200`, `1d6f85a` | Đọc code |
| M2 | `e18b95b` | Đọc code |
| M4 | `9837bf3` | Đọc code |
| M6 | `34b714c` | Đọc code |
| M8 | `91f1bbc` | Đọc code |
| M10 | `1a85b0c` | Đọc code |
| M11 | `2735b42` | Đọc code |
| M13 | `b2f4ec5` | Cùng S11 |
| M14 | `865b308` | Test `addExp` với NaN và vô cực |

Sai khác so với kế hoạch:

- **S15:** review nói client tự xoay khối trước giờ bắt đầu; không đúng, phiên phía client đã từ chối. Không đổi `PvpSync`, chỉ thêm test giữ hành vi đó. Phần huỷ kéo khi khay bị khoá vẫn làm.
- **S13:** không thêm chỉ báo mới; trận PVP thường dùng lại cột 88 px mà tutorial PVP đã có cho `IN`.
- **S1:** ngoài kiểm `canPlay`, `onRoomFormed` giờ rời hàng chờ cho mọi loại phòng (cả Co-op), không chỉ PVP.
- **M14:** `Matchmaker` không có gì cần sửa, không đụng.
- **M3, M5, M9, M12:** để sau như mục 4.

Đã xem nốt S10, S11, S12, S13 trong Studio sau khi gỡ kẹt. Chưa thử: bấm nút X của Rules bằng chuột (tool chuột của Studio MCP lệch khoảng 46 px trong Device Simulator nên bấm trượt; phím đóng chạy đúng, cùng một callback), phần lời mời Duel hết hạn của S12 (cần hai tài khoản). B2 từ đợt 1 vẫn mở.

Thấy thêm khi xem: nút trong bảng Pause cao 36 px trên A06 ngang, dưới mức 44 px (sửa ở đợt 3).

## 9. Kết quả đợt 3

Làm luôn theo yêu cầu (2026-12-05), không đợi số liệu sau publish. 5 commit trên `dev`, chưa push. 534 test pass, `selene` 0 cảnh báo, `stylua` và `rojo build` sạch.

| Lỗi | Commit | Đã kiểm |
|---|---|---|
| Nút Pause 36 px | `f89b54a` | A06 ngang: 4 nút xếp 2 cột, cao 52 px, bảng không còn thu nhỏ |
| M3 | `849d74a` | A06 ngang: các ô khay cách nhau 22 px; vùng chạm nút xoay ô 1 dừng ở x=468, ô 2 bắt đầu ở 471 |
| M5 | `f84df2f` | Đọc code |
| M9 | `cdfef39` | Đọc code |
| M12 | `2ccd446` | Đọc code; `ReducedMotionEnabled` chỉ đọc được, Studio không bật được để thử |

Cách làm:

- **Nút Pause:** trên màn ngang thấp (cùng điều kiện với bảng Game Over), 4 nút xếp lưới 2 cột thay vì một cột rồi thu cả bảng. Ở Co-op còn 3 nút thì nút thứ ba đứng một mình ở hàng dưới.
- **M3:** khi trận PVP ở màn ngang thấp, khoảng cách giữa các ô khay là 22 px (nửa vùng chạm). Phần chiều rộng của mỗi ô giảm từ 0,3 xuống 0,25 để hàng ô không tràn khay; trên A06 ô vẫn 45 px vì bị chiều cao giới hạn. Chữ `IN` của thẻ đối thủ sửa riêng sau (mục 10).
- **M5:** khi nhận tin xoá dữ liệu, mọi server bỏ các cặp Co-op đang chờ ghi của người đó và không ghi cặp nào có người đó trong 3 phút (script xoá đợi 20 giây rồi mới xoá).
- **M9:** đồng bộ lại lúc hết bài 6 hiện kết quả tutorial; phòng đóng trong 0,6 giây chờ không đẩy về Menu nữa nếu trận đã kết thúc.
- **M12:** chỉ tắt chuyển động trang trí: khối trôi ở Menu, bảng bật ra (`Clay.popIn`), bàn phồng khi xoá nhiều hàng hoặc sang bài tutorial mới, bàn PVP trượt khi nhận rác (mũi tên vẫn nháy), bảng kết quả PVP trượt lên, chấm nhấp nháy ở hàng chờ. Hiệu ứng đặt khối và xoá hàng giữ nguyên vì cho biết chuyện gì vừa xảy ra.

## 10. Sửa thêm sau đợt 3

| Lỗi | Commit | Đã kiểm |
|---|---|---|
| Chữ `IN` của thẻ đối thủ chạm mép trên thẻ (phần phụ của M3) | `8e9c14c` | A06 ngang: chữ ở y=65, phần trong của thẻ bắt đầu ở 63; ô `IN` còn 17 px |
| Popup tutorial Co-op và PVP có thể mở chồng nhau | `513170c` | Studio: mở popup thứ hai thì popup đầu đóng như khi bấm X (chạy `onClose`) |

Nguyên nhân chữ `IN`: mỗi ô trừ chỗ cho khoảng cách nhưng không trừ chỗ cho dòng chữ, nên cột cao hơn chỗ của nó 14 px. Popup: hai controller mỗi bên có một `CoopPromptView` cùng thứ tự hiển thị; giờ view chỉ cho một cái mở, cái mới thay cái cũ.

Còn lại không sửa: cảnh báo `rbxassetid://203785492 ... Asset type does not match` trong console mỗi lần Play, không có trong code lẫn place (nhiều khả năng do Roblox hoặc Device Simulator); ở Co-op bảng Pause có 3 nút nên nút thứ ba đứng một mình ở hàng dưới.

## 11. Sửa sau lượt review lại

Đã sửa đủ R1–R9 và RN1–RN6 ở mục 5.3 của [FINAL_REVIEW.md](FINAL_REVIEW.md); chi tiết từng mục ở mục 5.4 của file đó. 534 test pass, `selene` 0 cảnh báo, `stylua` và `rojo build` sạch; Play/Stop trong Studio không lỗi. Chưa commit.

Sai khác so với đề xuất của review:

- **R1:** thay vì tách thứ tự bằng tay, `DataService.beforeRelease`/`beforeShutdown` có thêm cờ `last`; BXH dùng cờ này nên luôn ghi sau khi trận Ranked được chốt, kể cả lúc tắt server.
- **R3:** chọn cách giữ chặn suốt đời server (gỡ khi người đó vào lại), không đổi `CoopService`.
- **RN1:** người vào lại hàng chờ trong lúc chờ MemoryStore thì cặp đó không được ghép (giữ vé mới của họ), thay vì ghép rồi phải rút họ khỏi hàng chờ.

B2 vẫn mở như mục 7.
