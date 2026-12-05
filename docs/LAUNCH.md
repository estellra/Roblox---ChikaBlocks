# Checklist trước khi public

Lập ngày 2026-11-26 từ tài liệu, config và lịch sử git; cập nhật 2026-12-04 (thêm tutorial Co-op, tutorial PVP và skin khối); 2026-12-05 (điền asset âm thanh và nhạc). Việc đã thử nhưng chưa ghi vào tài liệu vẫn để trống ở đây; tick lại khi xác nhận.

**Thứ tự đề xuất:** A4 → publish bản Private (đã có PVP) → A1, A2, A3 → sửa lỗi → A5 → phần B → public.

## Trước khi test

- **PVP đang bật** (`PVP.ENABLED = true`): Duel, Ranked và BXH Elo. **Hoãn (quyết định 2026-11-26):** mùa giải, medal, Top 10, badge hạng và icon hạng (`SEASONS_ENABLED`, `RANK_ICONS_ENABLED` = false trong `src/shared/Config.luau`).
- `dev` đang hơn `main` 53 commit (2026-12-04). Bản đã publish có thể chưa có Co-op, PVP, tutorial nhiều bước và skin khối, nên publish lại trước khi test (cách publish ở [QA.md](QA.md) mục 1).
- Test hai người cũng chạy được trong Studio (Test → Clients and Servers, 2 người), nhưng không thay được lượt thử trên server thật.

## A. Việc cần test

### A1. Một tài khoản, bản publish

Cách làm và điều kiện đạt của từng việc ở bảng trong [QA.md](QA.md) mục 2.

- [ ] Người chơi mới: tutorial hiện ngay, Output không lỗi
- [ ] Chơi hết một ván, màn Game Over đủ thông tin
- [ ] Best, level, EXP còn nguyên sau khi vào lại
- [ ] Leaderboard có tên mình, đủ bốn tab
- [ ] Mua hồi sinh thật (10 R$), Robux trừ đúng 1 lần
- [ ] Huỷ hộp mua, nút không bị kẹt
- [ ] Mua xong thoát ngay, vào lại vẫn còn lượt
- [ ] Mua gói 5 lượt xoay thật (25 R$), còn sau khi vào lại
- [ ] Donate thật 5 R$: "Your total" và Top supporters cập nhật
- [ ] Nút Invite friends (không chạy trong Studio)
- [ ] Mạng yếu: khối không bị đặt lại liên tục
- [ ] F9 → Server log không có dòng đỏ
- [ ] Âm thanh và nhạc phát trên bản publish, Output không có "failed to load"; nghe lại âm lượng từng cue, độ dài `deal`, độ rõ `partnerPlace`, chỗ nối vòng lặp nhạc ([PHASE8.md](PHASE8.md) mục Asset)

### A2. Hai tài khoản thật (cả hai đã xong tutorial)

**Lời mời và phòng** ([PHASE5.md](PHASE5.md))

- [ ] Mời, nhận, từ chối, rút lời mời
- [ ] Lời mời hết hạn sau 30 giây, mời lại trong 60 giây
- [ ] Rời phòng, đóng client, người vào sau hiện trong danh sách
- [ ] Phím Esc / Backspace

**Co-op** ([PHASE5.md](PHASE5.md))

- [ ] Chơi trọn một ván
- [ ] Hai người thả đè nhau: khối về khay, không có cảnh báo resync
- [ ] Thấy bóng khối của bạn chơi
- [ ] Một người rời: hiện "Partner left", người ở lại kéo được khối còn lại, điểm được chốt
- [ ] Treo máy 45 giây rồi Take over
- [ ] Play again cần cả hai đồng ý
- [ ] Menu / Leave run; nhận lời mời khi đang chơi solo hoặc đang mở Leaderboard, Support
- [ ] Bảng Co-op ghi theo cặp "A & B", điểm thấp hơn không ghi đè
- [ ] EXP và level up
- [ ] Xoay khối: bạn chơi thấy khối xoay, không xoay được khối của người kia
- [ ] Mua gói xoay giữa ván Co-op
- [ ] Hồi sinh: cả hai thấy nút, một người trả thì cả hai chơi tiếp
- [ ] Cả hai cùng bấm mua: chỉ tính một lượt, lượt kia còn lại
- [ ] Người ở lại một mình vẫn hồi sinh được
- [ ] Game over lần hai cộng dồn EXP đúng
- [ ] Xoay khối không làm mất lượt Take over

**PVP Duel** ([PHASE6.md](PHASE6.md))

- [ ] Mời, nhận, từ chối
- [ ] Trọn trận 3 phút, bảng nhỏ của đối thủ cập nhật
- [ ] Gửi và nhận rác
- [ ] Một bên đóng game: bên kia thắng
- [ ] Mạng chậm: đồng hồ hai máy và nước đi sát giờ
- [ ] Đấu lại

**Ranked và bảng Rank** ([PHASE6.md](PHASE6.md))

- [ ] Ghép cặp được, điểm đổi đúng
- [ ] Trận thứ 3 của cùng một cặp trong 24 giờ báo "Unrated"
- [ ] Rời trận rồi vào lại: bị trừ điểm
- [ ] Vào bằng thiết bị thứ hai giữa trận: bị trừ điểm
- [ ] Private server không có Ranked
- [ ] Dưới level 3 thấy lý do bị khoá
- [ ] Đủ 5 trận thì hiện trên tab Rank (mỗi cặp chỉ tính 2 trận mỗi ngày, nên cần thêm đối thủ hoặc nhiều ngày)

### A2b. Tutorial Co-op và PVP, hai tài khoản thật

Một tài khoản chưa chơi Co-op hoặc PVP. Chi tiết ở [PHASE7.md](PHASE7.md), mục Test thủ công của M32 và M33.

- [ ] Co-op: popup lời mời có dòng "Playing the tutorial declines …"; Skip thì vào phòng, Play tutorial thì người mời thấy bị từ chối
- [ ] Co-op: lời mời hết hạn khi popup đang mở
- [ ] PVP: người chưa chơi bấm Ranked / Duel hoặc nhận lời mời Duel thì thấy popup; Play tutorial thì người mời thấy bị từ chối
- [ ] PVP: ván thử chạy đủ 3 phút; gợi ý trong ván thật, tắt được bằng "Match tips"
- [ ] Thoát giữa tutorial rồi vào lại; sau tutorial vào một ván thật
- [ ] Đi hết hai tutorial bằng cảm ứng và bằng tay cầm

### A2c. Skin khối ([PHASE4.md](PHASE4.md))

- [ ] Đổi skin, thoát, vào lại (cả server khác): vẫn đúng skin, ảnh hiện trên server thật
- [ ] PVP: mỗi người thấy bảng đối thủ theo skin của đối thủ
- [ ] Co-op: viền nhấn nước của bạn chơi nhìn được trên Gem, Plush và Sketch
- [ ] Tay cầm: nút "Wardrobe", chọn thẻ, "Use", đóng bằng B
- [ ] Điện thoại thật: chi tiết skin còn nhìn ra ở cỡ ô nhỏ

### A3. Thiết bị

PVP chưa có mockup điện thoại và chưa được thử cảm ứng hay màn dọc; đây là phần hở lớn nhất.

- [ ] Điện thoại thật, dọc và ngang: solo
- [ ] Điện thoại thật, dọc và ngang: Co-op
- [ ] Điện thoại thật, dọc và ngang: PVP và màn chờ ghép trận
- [ ] Điện thoại thật, dọc và ngang: Leaderboard, Support
- [ ] Kéo thả không giật; ngón thứ hai xoay được khối khi đang kéo
- [ ] Tay cầm (LB/RB, A, B, Y) và bàn phím (mũi tên, Enter, Esc)

### A4. Mới sửa, chưa thử trong Studio

- [x] Nút Ranked bị khoá hiện kèm lý do (đã xác nhận trong Studio: `"Reach level 3 to play ranked."`)
- [x] Forfeit phải bấm hai lần (đã xác nhận trong Studio: bấm 1 → `"Sure? Tap again"`, bấm 2 → thua và trừ Elo; xem thêm lỗi hẹn giờ nhỏ S14 ở [FINAL_REVIEW.md](FINAL_REVIEW.md))
- [ ] Hàng nút Ranked, Co-op, Top, Skins trên màn thấp (hiển thị được nhưng chữ `"Ranked"`/`"Co-op"` sát mép nút và nút Settings `⚙` đè lên pill Level ở màn ngang thấp — xem S11 ở [FINAL_REVIEW.md](FINAL_REVIEW.md))
- [x] Hạng chỉ hiện bằng tên và điểm, không có huy hiệu hay dòng Season (đã xác nhận ở hàng chờ Ranked và tab Rank)

### A5. Người mới và vận hành

- [ ] Phép thử 15 giây với ít nhất 5 người chưa từng thấy game ([QA.md](QA.md) mục 3)
- [ ] Ít nhất 95% người thử không gặp lỗi
- [ ] `lune run scripts/erase-user.luau <userId> --dry-run`, rồi xoá thật trên tài khoản thử; kiểm tra profile, các bảng điểm, dòng cặp Co-op và bảng `Rank_all`
- [ ] Analytics có số liệu: `ReviveOffer`, onboarding, `CoopInvite`, `CoopReviveOffer`, `PvpQueue`, `PvpQueueWait`

## B. Việc còn lại trước khi public

### Nên coi là bắt buộc

- [ ] Sửa các lỗi tìm được ở phần A, nhất là giao diện điện thoại
- [x] Lỗi đã biết: Pause của ván Co-op thường hiện "Play again" và "Menu" thay vì "Leave run" (`GameController.attachSource`, xem M32 trong [PHASE7.md](PHASE7.md); đã xác nhận trong Studio 2026-12-05)
- [x] Lỗi đã biết: trên điện thoại ngang, dòng "Rotate: 1 free" đè nhẹ lên nút xoay trong ván PVP (đã xác nhận hết đè trên Device Simulator iPhone 17 Pro và Galaxy A06 ngang 2026-12-05; còn chờ xem lại trên máy thật)
- [x] Review code Co-op và PVP về bảo mật và mất dữ liệu (hoàn tất 2026-12-05, kết quả ở [FINAL_REVIEW.md](FINAL_REVIEW.md))
- [ ] **Chặn publish (B1):** Sửa race condition `PlayerRemoving` giữa `CoopService` và `RoomService` (`CoopService.luau:556-562`, `init.server.luau:28-35`) có thể làm treo ván Co-op người ở lại và không chốt `countedScore`
- [ ] **Chặn publish (B2):** Sửa thứ tự `BindToClose` với `ProfileStore` (`DataService.luau:41-46`, `PvpService.luau:933-937`, `LeaderboardService.luau:515-529`) khiến tắt server có kế hoạch làm cả hai người Ranked bị trừ điểm thua, kick sai câu báo và mất flush BXH cuối
- [ ] **Chặn publish (B3):** Lọc trùng, bỏ ID ≤ 0 và chia lô ≤ 200 cho `LeaderboardService.resolveNames` (`LeaderboardService.luau:213-238`) để không vỡ tên BXH khi bảng đông người
- [ ] **Chặn publish (B4):** Sửa `QueueView` cứng `520 px` và không cuộn/co (`QueueView.luau:19,232-244`) bị cắt mất nút `X` và nút bấm trên điện thoại dọc/ngang
- [ ] **Chặn publish (B5):** Thêm `finished` vào `PvpRunController.source` (`PvpRunController.luau:470-499`) và đặt `SelectedObject` trên `PvpView.showResult` để tay cầm/phím `P` không bị kẹt đằng sau màn kết quả PVP
- [ ] Sửa các lỗi giao diện điện thoại / lối chơi mức Nên sửa (S1–S15 trong [FINAL_REVIEW.md](FINAL_REVIEW.md)): tên người chơi mất trên màn Co-op dọc khi có nút Duel (S8), chữ tab Leaderboard tràn (S9), màn VS PVP tràn (S10), nút Settings đè pill Level/logo trên điện thoại (S11), cột `IN` cắt trên iPad/mất trên điện thoại dọc (S13), `PvpRulesView` đè lên trận (S12), hàng chờ + phòng Co-op chồng nhau (S1), `waitUntilSaved` treo khi DataStore lỗi thoáng qua (S2)
- [ ] Creator Hub: bảng câu hỏi độ tuổi
- [ ] Creator Hub: Developer Product *On Sale*, đúng giá (hồi sinh, gói xoay, donate)
- [ ] Creator Hub: server 12–16 người
- [ ] Trang game: tên, mô tả, icon và thumbnail làm từ asset của mình
- [ ] Kiểm tra chính sách donate hiện hành của Roblox
- [ ] Quyết định tên "ChikaBlocks": còn gần "Chiikawa", có rủi ro thương hiệu
- [ ] Publish vào đúng experience đang giữ các Developer Product
- [ ] Merge `dev` vào `main`
- [ ] Đổi Privacy từ Private sang Public

### Nên có, không chặn

- [x] Badge: 9 badge mốc (`Config.MILESTONES`), đã điền ID (2026-12-05); badge cuối trên Roblox tên "Block Expert", danh hiệu trong game là "Block Master"
- [x] Âm thanh và nhạc: đủ 25 SFX và 3 bài nhạc trong `Theme.Sounds` / `Theme.Music` (2026-12-05); việc nghe lại nằm ở A1
- [ ] VFX bổ sung (M36, [PHASE8.md](PHASE8.md))
- [ ] Kiểm kiểu `--!strict` bằng luau-lsp

### Sau khi public

- [ ] Theo dõi Analytics và F9 ([QA.md](QA.md) mục 4): funnel mua hàng, `CoopConflict`
- [ ] Quảng cáo thưởng (cần ít nhất 2.000 người chơi mỗi tháng)
- [ ] Webhook hoàn tiền
- [ ] Phần còn lại của giai đoạn 4: theme bảng, hiệu ứng combo, cửa hàng cosmetic

## Khi bật lại các phần phụ của PVP

- [ ] Bật `SEASONS_ENABLED`. BXH chuyển từ `Rank_all` sang `Rank_<mùa>`, bắt đầu từ bảng trống
- [ ] Đặt `PVP.RATING.REWARDS_FROM_SEASON` bằng tháng kế tiếp tháng bật mùa (giá trị `2027M01` hiện tại có thể đã cũ)
- [ ] Bật `RANK_ICONS_ENABLED`, kiểm tra ảnh huy hiệu đã được Roblox duyệt
- [ ] Tạo 3 badge hạng (`TIER_BADGES`)
- [ ] Thông báo chuyển mùa và mockup các màn PVP còn thiếu
- [ ] Ghép liên server (M29), chỉ khi hàng chờ vắng
