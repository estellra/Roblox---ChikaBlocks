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

### A4. Còn phải test tay (sau đợt 1 và 2)

Đã xác nhận trong Studio: nút Ranked khoá có lý do, Forfeit bấm hai lần, hạng chỉ hiện tên và điểm, và S8–S13 trên Device Simulator (A06 dọc/ngang, iPad Pro 13" ngang). Phần dưới không thử được trong Studio.

**Hai tài khoản thật**

- [ ] B1: đang chơi Co-op, một người thoát hẳn game; người ở lại nhận "takeover", kéo được khối của người rời, ván không kẹt
- [ ] B2: đang trận Ranked, Creator Hub → Shut Down All Servers; vào lại, Elo cả hai không đổi, không thấy câu "Your data was opened on another server". **B2 còn mở:** trong Studio Elo vẫn bị trừ (xem [FIX_PLAN.md](FIX_PLAN.md) mục 7); test này cho biết server thật có giống Studio không
- [ ] S1: A đang trong hàng chờ Ranked, B mời A chơi Co-op; A nhận lời thì A rời hàng chờ, không bị ghép Ranked cùng lúc. Mời một người chưa xong tutorial thì báo "not ready"
- [ ] S12: B mời A Duel, A chưa xong tutorial PVP nên hiện bảng hỏi tutorial; để lời mời hết hạn thì bảng hỏi tự đóng và hiện "That invite is no longer open."

**Điện thoại thật (dọc và ngang), cảm ứng**

- [ ] Menu: hàng Ranked, Co-op, Top, Skins và nút `⚙` không đè pill Level hay logo (S11)
- [ ] Co-op dọc: nút Duel/Invite xuống dòng hai, tên không mất (S8); chữ tab Leaderboard không tràn (S9)
- [ ] Màn chờ Ranked, cả sau mốc 20 giây (3 nút); ở ngang phần thân cuộn, X và Esc vẫn huỷ được (B4)
- [ ] PVP: màn VS và màn kết quả phủ kín, chữ nằm trong vùng an toàn trên iPhone có tai thỏ (S10); cột `IN` hiện đủ (S13); ở màn ngang thấp hàng thẻ VS không đè "Starting…" (R8)
- [ ] Màn chờ Ranked: viền hai bên các nút không bị cắt, thanh cuộn không đè nút (R6)
- [ ] PVP: chạm nút X của trang Rules mở từ Pause (Studio MCP bấm chuột lệch trong Device Simulator nên chưa thử được, phím đóng thì chạy)
- [ ] Bảng Pause ở màn ngang: 4 nút xếp 2 cột, bấm dễ (đã xem trong Studio, `f89b54a`)
- [ ] PVP màn ngang: chạm nút xoay ô 1 không nhấc khối ô 2 (M3, `849d74a`)
- [ ] Bật "Reduce Motion" trong cài đặt Roblox: khối ở Menu đứng yên, bảng hiện ngay không bật, bàn PVP không trượt khi nhận rác (M12)

**Tay cầm thật**

- [ ] B5: hết trận PVP, nút đầu tiên của màn kết quả được chọn, A bấm được, P không mở Pause
- [ ] R7: Duel giao hữu, bấm Play again bằng tay cầm (hoặc đối thủ rời): ô chọn chuyển sang Menu, không mất focus

**Server thật, khi đã có người chơi**

- [ ] B3: server mới mở khi BXH đã đông; tên người chơi offline hiện dần trong vài phút, không kẹt ở "Player"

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
- [x] **Chặn publish (B1):** Sửa race condition `PlayerRemoving` giữa `CoopService` và `RoomService` (`79a2ede`; còn thử hai tài khoản ở A4)
- [ ] **Chặn publish (B2):** Tắt server có kế hoạch không được trừ Elo Ranked. Đã sửa kick sai câu và flush BXH cuối (`20c8c53`). `BindToClose` của `LeaderboardService` giờ chạy `beforeShutdown` trước khi chờ (R2, đã sửa). **Còn mở:** trong Studio `PlayerRemoving` chạy trước `BindToClose`, nên `PvpService` tính trận là "left" (thua) trước khi có tín hiệu tắt server (cần thử trên bản Private)
- [x] **Chặn publish (B3):** Lọc trùng, bỏ ID ≤ 0, hỏi tối đa 100 tên mỗi lần làm mới (`441912e`)
- [x] **Chặn publish (B4):** `QueueView` co theo bề ngang, phần thân cuộn được khi màn thấp (`0687dd3`; đã xem lại trên Galaxy A06 dọc và ngang)
- [x] **Chặn publish (B5):** Tay cầm và phím `P` không còn kẹt sau màn kết quả PVP (`a363998`; đã xác nhận lại `context=false` trong Studio)
- [x] **S5 (regression R1):** đã sửa (flush BXH chạy sau cùng trong `beforeRelease`, xem mục 5.4 của [FINAL_REVIEW.md](FINAL_REVIEW.md)). Trước đó: `LeaderboardService.PlayerRemoving` xoá `written`/`lastFlush` trước `beforeRelease` tuỳ thứ tự service, và có thể rò rỉ tham chiếu `Player` / ghi trùng tới 7 bảng khi `PvpService.beforeRelease` chạy sau `LeaderboardService.beforeRelease` (xem R1 trong [FINAL_REVIEW.md](FINAL_REVIEW.md))
- [x] Sửa các lỗi mức Nên sửa S1–S15 và M1–M14 trong [FINAL_REVIEW.md](FINAL_REVIEW.md) (đợt 2–3, `722b561`…`47353f9`); các khe hở R1–R9, RN1–RN6 của lượt review lại đã sửa (mục 5.4 của [FINAL_REVIEW.md](FINAL_REVIEW.md)); còn các mục thử máy thật ở A4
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
