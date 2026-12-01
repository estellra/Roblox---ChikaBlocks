# Giai đoạn 7: Tutorial nhiều bước, tutorial Co-op và PVP

> Plan, các câu hỏi đã chốt (2026-12-01), xem [Quyết định đã chốt](#quyết-định-đã-chốt). Tutorial solo (M30–M31) đã làm, xem [Kết quả M30](#kết-quả-m30) và [Kết quả M31](#kết-quả-m31); tutorial Co-op (M32) đã code, xem [Kết quả M32](#kết-quả-m32); M33 chưa.

## Bối cảnh

- Tutorial hiện tại (`Shared/Tutorial.luau`, `TutorialController`, `TutorialView`) chỉ có **một nước**: bảng cố định, khay `I3_H, O2, L3_1`, mũi tên chỉ khối 1 vào hàng đáy. Nước đầu tiên được server nhận là `tutorialDone = true` (`GameService`, dòng "The tutorial counts as done once its first move lands"), sau đó ván chạy tiếp như ván thường.
- Người chơi chưa từng được dạy: xóa **cột**, xóa nhiều hàng một lúc, **combo**, **dọn sạch bảng**, **xoay**, và chuyện thua khi không khối nào vừa.
- Co-op và PVP không có tutorial. Luật riêng của hai mode (khay chia đôi, chờ bạn chơi, thua chung; đồng hồ, đòn, rác, hàng rác vụn, "Stuck") chỉ nằm trong doc.
- Có sẵn để tái dùng: `TutorialView` (thẻ hướng dẫn, bàn tay, mũi tên chấm, ô đích, nút Skip, tip), bot luyện tập PVP chạy trên server (`PvpService`, kind `"bot"`), bạn chơi giả `coopbot` (hiện **chỉ có trong Studio**, nằm ở `DebugService`), funnel onboarding 6 bước trong `Telemetry`.
- Skill đã nạp: `roblox-analytics-liveops` (funnel onboarding phải tuần tự, log từ server; funnel khác dùng `LogFunnelStepEvent`). Không có chỗ nào ngược với hướng dưới đây.

## Mục tiêu

1. Tutorial solo gồm **nhiều bài ngắn**, mỗi bài dạy một luật, rồi một phần **chơi tự do tới mốc điểm**. Đủ điểm thì tutorial kết thúc (màn "Tutorial complete"), lúc đó mới tính `tutorialDone`.
2. Tutorial Co-op và tutorial PVP, chơi được thật (có bạn chơi / đối thủ là bot), để người chơi hiểu luật trước ván thật.
3. Mọi bước do **server** quyết (bảng, khay, đã qua bài chưa); client chỉ vẽ hướng dẫn. Không ai lấy tutorial để cày điểm hay EXP.
4. Bỏ qua (Skip) được ở mọi lúc; "How to play" mở lại được bất cứ lúc nào.

## Tutorial solo

### Các bài

Cả 7 bài nằm trong **một lần chơi liền mạch** (một run `"tutorial"`), không phải 7 lần vào game. Mỗi bài là một bảng dựng sẵn + một khay cố định + một **mục tiêu**. Đạt mục tiêu thì server chia bài kế ngay trong ván đó (bảng mới trượt vào, điểm giữ nguyên). Dùng hết khay mà chưa đạt thì bài **làm lại từ đầu** ("Try again!"), không có game over.

| # | Bài | Dạy gì | Mục tiêu | Gợi ý trên màn |
|---|---|---|---|---|
| 1 | Kéo khối | Kéo/thả, đặt vào bảng | Lấp đầy 1 hàng | Bàn tay + mũi tên như bây giờ |
| 2 | Cột cũng xóa | Cột đầy cũng biến mất | Xóa 1 cột | Ô đích sáng ở cột |
| 3 | Xóa nhiều một lúc | Hàng + cột cùng lúc được nhiều điểm hơn | Xóa ≥ 2 đường trong 1 nước | Chỉ ô giao của hàng và cột |
| 4 | Combo | Xóa liên tiếp nhân điểm; nghỉ quá `COMBO_GRACE_MOVES` nước thì mất | Đạt combo x3 | Thanh combo nhấp nháy |
| 5 | Xoay | Lượt xoay miễn phí, khối chỉ vừa khi xoay | Đặt khối sau khi xoay | Chỉ nút xoay, rồi chỗ đặt |
| 6 | Dọn sạch bảng | Bảng trống được thưởng lớn | Dọn sạch bảng | Không chỉ chỗ, chỉ ghi "Empty the board!" |
| 7 | Chơi tự do | Khối chia ngẫu nhiên như ván thật; thua khi không khối nào vừa | Đạt `TUTORIAL.TARGET_SCORE` điểm (đề xuất 1000) | Thanh tiến độ "Score 420 / 1000" thay cho thanh điểm |

- Bài 7 dùng nguồn khối thường với **mercy cao hơn** (dễ hơn ván thật). Nếu kẹt trước khi đủ điểm: server tự xóa giữa bảng như hồi sinh (miễn phí, không giới hạn) và ghi "Board cleared, keep going!" — không có game over trong tutorial.
- Đủ điểm: khay khóa, hiện panel **"Tutorial complete!"** với nút **Play** (vào ván thường) và **Menu**. Lúc này server mới ghi `tutorialDone`.
- Bố cục bài đặt trong `Shared/Tutorial.luau` dạng chuỗi như `ROWS` hiện nay, nên chỉnh độ dài/độ khó chỉ sửa một file. Test kiểm từng bài **giải được** bằng khay của nó (dùng solver của `Generator`).

### Kiến trúc

- `Shared/Tutorial.luau`: thành danh sách `LESSONS` (`rows`, `tray`, `goal`, `hint?`, `copyKey`) + `TARGET_SCORE` + hàm thuần `goalMet(goal, before, result, session)`.
- `GameRuns` (server): run `"tutorial"` có thêm `lesson` (số bài). Sau mỗi nước: đạt mục tiêu → dựng bảng/khay bài kế; hết khay mà chưa đạt → dựng lại bài đó; bài 7 đủ điểm → `completed`. Thêm `GameSession` một hàm `resetBoard(board, tray)` (giữ điểm) để không phải tạo session mới.
- Giao thức: `MoveResult` hiện đã trả bộ khối mới; thêm một trường `tutorial = { lesson, event = "next" | "retry" | "done", board? }`. Client nhận `board` thì vẽ lại (hiệu ứng trượt bảng mới vào).
- `TutorialController`: máy trạng thái theo `lesson`; mỗi bài có thẻ chữ riêng (theo thiết bị, như hàm `copy()` hiện nay) và gợi ý riêng. Thêm panel kết thúc vào `TutorialView`.
- `GameService`: bỏ "xong tutorial ở nước đầu"; chỉ ghi khi `completed` hoặc Skip.
- **Điểm tutorial không tính**: không vào best, leaderboard, số ván đã chơi, không cho EXP theo điểm (bài dựng sẵn quá dễ).
- **Quà hoàn tất lần đầu:** `TUTORIAL.REWARD_EXP` (100 EXP, vừa đủ lên level 2) cho lần **hoàn tất** đầu tiên, ghi cờ `tutorialRewarded` riêng. Cờ riêng vì Skip cũng đặt `tutorialDone`: người đã Skip sau này vào "How to play" và chơi hết vẫn nhận quà một lần. Panel hoàn tất hiện "+100 EXP" và thanh EXP.
- Người chơi cũ đã có `tutorialDone = true` không bị bắt chơi lại; "How to play" vẫn mở được bản mới.

### Analytics

- Onboarding funnel (chỉ có một): giữ 6 bước hiện có, nhưng chen các bài vào giữa bước 2 và 3 sẽ làm đổi nghĩa số bước. Đề xuất: **giữ nguyên funnel onboarding**, thêm funnel riêng `TutorialSolo` (bước = bài 1…7 + `Completed`, session = runId) bằng `LogFunnelStepEvent`, cộng sự kiện `TutorialSkipped` có field bài đang ở.

## Tutorial Co-op

Chơi với **bạn chơi bot tên "Blocky"** trên server (đưa `coopbot` từ `DebugService` ra thành bot thật của `CoopService`, như bot luyện tập của PVP). Bot làm theo kịch bản ở các bài đầu, tự đặt khối ở bài cuối. Cũng như solo: một lần chơi liền mạch.

| # | Bài | Dạy gì | Mục tiêu |
|---|---|---|---|
| 1 | Khay chia đôi | Ô 1–2 của bạn, ô 3–4 của bạn chơi (viền màu theo người); thử kéo khối của bạn chơi thì bị từ chối | Đặt 2 khối của mình |
| 2 | Chờ nhau | Bộ mới chỉ chia khi cả 4 khối đã đặt: hiện "Waiting for Blocky…" rồi bot đặt | Thấy bộ mới tới |
| 3 | Bảng chung, điểm chung | Bot đặt một khối gần đầy hàng, bạn hoàn tất hàng; điểm cộng cho cả đội, phần đóng góp riêng | Xóa hàng bot đã dựng |
| 4 | Thua chung | Khối của bạn không vừa nhưng của bot vừa thì chưa thua: chờ bot dọn chỗ | Đặt khối sau khi bot xóa hàng |
| 5 | Chơi cùng | Bot tự chơi | Đội đạt `COOP_TUTORIAL.TARGET_SCORE` (đề xuất 600) |

- Thẻ cuối: luật còn lại chỉ nói bằng chữ (rời ván thì điểm Co-op chốt lại; treo máy 45 giây thì bạn chơi được "Take over"; xoay là của riêng mỗi người).
- **Không bắt buộc.** Chưa xong tutorial Co-op thì mỗi lần bấm **Co-op** (hoặc nhận lời mời) hiện popup "New to Co-op? Play the tutorial first (2 min)" với **Play tutorial** / **Skip**, kèm ô "Don't ask again". Nút **"How Co-op works"** trên màn Co-op mở tutorial bất cứ lúc nào. Khi popup hiện lúc nhận lời mời, bấm Play tutorial là từ chối lời mời đó (popup ghi rõ "This declines <tên>'s invite").
- Không tính bảng Co-op, không EXP theo điểm, không vào funnel `CoopInvite`. Hoàn tất lần đầu: `COOP.TUTORIAL_REWARD_EXP` (50 EXP), cờ `coopTutorialRewarded`.
- Lưu `coopTutorialDone` trong `PlayerData` (migration thêm trường, mặc định `false`; người đã chơi ≥ 1 ván Co-op coi như đã xong).

## Tutorial PVP

Chơi với **bot luyện tập** đã có (kind `"bot"`, đổi tên hiển thị thành "Blocky" cho cùng với Co-op), thêm kind `"tutorial"`: không đồng hồ ở các bài đầu, bot đứng yên hoặc làm theo kịch bản, không tính rank. Một lần chơi liền mạch.

| # | Bài | Dạy gì | Mục tiêu |
|---|---|---|---|
| 1 | Đua điểm | Mỗi người một bảng, cùng bộ khối; hết 3 phút ai điểm cao hơn thắng | Ghi 1 hàng (thấy điểm hai bên) |
| 2 | Gửi đòn | Xóa ≥ 2 đường một lúc → hàng rác sang bảng đối thủ (bảng nhỏ bên cạnh rung) | Xóa 2 đường một lúc |
| 3 | Rác tới | Bot gửi 1 hàng rác: mũi tên báo trước hướng (đáy/trái/phải); rác chỉ vào lúc bạn đặt xong khối thứ 3 | Đặt hết bộ, nhìn rác vào |
| 4 | Đỡ đòn | Có rác đang chờ, xóa 2 đường để triệt tiêu trước khi nó vào | Hàng chờ về 0 |
| 5 | Hàng rác vụn | Hàng quá nửa là rác xóa không có điểm/combo/đòn | Xóa 1 hàng rác (thấy "Junk") |
| 6 | Kẹt | Không khối nào vừa: giữa bảng được dọn, khay khóa 5 giây — mất thời gian, không thua | Qua lần khóa |
| 7 | Ván thử | Ván 60 giây với bot chậm, có đồng hồ thật | Hết giờ (thắng hay thua đều xong) |

- **Không bắt buộc**, cùng kiểu popup như Co-op: chưa xong thì bấm **Ranked** / **Duel** / nhận lời mời Duel hiện "New to PVP? Play the tutorial first (3 min)" với **Play tutorial** / **Skip** và "Don't ask again". Điều kiện vào Ranked giữ nguyên (`RankedRules` không đổi). Nút **"How PVP works"** trên màn hàng chờ.
- Lưu `pvpTutorialDone`. Không tính rank, không vào bảng Rank, không vào funnel `PvpQueue`. Hoàn tất lần đầu: `PVP.TUTORIAL_REWARD_EXP` (50 EXP), cờ `pvpTutorialRewarded`.

## Các mốc

| Mốc | Nội dung | Ghi chú |
|---|---|---|
| M30 | Tutorial solo nhiều bài: `Tutorial.LESSONS`, `GameRuns`, `GameService`, giao thức, test bài giải được, test server qua bài/làm lại/hoàn tất | Pure Luau, test trước |
| M31 | Client tutorial solo: `TutorialController` theo bài, thẻ chữ theo thiết bị, panel hoàn tất, analytics `TutorialSolo` | Thử trong Studio qua MCP (chuột, bàn phím, tay cầm) |
| M32 | Tutorial Co-op: bot Co-op ngoài Studio, kịch bản bài, `coopTutorialDone`, giao diện | |
| M33 | Tutorial PVP: kind `"tutorial"`, kịch bản bot, `pvpTutorialDone`, giao diện | Đụng `PvpService`/`PvpSession`; làm ở đây (đã chốt), báo teammate trước khi sửa |

M30–M31 làm trước và ra bản được một mình. M32 và M33 không phụ thuộc nhau.

## Test

- `tests/Tutorial.spec.luau`: mỗi bài có bố cục hợp lệ (8×8, khay tồn tại), giải được, mục tiêu đạt được bằng khay của bài; `goalMet` đúng cho từng loại mục tiêu.
- `tests/GameRuns.spec.luau` (file mới cho phần mới, không sửa test cũ trừ test "xong ở nước đầu"): qua bài, làm lại bài khi hết khay, bài 7 kẹt thì dọn giữa bảng, đủ điểm thì `completed`, điểm tutorial không vào best.
- `PlayerData.spec`: migration hai cờ mới; `RankedRules.spec` nếu thêm điều kiện.
- Thử tay trong Studio qua MCP: đi hết 7 bài bằng chuột, bàn phím, tay cầm; Skip ở giữa; How to play sau khi đã xong. Thử hai người thật: chỉ cần cho Co-op/PVP thật, không cần cho tutorial (bạn chơi là bot).

## Quyết định đã chốt

1. **Mỗi tutorial là một lần chơi liền mạch**, các bài nối tiếp trong cùng một ván.
2. **Điểm tutorial không tính** vào best, leaderboard, EXP theo điểm. Lần **hoàn tất đầu tiên** được tặng EXP một lần: solo 100 (đủ lên level 2), Co-op 50, PVP 50. Số nằm trong `Config`, chỉnh được.
3. **Mốc điểm kết thúc tutorial solo: 1000.**
4. **Tutorial Co-op và PVP không bắt buộc**: popup hỏi trước khi chơi (Play tutorial / Skip / Don't ask again). Ranked không thêm điều kiện.
5. **M33 (tutorial PVP) làm ở đây**, dù code PVP M24–M29 do teammate viết.
6. **Bot tên "Blocky"** (bạn chơi Co-op và đối thủ trong tutorial PVP).

## Kết quả M30

Làm ngày 2026-12-01. Chỉ phần server và shared; chưa đụng client, **chưa chạy thử trong Studio**.

### Đã làm

- `Shared/Tutorial.luau`: `LESSONS` 7 bài (`copyKey`, `rows`, `tray`, `goal`, `hint?`) + `goalMet` thuần + `canRotate(lesson)`. `HINT`, `newBoard()`, `tray()` không truyền số bài vẫn là bài 1 nên client hiện tại không vỡ. Số nằm ở `Config.TUTORIAL` (`TARGET_SCORE = 1000`, `REWARD_EXP = 100`, mercy ô nhỏ x4 cho bài 7, ván thường là x2).

| # | Khay | Mục tiêu | Ghi chú |
|---|---|---|---|
| 1 | `I3_H, O2, L3_1` | 1 hàng | Giữ nguyên nước mở đầu cũ |
| 2 | `I3_V, O2, I2_H` | 1 cột | |
| 3 | `L3_1, I2_H, O2` | 2 đường một nước | `L3_1` đặt ở chỗ giao hàng và cột |
| 4 | `I2_H, I3_H, I4_H` | combo x3 | Ba hàng, mỗi khối một hàng |
| 5 | `I4_H, I2_H, Dot` | đặt khối đã xoay | `I4_H` không có chỗ nào nằm ngang, xoay mới vừa |
| 6 | `I4_H, I3_H, O2` | bảng trống | Cần đúng cả 3 khối, thứ tự nào cũng được |
| 7 | `T4_1, I3_H, O2`, rồi ngẫu nhiên | 1000 điểm | Bảng trống lúc bắt đầu |

- `GameSession`: thêm `resetBoard(board, tray, freeTurns?)` (giữ điểm và số nước, **combo về 0**) và `clearMiddle()` (phần "dọn bảng" của revive, không tính là revive). Ván thường, Co-op, PVP không đổi hành vi.
- `GameRuns`: run `"tutorial"` có `lesson`; đạt mục tiêu thì nạp bài kế; hết khay **hoặc không khối nào vừa** mà chưa đạt thì làm lại bài; bài 7 kẹt thì dọn giữa bảng; đủ điểm thì `done`, khay khóa. Tutorial không đụng `best`, không bao giờ game over.
- Giao thức (mô tả ở `Net.luau`): `MoveResult` thêm tham số thứ 7 `tutorial = { lesson, event, board? }`, chỉ gửi khi bài thay đổi; `next`/`retry` kèm `board` và `set` là khay mới. `GameState` của run tutorial có `tutorial = { lesson, done }`.
- `GameService`: bỏ "xong ở nước đầu"; `tutorialDone` chỉ ghi khi hoàn tất hoặc Skip. Điểm tutorial không vào best, số ván, leaderboard, EXP, mốc danh hiệu. Hoàn tất lần đầu: +100 EXP (cờ `tutorialRewarded`), rồi gửi `RunRewards` (`expGained` = 0 nếu đã nhận trước đó) và `Profile`.
- `PlayerData`: `tutorialRewarded = false`. Không cần migration (Reconcile chép trường mới), version vẫn 3.
- Analytics: funnel `TutorialSolo` (bước `Lesson1`…`Lesson7`, `Completed`; session = runId); `TutorialSkipped` có field bài đang ở; ván hoàn tất log `RunScore`… với kết thúc `"completed"`. Funnel onboarding giữ nguyên.
- Lệnh debug reset xóa cả `tutorialRewarded`.

### Những chỗ tự quyết (plan chưa nói rõ)

- **Xoay chỉ bật từ bài 5**, và trong tutorial xoay **không tốn lượt nào** (kể cả lượt đã mua). Khối chỉ vừa khi xoay vẫn tính là còn nước.
- Bài 7 kẹt dùng `event = "retry"` với `lesson = 7`: client hiện "Board cleared, keep going!" cho trường hợp này.
- 100 EXP thưởng là EXP cấp độ, không cộng vào bảng EXP tuần.
- Điểm từ bài 1–6 được giữ, nên vào bài 7 đã có sẵn một phần (chơi đúng ngay thì khoảng 500–600); làm lại bài nhiều lần có thể vào bài 7 đã hơn 1000, khi đó nước đầu tiên của bài 7 là xong.
- Tutorial không còn game over, nên bước 5 `GameOver` của onboarding giờ chỉ đến từ ván thường: tỉ lệ bước 4→5 sau bản này không so trực tiếp được với trước.

### Test

- `lune run tests/run.luau`: **468 pass, 0 fail** (trước M30: 442). Thêm `tests/TutorialLessons.spec.luau` (bài hợp lệ, giải được, `goalMet`, `resetBoard`) và `tests/TutorialRuns.spec.luau` (qua bài, làm lại, bài 7 kẹt, hoàn tất, best, quà một lần, analytics). Test cũ chỉ sửa một dòng: `PlayerData.spec` liệt kê toàn bộ template nên phải thêm `tutorialRewarded`.
- `stylua --check` các file của M30: sạch. `selene src`: 0 lỗi, 2 cảnh báo có sẵn ở `MenuView.luau`.
- Chưa kiểm được: `GameService` (cần Roblox; mới chỉ biên dịch được), kiểm kiểu `--!strict` (repo không có luau-lsp).

### Còn lại cho M31

- (Đã xử lý ở M31.) **Chưa publish M30 một mình** (suy ra từ code client, chưa chạy thử): client hiện tại bỏ qua tham số `tutorial` và không cho xoay trong tutorial, nên không qua được bài 5; khi bài đổi đúng lúc hết khay (ví dụ bài 4→5) nó nhận khay mới nhưng vẫn vẽ bảng cũ cho tới nước kế; nút Skip đã ẩn từ nước đầu, chỉ thoát được qua Pause (Restart vào ván thường, Menu rồi Play chơi lại từ bài 1, lúc đó mới có Skip). Người mới không Skip thì `tutorialDone` vẫn `false`, nên Co-op và Ranked vẫn khóa.
- `GameController`: nhận `tutorial` trong `MoveResult`, gọi `resetBoard(board, set, Tutorial.canRotate(lesson))` (không dùng `receiveSet` cho nước đó), đọc `state.tutorial` khi `GameState`, khóa khay khi `done`; cho phép xoay trong tutorial từ bài 5 (hiện chỉ `runMode == "normal"`).
- Lúc client đặt nước cuối của khay ở bài 1–6, phiên của client ở trạng thái "chờ bộ mới": nạp bài mới như trên là đủ.
- `TutorialController`/`TutorialView`: thẻ chữ theo `copyKey` và thiết bị, gợi ý theo `hint` (`turns` = số lần xoay trước khi đặt), thanh "Score x / 1000" ở bài 7, "Try again!", panel "Tutorial complete!" (+EXP lấy từ `RunRewards`), Skip hiện suốt tutorial.
- Thử trong Studio qua MCP (chuột, bàn phím, tay cầm), gồm cả phần `GameService` ở trên.
- Cần cân nhắc: `runId` đếm lại ở mỗi server, nên hai server khác nhau có thể trùng session của funnel `TutorialSolo` cho cùng một người (các funnel cũ cũng vậy). Muốn chắc thì ghép thêm `game.JobId`.

## Kết quả M31

Làm ngày 2026-12-01. Client của tutorial solo; đã chạy thử trong Studio qua MCP (Rojo sync).

### Đã làm

- `client/Util/TutorialSync.luau` (thuần, test bằng Lune): nạp bài mới vào phiên của client (`resetBoard`), đoán nước nào server sẽ trả `tutorial` (`expectsStep`), gợi ý nước nên đi, chữ trên thẻ theo bài và thiết bị.
- `GameController`: nhận `tutorial` trong `MoveResult` và `GameState`; khóa khay từ nước được đoán là đổi bài cho tới khi bảng mới hiện (để người chơi không đặt thêm khối lên bảng client chưa có); chờ `LessonSwap` = 1,1 giây rồi mới thay bảng; cho xoay từ bài 5; không bao giờ mở Game Over; điểm tutorial không vào "Best" trên màn hình.
- Thẻ tutorial đứng chỗ thanh điểm, nằm cạnh nút Pause (Pause vẫn bấm được), Skip bên phải. Thẻ hẹp (điện thoại cầm ngang nhỏ) thì thẻ lấy hết thanh, Skip xuống dưới nút Pause.
- Gợi ý: bàn tay + mũi tên + ô đích cho bài 1–5 (bài 4 chỉ nước đầu); bài 5 chỉ nút xoay trước rồi mới chỉ chỗ đặt; lựa chọn bàn phím/tay cầm nhảy theo khối được chỉ. Bài 4 hiện "Combo x1 of x3" trên thẻ, bài 7 hiện "Score x / 1,000" và thanh tiến độ. Lời khen sau mỗi bài, "Try again!", "Board cleared / Keep going!".
- Panel "Tutorial complete!" dùng lại panel Game Over (điểm, +100 EXP và thanh EXP, **Play** / **Menu**). Đã nhận quà rồi thì không hiện dòng EXP.
- Pause trong tutorial: nút "Play again" thành **Skip tutorial**.

### Khác plan

- Panel hoàn tất nằm ở `Hud` (`showTutorialComplete`), không ở `TutorialView`.
- Bảng mới "bật vào" (phóng to nhẹ), không trượt.
- Combo ở bài 4 hiện bằng chữ trên thẻ, không nhấp nháy thanh combo (thanh điểm đang bị thẻ che).

### Test

- `lune run tests/run.luau`: **474 pass, 0 fail** (trước M31: 468). Thêm `tests/TutorialSync.spec.luau`: client giả và `GameRuns` thật đi hết 7 bài, từng nước bảng/khay/điểm/combo giống hệt, `expectsStep` đúng với mọi nước server trả `tutorial`. Không sửa test cũ.
- `stylua --check` các file đã sửa: sạch. `selene src`: 0 lỗi, 2 cảnh báo có sẵn ở `MenuView.luau`.
- Studio, màn máy tính: "How to play" → đi hết 7 bài đến panel hoàn tất (chuột kéo thả ở bài 1 và 5, bàn phím ở bài 2, 3, 5, 6, nút 🔄 bằng chuột; bài 4 và 7 một phần qua lệnh debug); làm sai bài 6 thì "Try again!"; Play vào ván thường (lượt xoay đã mua còn nguyên); Menu giữa chừng rồi mở lại; Skip. Server: best 666 và số ván 98 không đổi, EXP 3 → 103, funnel `TutorialSolo` đủ 8 bước, `RunScore` kết thúc `completed`.
- Device Simulator: iPhone 6 Plus dọc (bài 1, 5, 7) và Galaxy A06 ngang (bài 1, 7). A06 làm lộ thẻ cắt chữ, đã sửa và chụp lại.

### Chưa kiểm được

- **Tay cầm:** phím giả lập của MCP không tới được game, chưa thử.
- Cảm ứng thật trên điện thoại (mới xem bố cục).
- Người chơi mới (`tutorialDone = false`) bấm Play: chưa thử, vì không reset dữ liệu Dev.
- Bài 7 kẹt đến mức phải dọn giữa bảng, và resync giữa tutorial: mới có test Lune.
- Kiểm kiểu `--!strict`.

### Ghi nhận

- Bài 7 cho xoay tự do nên có lúc không khối nào vừa như đang nằm mà ván vẫn chưa kẹt: người chơi phải tự nhận ra cần xoay (không có gợi ý).
- Màn dọc: nút xoay đè lên dòng chữ dưới khay (có từ trước, ván thường cũng vậy).
- Dữ liệu `PlayerData_Dev` của tài khoản thử được +100 EXP và `tutorialRewarded = true`; muốn thử lại quà thì dùng lệnh `resetdata`.
- Chưa publish. M30 + M31 publish cùng nhau được sau khi thử tay cầm / điện thoại thật.

### Chỉnh giao diện sau khi xem thử (2026-12-01)

Thay cho mô tả "thẻ đứng chỗ thanh điểm" ở trên. Nguyên tắc: người chơi thấy hướng dẫn trước, rồi thấy khối cần thao tác; nút chức năng không đứng chung cụm với hướng dẫn.

- **Bong bóng thoại** nhỏ, bo tròn, viền nâu, ngay phía trên khay (màn dọc: giữa bảng và khay), đuôi chỉ vào khối đang được gợi ý. Có linh vật khi đủ rộng. Pop nhẹ mỗi khi đổi lời.
- **Skip** ở góc trên bên phải màn chơi, ngang hàng với nút Pause. Thanh điểm chỉ còn nút Pause (không còn khung).
- `Gui` thêm biến thể `"tutorial"` với `bubbleArea`; ván thường và PVP giữ nguyên bố cục.
- **Dòng chữ xám trên điện thoại:** nguyên nhân là chỉ cần một sự kiện bàn phím (bàn phím máy tính lọt vào Device Simulator) thì Roblox coi là đang dùng bàn phím. Giờ màn cảm ứng có cạnh ngắn dưới 600 px không bao giờ hiện chữ kiểu bàn phím (`GamepadController.textMode`). Dòng "Rotate: …" của ván thường vẫn giữ; trong tutorial bỏ dòng dưới khay.
- Đã xem trong Studio: PC, iPhone 16 Pro ngang và dọc (bài 1, 5, 7), Galaxy A06 ngang (bài 5); Skip rồi về bố cục thường. Chưa xem lại panel "Tutorial complete" và màn PVP sau khi đổi bố cục.
- Trên Galaxy A06 ngang ô khay trong tutorial là 47 px (ván thường 58 px).
- Nút "?" trên menu đổi thành nút chữ **Tutorial** (cùng cỡ với "Support us"); những chỗ doc này ghi "How to play" là nút đó. Đã xem trên PC, iPhone 16 Pro dọc và Galaxy A06 ngang.
- Sau panel "Tutorial complete", thanh điểm chỉ cao 44 px nên Best và Combo xếp chồng bị tràn. Thanh thấp như vậy giờ xếp hai ô **theo hàng ngang** và không vẽ khung; thanh vừa thấp vừa hẹp (điện thoại ngang) chỉ hiện Best. Ván thường không đổi.
- Popup "Combo xN!" / "Board clear!" trong tutorial hiện **cạnh nút Pause** (chỗ trống của thanh điểm) thay vì góc trên phải của bảng. Ván thường giữ nguyên vì cạnh Pause là điểm số. Đã xem trên PC, iPhone 16 Pro dọc và Galaxy A06 ngang.

### Popup combo phía trên khu vực chơi (2026-12-01)

Thay cho "popup cạnh nút Pause" ở trên. Bong bóng hướng dẫn của tutorial giữ nguyên chỗ cũ (ngay trên khay).

- Chỉ popup "Combo xN!" / "Board clear!" chuyển lên trên bàn, ở cả tutorial và ván thường (Co-op, PVP dùng chung `Hud` nên cũng vậy).
- `Gui.cheerLayer`: ScreenGui phủ dải trống của thanh trên cùng Roblox (`ScreenInsets.TopbarSafeInsets`), nên bàn chơi không phải thu nhỏ.
- Đã xem: PC (tutorial bài 1 và 4, panel hoàn tất, combo ván thường) và iPhone 16 Pro dọc (bài 4). Chưa xem: Co-op, PVP, màn ngang điện thoại sau lần này, điện thoại thật có tai thỏ.

## Kết quả M32

Làm ngày 2026-12-01. Server và client của tutorial Co-op; đã chạy thử trong Studio (Rojo sync, một client).

### Đã làm

- `Shared/CoopTutorial.luau` (thuần): 5 bài, `outcome` (qua bài, làm lại, xong), `mayMove`, `botMove`, nguồn khối của run tutorial. Người chơi ngồi chỗ 1 (ô 1–2), **Blocky** chỗ 2 (ô 3–4). Số ở `Config.COOP_TUTORIAL` (`TARGET_SCORE = 600`, nhịp Blocky ở bài 5, mercy ô nhỏ x4) và `Config.COOP.TUTORIAL_REWARD_EXP = 50`.

| # | Khay (bạn / Blocky) | Mục tiêu | Blocky |
|---|---|---|---|
| 1 | `O2, I3_H` / `I2_V, L3_1` | Đặt 2 khối của mình | Đứng yên; bấm vào khối của Blocky thì bong bóng báo "That one is Blocky's" |
| 2 | (bảng và khay của bài 1) | Bộ mới được chia | Đặt 2 khối của nó |
| 3 | `I2_H, O2` / `I3_H, Dot` | Bạn xóa hàng | Dựng hàng trước; bạn phải chờ. Bỏ lỡ thì làm lại bài |
| 4 | `O2, I3_V` / `I2_H, Dot` | Đặt một khối | Chờ rồi xóa hàng giữa; trước đó khối của bạn không vừa mà chưa thua |
| 5 | `T4_1, O2` / `I3_H, L3_1`, rồi ngẫu nhiên | Đội đạt 600 điểm | Để bạn đi trước, mỗi lượt đáp một khối; cả đội kẹt thì dọn giữa bảng |

- Server: `CoopRuns` có run tutorial (`startTutorial`, `partnerMove`, trường `step` khi đổi bài); `CoopService.startTutorial` lập phòng với Blocky bằng `RoomService.form` (không có lời mời nên **không vào funnel `CoopInvite`**). Không EXP theo điểm, không `coopBest`, không `coopGamesPlayed`, không bảng Co-op, không `CoopConflict`. Không bán gì trong tutorial (`summaryOf` trả `nil`).
- Hoàn tất lần đầu: +50 EXP (cờ `coopTutorialRewarded`), gửi `CoopRewards` và `Profile`.
- Giao thức: `CoopTutorialStart`, `CoopTutorialSkip(playing)`; `CoopState` của run tutorial có `tutorial`; sự kiện mới `CoopEvent("lesson", state)` đi chung remote với nước đặt nên luôn tới sau nước đó. Mỗi lần đổi bài run có **`runId` mới**, nên nước đặt theo bảng cũ bị bỏ.
- Client: popup "New to Co-op?" (Play tutorial / Skip / Don't ask again) khi bấm Co-op hoặc nhận lời mời Co-op; nút **How Co-op works** trên màn Co-op; `CoopTutorialController` dùng lại `TutorialView` (bong bóng ngay trên khay, Skip góc trên phải, bàn tay và ô đích), `CoopTutorialSync` (thuần) giữ chữ và gợi ý; panel "Tutorial complete!" có điểm đội, +EXP, ba luật còn lại, **Play Co-op** (về màn Co-op) / **Menu**.
- Analytics: funnel mới `TutorialCoop` (`Lesson1`…`Lesson5`, `Completed`), sự kiện `CoopTutorialSkipped` (bài đang ở, hoặc `Popup`).
- Debug (Studio): server `coopflags [userId] <coopGames> <"00".."11">`; client `cooptutorial …`.

### Tự quyết và khác plan

- **Không có migration.** "Đã chơi ≥ 1 ván Co-op coi như đã xong" là luật đọc: `PlayerData.coopTutorialDone(data)` = cờ `coopTutorialDone` hoặc `coopGamesPlayed > 0`. Version vẫn 3.
- Tutorial **không có xoay** (không tốn lượt, không mua được); chỉ nói bằng chữ ở panel cuối.
- **Skip trong tutorial tính là xong** (như solo) và mở màn Co-op. Nút "Leave tutorial" trong Pause về menu và không tính.
- Tutorial cần xong tutorial solo trước (như mọi thứ của Co-op).
- Đóng popup bằng Escape / Backspace / B là không chọn gì; popup của lời mời thì tính là từ chối lời mời.
- Tick "Don't ask again" rồi bấm Play tutorial không bị log là skip.
- Funnel `TutorialCoop` plan không nhắc; thêm cho giống `TutorialSolo`.

### Test

- `lune run tests/run.luau`: **496 pass, 0 fail** (trước M32: 474). Thêm `tests/CoopTutorial.spec.luau` (19) và `tests/CoopTutorialSync.spec.luau` (3): bài hợp lệ, bài 4 thật sự kẹt rồi gỡ được, qua bài / làm lại / hoàn tất, 40 ván chơi tới mốc, bản của client giống server qua mọi bài, dữ liệu và analytics. Test cũ chỉ sửa `PlayerData.spec` (liệt kê template nên thêm hai trường).
- `stylua --check` các file của M32: sạch. `selene src`: 0 lỗi, 2 cảnh báo có sẵn ở `MenuView.luau`.
- Studio, màn máy tính: popup từ nút Co-op → đi hết 5 bài (chuột kéo thả thật ở bài 1; bài 3, 4, 5 đặt qua lệnh debug) → panel hoàn tất → Play Co-op; How Co-op works → Pause → Skip; popup từ lời mời giữa ván solo; bàn phím ở bài 1; Skip / Don't ask again / Backspace trên popup. Server: `coopBest`, `coopGamesPlayed` không đổi, chỉ có funnel `TutorialCoop`, không thấy cảnh báo resync.
- Device Simulator: iPhone 16 Pro dọc (popup, bài 1, 3, 4, 5, panel) và Galaxy A06 ngang (popup, bài 1, 5, panel). A06 làm lộ tên "Blocky" bị cắt, đã sửa.
- Chạy lại sau khi sửa phần dùng chung: tutorial solo (bài 1–2), chuyển thẳng từ tutorial solo sang tutorial Co-op, ván thường, vài nước của một ván Co-op với `coopbot`.

### Chưa kiểm được

- **Lời mời thật từ người thứ hai** (popup trong Studio chỉ nhận lời mời giả): Skip thì vào phòng, Play tutorial thì người mời thấy "declined", lời mời hết hạn khi popup đang mở.
- Tay cầm; cảm ứng thật trên điện thoại.
- Nhìn bằng mắt: "Try again!" ở bài 3 (mới có test Lune), "Board cleared" ở bài 5.
- Resync giữa tutorial; người chơi mới hoàn toàn.
- Funnel và sự kiện mới trên bảng điều khiển; kiểm kiểu `--!strict`.
- Chưa publish.

### Ghi nhận

- Bài 5 kẹt khá thường với người chơi máy: bot chỉ nhắm xóa hàng bị dọn bảng khoảng 0,7 lần mỗi ván (gần nửa số ván có ít nhất một lần), mỗi ván khoảng 40 nước. Tăng mercy lên không đổi đáng kể nên giữ x4. Cần xem người thật.
- **Lỗi có sẵn, chưa sửa:** Pause của ván Co-op thường hiện "Play again" và "Menu" thay vì chỉ "Leave run" kèm dòng "The board keeps going…": `GameController.attachSource` gọi `setMatchPause(false)` sau `setPartner` (từ phần PVP). Tutorial Co-op tự ghi đè nên không bị.
- Một lần thấy cảnh báo "Maximum event re-entrancy depth exceeded … Hud" quanh panel hoàn tất trên iPhone dọc; chạy lại hai lần không thấy nữa.
- Galaxy A06 ngang: ô khay trong tutorial 47 px nên hai khối của Blocky rất nhỏ.
- Dữ liệu `PlayerData_Dev` của tài khoản thử được thêm EXP từ các lần thử, `coopTutorialDone` và `coopTutorialRewarded` đang là `true`; muốn thử lại popup và quà thì dùng `coopflags`.

### Test thủ công

Sau khi publish, hai tài khoản thật (một tài khoản chưa chơi Co-op): mời, người được mời thấy popup có dòng "Playing the tutorial declines …"; thử Skip (vào phòng) và Play tutorial (người mời thấy bị từ chối); để lời mời hết hạn khi popup đang mở; đi hết tutorial bằng cảm ứng và bằng tay cầm; thoát game giữa tutorial rồi vào lại; sau tutorial mở một ván Co-op thật.
