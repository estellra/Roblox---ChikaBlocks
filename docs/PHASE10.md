# Giai đoạn 10: ARG "A Game to Remember"

> Plan lập ngày 2026-12-11, dựa trên lore và tiến trình đã chốt ở [ARG_LORE.md](ARG_LORE.md). Gồm 6 mốc M41–M46. Điều kiện kích hoạt cụ thể của từng easter egg sẽ chốt trong một phiên riêng; plan này để sẵn chỗ cho chúng trong `ArgConfig` (chỉ có trên server) (xem [Điều kiện kích hoạt](#điều-kiện-kích-hoạt)). Mọi câu hỏi mở đã chốt ngày 2026-12-11 (xem [Câu hỏi mở](#câu-hỏi-mở)).

## Bối cảnh

Những gì đã có và ARG dùng lại được:

- **Server biết từng lần xoay khối.** `RotatePiece` gửi mỗi lần xoay lên server; `GameSession.unlocked` đánh dấu khối đã mở khóa (xoay tự do đến khi đặt). Đếm số lần xoay một khối trên server là đủ cho Rotate Secret.
- **Server biết âm lượng.** `SetVolume` lưu thanh Music vào profile (bước 0,1), nên server thấy lúc người chơi kéo về 0.
- **Server biết từng hàng bị xóa.** Kết quả mỗi nước đi có `clearedRows` / `clearedCols`, nên server tự biết một ván có xóa hàng nào không (Pacifist).
- **Redeem code** đã có trường `egg` và danh sách code chỉ nằm trên server (`RedeemCatalog`). Code ARG cần một nhánh riêng vì code thường chỉ nhận được một lần.
- **Bot PVP chạy trên server** (`PvpService`: `newBot`, `playBot`, `botMove`); trận luyện tập không tính rank. The Missing Player là một biến thể của bot này.
- **Co-op có đồng hồ AFK** (`CoopRuns`, `AFK_SECONDS = 45`) và server xếp mọi nước đi theo một thứ tự (`seq`).
- **Badge:** `RewardService.awardBadge(player, data, key, badgeId)` đã kiểm `UserHasBadgeAsync`, gọi `AwardBadgeAsync` trong `pcall` và ghi `badgesAwarded`.
- **Cosmetic:** `Cosmetics.ITEMS` với `source` là `"free" | "level" | "product"`, mặc trong Wardrobe qua `EquipCosmetic`.
- **Menu:** `MenuView` có mascot (`MascotHappy` / `MascotSad`) và các khối bay (`addFloaters`, tween trả về để tạm dừng).
- **Âm thanh:** `Audio.setMusic`, `Audio.play`, hai `SoundGroup` (PHASE8). Asset để `""` cho tới khi có.
- **Debug bridge:** `DebugController` / `DebugService` cho lệnh thử trong Studio.

## Quyết định

1. **Tiến trình ARG nằm trong profile**, cạnh các trường khác của `PlayerData`, lưu qua ProfileStore. Profile cũ chưa có thì lấy mặc định (Reconcile), không cần migration. `Erasure` xóa cả profile nên không phải sửa.
2. **Luật ARG là module Luau thuần chỉ nằm trên server** (`src/server/Arg.luau`, cùng chỗ với `RedeemCatalog`), test bằng Lune. Như các module server khác, nó nhận module shared qua tham số.
3. **Server quyết định tiến trình.** Mọi easter egg dù phát hiện ở đâu cũng đi qua `ArgService.discover`. Hàm này kiểm egg có tồn tại không, người chơi đã tới chương của egg chưa, và egg đã được tìm chưa. Sau đó nó ghi profile, trao badge và gửi trạng thái mới cho client.
4. **Egg nào server tự thấy được thì server tự phát hiện:**
   - Rotate Secret, Silence Secret, Giftcode và `RIVER`
   - The Missing Player, The Third Player
   - Pacifist
5. **Egg chỉ client thấy được thì client báo lên** qua remote `ArgReport(eggId)`. Mỗi báo cáo đều có giới hạn tần suất và được server kiểm tra xem có hợp lý không (bảng ở mục [Egg do client báo](#egg-do-client-báo)). Các egg này vẫn có badge (đã chốt).
6. **Hiệu ứng của Echo không bao giờ đổi board thật**: bóng mờ trong Co-op, khối lạ trong khay, khối mờ, pattern thoáng qua đều chỉ vẽ ở client.
7. **Không có gì trong Ranked.** Ván Pacifist ở Lobby và Block Rain không tính điểm, EXP, `gamesPlayed` hay bảng xếp hạng.
8. **Thoại tiếng Anh**, không dùng bản địa hóa. Thoại và ghi chú của ARG nằm trong module server (xem quyết định 13), không viết trong code client.
9. **Asset để placeholder**, giống PHASE8. Id rỗng thì bỏ qua im lặng. Danh sách và quy cách ở mục [Asset](#asset).
10. **Badge id để `0`** cho tới khi bạn tạo badge trên Creator Hub. Badge id `0` thì không trao, chỉ ghi log trong Studio.
11. **Hình nền đổi trong Wardrobe:** slot mới `Wallpaper` gồm hình nền thường và bức tranh (đã chốt).
12. **Mình sửa `PvpService`** để làm bot `■■■`, giữ thay đổi hẹp và ghi lại ở "Kết quả M45" như M39 (đã chốt).
13. **Nội dung ARG chỉ nằm trên server; client chỉ nhận phần đã mở khóa** (đã chốt). Code client đọc được bằng cách decompile, và remote đọc được bằng "remote spy". Vì vậy:
    - Luật, danh sách egg, điều kiện, thoại, ghi chú, câu trả lời code, The Promise và bức tranh đều ở server (`Arg.luau`, `ArgContent.luau`, `ArgPatterns.luau`, `ArgConfig.luau` trong `src/server`).
    - `ArgState` chỉ gửi những gì chương hiện tại cần: các egg client đang chạy (kèm ngưỡng của chúng), các ghi chú đã mở, Lobby đã mở chưa, đã qua ending chưa.
    - Thoại, ô của pattern và câu gợi ý đi kèm `ArgEvent` đúng lúc chúng được dùng. Ví dụ: câu Rotate Secret gửi khi server phát hiện; ô The Forgotten gửi kèm sự kiện Board Remembers; ngôi nhà, bức tranh và câu gợi ý gửi khi Block Rain bắt đầu; hội thoại ending gửi sau khi server nhận `ending`.
    - Client chỉ chứa **cơ chế** (Lobby, mưa khối, dòng chữ của Echo...), không chứa nội dung. Ai đào code thấy được là có những cơ chế này, nhưng không đọc trước được câu chuyện.
    - Giấu nội dung không thay được việc server kiểm tra: tên egg vẫn lộ qua remote spy khi có người chơi thật kích hoạt. Phần [Egg do client báo](#egg-do-client-báo) vẫn giữ nguyên.

## Kiến trúc

### Dữ liệu

Trong `PlayerData`:

```luau
arg = {
	chapter = 1,              -- chương đang ở, 1..5; 6 sau ending
	found = {},               -- egg id -> os.time() lúc tìm thấy
	rotateStage = 1,          -- câu thoại Rotate Secret đang dùng (1..3), xem ARG_LORE 4.1
	chapterAt = 0,            -- os.time() lúc vào chương hiện tại (điều kiện waitAfterChapter)
	runsInChapter = 0,        -- số ván đã chơi từ lúc vào chương (điều kiện runs)
	tries = {},               -- egg id -> số lần thử chưa trúng (điều kiện chance + pityAfter)
}
```

`chapter` tăng khi tìm thấy chìa khóa của chương hiện tại. `found` giữ cả egg bổ trợ, nên badge và "đã tìm hết" đều đọc từ đây. The Third Player là ngoại lệ duy nhất: egg này được ghi cho người chơi dù họ chưa tới Chapter 02 (ARG_LORE 4.5).

### Module

| File | Mới? | Vai trò |
|---|---|---|
| `src/server/Arg.luau` | Mới | Danh sách egg (id, chương, có phải chìa khóa không, ai phát hiện), `canDiscover`, `discover` (trả về chương mới), các loại điều kiện, `stateFor(chapter)` (phần gửi cho client), egg nào còn hoạt động sau ending |
| `src/server/ArgContent.luau` | Mới | Toàn bộ chữ: 20 ghi chú (chương xuất hiện), câu Rotate Secret theo giai đoạn, câu của `■■■`, câu trả lời code theo chương, câu gợi ý Block Rain, hội thoại ending |
| `src/server/ArgPatterns.luau` | Mới | Ô của The Promise và The Forgotten, bức tranh cuối (ô → màu), `isPromiseComplete(board)` |
| `src/server/ArgConfig.luau` | Mới | Badge id từng egg, các ngưỡng và điều kiện (mục [Điều kiện kích hoạt](#điều-kiện-kích-hoạt)) |
| `src/server/PlayerData.luau` | Sửa | Trường `arg`, `PlayerData.argDiscover` |
| `src/server/Services/ArgService.luau` | Mới | `discover(player, eggId)`; remote `ArgReport`; gửi `ArgState`; trao badge qua `RewardService.awardBadge`; analytics; các hook bên dưới |
| `src/server/Services/GameService.luau` | Sửa | Đếm lần xoay một khối chưa đặt → Rotate Secret. Tung xác suất khối lạ (Wrong Piece) khi chia bộ và pattern thoáng qua (Board Remembers) khi reset, gửi kèm cho client. Nhớ lúc của nước đi cuối để kiểm Forgotten Move. Mode `"memory"` cho ván Pacifist ở Lobby: không revive, không điểm, không EXP; game over mà chưa xóa hàng nào → Pacifist |
| `src/server/Services/SettingsService.luau` | Sửa | Music về 0 → Silence Secret |
| `src/server/Services/RedeemService.luau` | Sửa | Trước khi tra catalog: nếu là code ARG thì trả câu của Echo theo chương (`RedeemResult` với `egg`), không phát thưởng, không ghi `redeemed` |
| `src/server/Services/PvpService.luau` | Sửa (hẹp) | Bot `■■■`: đi theo kịch bản The Forgotten, không gửi garbage, chia cho người chơi `I4_H`, kết thúc riêng "You remembered." (xem M45) |
| `src/server/Services/CoopService.luau`, `src/server/CoopRuns.luau` | Sửa | Đếm 30 giây không ai đi, gửi kịch bản bóng mờ cho hai client, tạm dừng đồng hồ AFK, ghi The Third Player cho cả hai người |
| `src/shared/Cosmetics.luau` | Sửa | `source = "secret"` (không mua được, chỉ server cấp; Wardrobe chỉ hiện khi đã sở hữu); skin `memory`; slot mới `Wallpaper` với `sky` (mặc định) và `promise`. Tên item cố ý không gợi gì về cốt truyện |
| `src/shared/Net.luau` | Sửa | `ArgReport(eggId)`, `ArgClock(offsetMinutes)` (client → server); `ArgState(state)`, `ArgEvent(name, data)` (server → client) |
| `src/client/Controllers/ArgController.luau` | Mới | Nhận `ArgState` và `ArgEvent` (kèm chữ và ô cần vẽ); chạy phần hiển thị của các egg ở client: đồng hồ đứng yên (Forgotten Move), vẽ pattern thoáng qua và khối lạ khi server báo, trạng thái im lặng và cửa vào Lobby trên menu, thay đổi menu sau ending |
| `src/client/Views/EchoLine.luau` | Mới | Một dòng chữ của Echo trên board hoặc màn hình (mờ dần vào, đứng, mờ dần ra), làm tối nhẹ nền. Dùng chung cho mọi egg |
| `src/client/Views/LiminalView.luau` | Mới | Bản sao phai màu của menu, tiếng gió, các mẩu giấy theo chương, mẩu giấy mới sáng lên; nút bắt đầu ván Pacifist ở Chapter 05 |
| `src/client/Views/BlockRainView.luau`, `src/client/Controllers/BlockRainController.luau` | Mới | Ván cuối: mưa khối, làm chậm thời gian, con trỏ ảo, kiểm ngôi nhà xong, vẽ bức tranh. Ngôi nhà, bức tranh, câu gợi ý và hội thoại đều nhận từ server |
| `src/client/Views/MenuView.luau` | Sửa | Mascot nhìn nghiêng, đứng yên các khối bay trừ một khối có thể bấm, hình nền `promise`, ngôi nhà nhỏ và cặp khối hồng–xanh sau ending |
| `src/client/Views/TrayView.luau`, `BoardView.luau` | Sửa | Chỗ vẽ đè cho khối lạ, khối mờ và pattern thoáng qua |
| `src/client/Views/Theme.luau` | Sửa | Chỉ những asset không spoil (tiếng gió, tiếng gõ, mẩu giấy trống, con trỏ), màu phai của Lobby. Asset có tính spoil và màu bức tranh do server gửi (mục [Bảo mật](#bảo-mật), điểm 1) |
| `src/server/Services/DebugService.luau`, `DebugController.luau` | Sửa | Lệnh `arg state`, `arg chapter <n>`, `arg find <egg>`, `arg reset`, `arg ending` để thử trong Studio |

### Easter egg → nơi phát hiện

| Egg | Chương | Phát hiện | Ghi chú |
|---|---|---|---|
| Rotate Secret | 1 (chìa khóa) | Server (`GameService`) | Câu thoại theo `rotateStage` |
| Silence Secret | 1 | Server (`SettingsService`) | Hiệu ứng ở client |
| The Forgotten Move | 1 | Client báo, server kiểm | Chỉ solo |
| Liminal Lobby (lần đầu vào) | sau 1 | Client báo, server kiểm | Cửa vào chỉ có khi `chapter ≥ 2` |
| The Missing Player | 2 (chìa khóa) | Server (`PvpService`) | |
| Giftcode (code đầu tiên) | 2 | Server (`RedeemService`) | |
| The Wrong Piece | 2 | Server quyết định, client vẽ | Chỉ solo |
| The Third Player | 2 | Server (`CoopService`) | Một người đủ điều kiện là đủ |
| Bức vẽ ngôi nhà | 3 (chìa khóa) | Client báo, server kiểm | Mẩu giấy #11 trong Lobby |
| The Board Remembers | 3 | Server quyết định, client vẽ | |
| Code `RIVER` | 4 (chìa khóa) | Server (`RedeemService`) | |
| Pacifist | 5 (chìa khóa) | Server (`GameService`, mode `"memory"`) | |
| Ending | 5 | Client báo, server kiểm | Server chỉ nhận khi đã có Pacifist |

Bốn trong năm chìa khóa do server phát hiện (Rotate Secret, The Missing Player, `RIVER`, Pacifist). Vì vậy dù client báo gian, không ai đi tắt qua thứ tự chương được.

### Egg do client báo

Exploiter chạy được Luau tùy ý trên máy họ, nên họ gọi được `ArgReport("...")` bất cứ lúc nào mà không cần làm gì trong game. Họ không đổi được profile, chương hay egg của người khác: mọi thứ vẫn đi qua `ArgService.discover`. Để giảm thiệt hại, server tự quyết những egg có yếu tố ngẫu nhiên và kiểm tra các báo cáo còn lại:

| Egg | Cheat nếu server tin hết | Server làm gì |
|---|---|---|
| The Wrong Piece | Báo "đã thấy khối lạ" mà không cần chờ | **Server tung xác suất** khi chia bộ khối và gửi kèm "khối lạ ở ô X" cho client. Server chỉ ghi egg khi chính nó đã gửi khối lạ |
| The Board Remembers | Như trên | **Server tung xác suất** khi reset board và gửi sự kiện cho client vẽ |
| The Forgotten Move | Báo ngay, không cần đứng yên | Server biết lúc của nước đi cuối trong ván solo; chỉ nhận khi đã qua đủ số giây đứng yên |
| Liminal Lobby (lần đầu vào) | Vào Lobby không qua cửa | Chỉ nhận khi `chapter ≥ 2` và profile đang có Music = 0 |
| Bức vẽ ngôi nhà (chìa khóa Ch3) | Lấy chìa khóa Ch3 mà không đọc ghi chú | Chỉ nhận khi ở Chapter 03 và đã vào Lobby trong phiên chơi này |
| Ending | Bỏ qua Block Rain | Chỉ nhận khi đã có Pacifist, và ít nhất N giây sau Pacifist (thời gian tối thiểu để xếp xong) |

Sau những kiểm tra này, cheat chỉ còn là làm nhanh hơn hai việc: đọc ghi chú #11 và chơi Block Rain. Cả hai vẫn cần các chương trước được làm thật. Thiệt hại nằm gọn trong badge và skin của chính người cheat, không ảnh hưởng ai khác.

Thoại, ghi chú và kịch bản không nằm trong code client (quyết định 13), nên decompile không đọc trước được câu chuyện.

### Bảo mật

Rà theo checklist của skill `roblox-security` (2026-12-11). Ngoài chuyện client báo gian egg (mục trên) và lộ nội dung (quyết định 13), còn 8 điểm phải làm:

| # | Lỗ hổng nếu không chặn | Cách chặn | Mốc |
|---|---|---|---|
| 1 | Asset id của chương sau nằm sẵn trong `Theme` ở client (ví dụ ảnh bức vẽ ngôi nhà): đào code là lấy được id rồi mở ảnh xem trước | Id của asset có tính spoil nằm trong `ArgContent` và được server gửi kèm nội dung, không đặt trong `Theme`. Upload dưới Group hoặc tài khoản có inventory ẩn | M41, M43, M46 |
| 2 | Spam `ArgReport` làm server ghi profile và gọi API badge liên tục (API badge có giới hạn) | Giới hạn tần suất `ArgReport` theo người chơi. Egg không tồn tại, chưa tới chương hay đã tìm thì bỏ qua **trước** mọi lệnh gọi API. `AwardBadgeAsync` chỉ gọi một lần cho mỗi egg của mỗi người. Dọn trạng thái theo người chơi khi họ rời server | M41 |
| 3 | Tham số lạ trong `ArgReport` (chuỗi dài, sai UTF-8, bảng, NaN) bị dùng làm key và lưu vào profile | Kiểm `typeof` là chuỗi và giới hạn độ dài; chỉ dùng để tra bảng egg của server; thứ được lưu là id của server, không bao giờ là chuỗi client gửi | M41 |
| 4 | Client gửi "bây giờ là 3h sáng" bất cứ lúc nào để mở egg theo khung giờ | Client chỉ gửi **múi giờ** (phút lệch so với UTC) qua `ArgClock(offsetMinutes)`: số nguyên hữu hạn, kẹp trong −720..+840, làm tròn 15 phút, giới hạn tần suất. Server tự tính giờ địa phương từ `os.time()`. Cheater chỉ còn chọn được múi giờ, việc người thường cũng làm được bằng cách đổi giờ máy | M41 |
| 5 | Dò code ARG của chương sau, vì code chưa mở trả lời khác code không tồn tại | Mọi code ARG chưa mở (không chỉ `RIVER`) trả về đúng `{ status = "invalid" }` như code không tồn tại và tính vào giới hạn nhập sai `misses` của Redeem | M44 |
| 6 | Tự bắt đầu trận với `■■■` qua remote chấp nhận lời mời | Server giữ lời mời đang chờ (id, người được mời, hạn). Chỉ nhận khi đúng người, đúng id, chưa hết hạn và người đó vẫn ở Chapter 02 trở lên | M45 |
| 7 | Gửi `StartGame("memory")` ở bất kỳ chương nào | `mode` chỉ nhận các giá trị đã liệt kê. Pacifist chỉ ghi khi đang ở Chapter 05. Ván `"memory"` không bao giờ hiện màn hồi sinh hay mời mua lượt xoay, để không ai trả Robux cho tính năng đã tắt | M46 |
| 8 | Thoại và ô pattern gửi nhầm cho người khác trong server | `ArgEvent` chỉ dùng `FireClient` cho đúng người. The Third Player chỉ gửi cho hai người trong phòng Co-op. Không có `FireAllClients` nào mang nội dung ARG | M41, M45 |

Không cần chặn:
- Spam xoay khối (Rotate Secret), kéo Music về 0 (Silence Secret), chờ đủ giây (Forgotten Move). Cheat những thứ này không nhanh hơn chơi thật.
- Ghép cặp với bạn để cùng nhận The Third Player.
- Câu của `■■■` và của Echo là chữ do server tạo, không phải chữ người chơi nhập, nên không cần lọc qua `TextService`.

## Luồng chính

### Phát hiện một egg

1. Server thấy egg (hook ở service), hoặc client gửi `ArgReport(eggId)`.
2. `ArgService.discover` gọi `Arg.discover(state, eggId)`. Egg không tồn tại, chưa tới chương, hay đã tìm thì bỏ qua không trả lời.
3. Ghi profile, trao badge của egg, gửi `ArgState`. Nếu egg là chìa khóa thì chương tăng; client mở thêm ghi chú trong Lobby và bật các egg của chương mới.
4. Analytics: `LogProgressionCompleteEvent` khi xong một chương; `LogCustomEvent("ArgEgg")` với id của egg (ít giá trị, không lộ user).

### Chapter 05

1. Lobby có nút bắt đầu ván mới → `StartGame("memory")`.
2. Server: không revive; điểm, EXP, best, `gamesPlayed` và bảng xếp hạng không đổi. Game over mà chưa xóa hàng nào → `discover("pacifist")`, gửi `ArgEvent("pacifist")`.
3. `ArgEvent("pacifist")` mang theo: câu "You didn't want to break them?", lời mời, ô của ngôi nhà, bức tranh và các câu gợi ý.
4. Client: không phát tiếng thua, tối màn, hiện câu, rồi lời mời "■■■ invited you to play one last game." Lời mời chỉ có nút chấp nhận; sau 10 giây tự vào.
5. Block Rain chạy hoàn toàn ở client (không có điểm, không có thua). Xếp xong → nhạc tắt, board đứng yên → `ArgReport("ending")`.
6. Server nhận `ending` chỉ khi đã có `pacifist` và đã qua thời gian tối thiểu: chương thành 6, trao badge ending, cấp skin `memory` và hình nền `promise`, rồi gửi `ArgEvent("ending")` kèm hội thoại. Một round-trip nằm gọn trong mấy giây board đứng yên.
7. Client: "Oh... that's how it looked.", giao diện tươi lại, board hóa thành tranh, phần hội thoại còn lại.

## Các mốc

| Mốc | Nội dung | Kiểm |
|---|---|---|
| **M41** Lõi ARG | `Arg.luau`, `ArgContent.luau`, `ArgPatterns.luau`, `ArgConfig.luau` (giá trị tạm), trường `arg` trong profile, `ArgService` (discover, `ArgReport`, `ArgState`, `ArgEvent`, badge, analytics), `EchoLine`, lệnh debug `arg` | Lune: `stateFor` của mỗi chương không chứa ghi chú, egg hay chữ của chương sau; không tìm egg của chương chưa tới; chìa khóa tăng chương, egg bổ trợ thì không; The Third Player được ghi ở chương 1; `ending` bị từ chối khi chưa có Pacifist; câu trả lời code theo chương; ghi chú theo chương; The Promise có 20 ô, không đủ hàng/cột, ghép được từ 5 khối; `isPromiseComplete`; `ArgReport` với tham số sai kiểu, chuỗi dài, id lạ, egg đã tìm thì bỏ qua và không gọi badge; `ArgClock` kẹp và làm tròn múi giờ, loại NaN và ±inf; khung giờ tính đúng qua nửa đêm. Studio: `arg find` đổi chương và `ArgState` tới client |
| **M42** Chapter 01 | Rotate Secret (server đếm lần xoay; nhạc tắt, tối nhẹ, câu theo `rotateStage`), Silence Secret (Music về 0: tiếng thì thầm, mascot buồn, khối bay đứng yên), The Forgotten Move (đứng yên lâu: khối mờ hiện ở vị trí các khối của The Promise, "Do you remember where I put it?") | Lune: đếm xoay theo từng khối, đặt khối thì đếm lại từ 0, không tính ở PVP và Co-op. Studio: lệnh debug kích hoạt từng egg; xem trên PC và Device Simulator |
| **M43** Liminal Lobby | Cửa vào (dòng chữ trong Settings, mascot nhìn nghiêng, một khối vẫn trôi và bấm được; chọn được bằng tay cầm), `LiminalView`, 20 ghi chú theo chương, mẩu giấy mới sáng lên, bức vẽ ngôi nhà (chìa khóa Ch3), Lobby tươi màu và ghi chú #34 sau ending | Studio: với `arg chapter 1..6` thấy đúng các ghi chú; cửa vào không có ở chương 1; vào và ra Lobby bằng chuột, cảm ứng, tay cầm |
| **M44** Giftcode ARG | Nhánh code ARG trong `RedeemService`: 10 code, câu theo chương, `RIVER` (chìa khóa Ch4), code đầu tiên ghi egg `giftcode`, câu khác sau ending | Lune: code ARG nhập lại được nhiều lần, không phát thưởng, không ghi `redeemed`, vẫn theo giới hạn tần suất của Redeem; mọi code ARG chưa mở (kể cả `RIVER` trước Ch4) trả về đúng như code không tồn tại và tính vào `misses` |
| **M45** Chapter 02–03 | The Missing Player (bot `■■■`), The Third Player (bóng mờ Co-op), The Wrong Piece, The Board Remembers | Lune: kịch bản bot dựng đúng The Forgotten; người chơi đặt `I4_H` đúng nền thì kết thúc, sai thì có câu của `■■■`, bộ sau lại có `I4_H`; trận không đổi rank. Co-op: bóng mờ không đổi board, điểm, `seq`; AFK dừng trong lúc Echo chơi; cả hai người được ghi egg, người thứ ba trong server không nhận sự kiện; chấp nhận lời mời `■■■` sai id, hết hạn hay của người khác bị bỏ qua. Thử hai người: liệt kê ở "Test thủ công" |
| **M46** Chapter 05 và ending | Mode `"memory"`, Pacifist, lời mời, Block Rain (bộ sinh khối riêng, làm chậm thời gian, con trỏ ảo, câu gợi ý), bức tranh, hội thoại, skin `memory`, hình nền `promise` (đổi được trong Wardrobe), ngôi nhà nhỏ và cặp khối trên menu, egg im lặng sau ending | Lune: ván `"memory"` không đổi best, EXP, `gamesPlayed`, bảng xếp hạng; Pacifist chỉ khi không xóa hàng nào và đang ở Chapter 05; `mode` lạ bị bỏ qua; ván `"memory"` không có hồi sinh; `ending` cấp skin và hình nền một lần. Studio: đi hết Block Rain bằng chuột, cảm ứng (Device Simulator) và tay cầm; `ReducedMotionEnabled` bỏ rung và chớp |

Thứ tự M42 → M46 theo chương, nên mỗi mốc xong là chơi được tới chương đó. M44 có thể làm bất cứ lúc nào sau M41.

Sau M46: bạn tạo 13 badge và asset, điền id vào `ArgConfig` và `Theme`, rồi chơi lại toàn bộ để chỉnh thời gian và âm lượng.

### M47–M50: thay giao diện tạm bằng mockup đã duyệt

Mockup và đặc tả kỹ thuật đầy đủ (màu, bố cục, trạng thái, danh sách CẤM làm sai) nằm ở [MOCKUP_CH05.md](MOCKUP_CH05.md) cùng 4 file preview chuẩn trong `docs/mockups/ch05/previews/` (`ch01_04_arg_preview.html`, `ch05_revised_preview.html`, `ch05_gameplay_ending_preview.html`, `ch05_tribute_preview.html`). Khung hỗ trợ: PC, điện thoại dọc (`390×844` — không làm mobile ngang), tay cầm/TV.

| Mốc | Nội dung | Kiểm |
|---|---|---|
| **M47** Echo và Chapter 01–04 | `EchoLine`: cùng kiểu với thoại ending (MOCKUP_CH05 mục 0.2): lớp tối `#1d1720` 28 %, chữ `#f4eef2` đậm căn giữa, PC 24 px / Mobile 18 px / TV 30 px, bóng đổ mềm (lớp chữ tối lệch 2 px), không hộp nền sau chữ; dùng cho mọi câu Echo. Ghi chú trong Lobby: 3 mẩu giấy `note-scrap-{a,b,c}-512.png`, Development Note (giấy kẻ ô tím nhạt, chữ monospace), Unsaved (góc mờ dần, con trỏ `_` chớp), #11 là tranh sáp màu Hướng B hoàn chỉnh không chữ. Silence Secret: câu trong Settings mờ (`opacity ≈ 0,34`); menu giữ 100 % bố cục & mascot gốc, mọi khối nền đứng yên trừ đúng một khối, không viền hay sáng khi hover (bỏ `MascotAside`). Enter code: giữ nguyên 100 % art `assets/redeem/`, khi là code ARG chỉ hạ tông tím sương nhẹ, viền tím mờ quanh ô nhập, bụi sáng, câu Echo bên dưới. Lời mời `■■■`: thẻ Duel thật làm cũ, hơi nhòe, glitch nhẹ. Trận với `■■■`: dùng đúng giao diện PVP thật (`07-match-playing`), ẩn rank đối thủ, khung nét đứt cho nền nhà, kết thúc là lớp tối lặng 44 %, dòng `"You remembered."` và nút Clay xám `Continue` (`[A]` trên Console) về menu (không bảng điểm, không `"You win!"`). Khối cửa của Silence Secret: viền chọn vàng chỉ khi được chọn bằng tay cầm. Khối mờ (Forgotten Move / Board Remembers): mỗi lần chỉ thoáng hiện 1 mảnh khoảng 4 ô của pattern. The Third Player: đặt từng khối mờ rời trên board Co-op (không vẽ outline nhà) + toast góc trên `"■■■ placed a block."` / `"■■■ is waiting for someone..."` (đổi `[ ]` thành `■■■` trong `ArgContent`) | Studio, PC và Device Simulator dọc: chữ Echo đọc được trên board kem và trên bầu trời; từng egg Ch01–04 bằng lệnh debug `arg`; Reduce Motion tắt chớp và bụi. Lune: các test đang có vẫn qua sau khi đổi chuỗi |
| **M48** Liminal Lobby | Lobby dựng từ Main Menu gốc, cũ dần theo 5 giai đoạn (Chapter 01→05): nút Clay liền nét phai màu; mọi nút bấm được nhưng mất chức năng (Cosmetic không phản hồi); `?` hỏi "Do you want to remember?" rồi mở màn ký ức (cập nhật 2026-12-17); góc trái trên là nút chữ `Wake up` (về menu thường); nút Play sáng dịu ở Chapter 05; trước đó và sau ending nút Play mờ, bấm không phản hồi (code hiện ẩn nút sau ending, phải đổi). Chi tiết: logo lệch và khuyết vài pixel, mascot thỉnh thoảng mất một frame, khối hồng và chữ `Waiting for ████` thoáng hiện cạnh mascot, con trỏ ảo thứ hai trôi chậm rồi tan, khối nền rơi và đôi khi glitch biến mất. Ghi chú nằm trong màn ký ức tối sau nút `?`, đọc bằng đốm lửa theo con trỏ (cập nhật 2026-12-17). Nút Wardrobe ở Main Menu đổi thành chữ `Cosmetic` | Studio với `arg chapter 1..6`: đúng giai đoạn, Play chỉ sáng và vào được ván ở Chapter 05, các chương khác (kể cả sau ending) là nút mờ không phản hồi; `Wake up` và Play tới được bằng tay cầm; Reduce Motion: không chớp, không trôi |
| **M49** Ván cuối và ending | Lời mời 1A: một nút Play, thanh đếm 10 giây màu vàng bơ ở mép dưới thẻ. Block Rain dựng từ màn Solo: vệt ố loang trên board (ô vẫn bình thường), 2 thẻ khay cũ chỉ để trang trí, HUD `SCORE` cố định `1314` có glitch nhẹ, nút Pause nói "Won't you finish this last game with me?", không có đường thoát (Esc/B không làm gì). **Bỏ làm chậm** (nút Slow, Shift, X, hệ số 20 %). Bóng ngôi nhà mờ dần hiện sau vài câu gợi ý. Con trỏ ảo dùng PNG `cursor-3a2-idle/hold` (hotspot 35, 28; cỡ ~1 ô). Bức tranh Hướng A: 64 ô lấy từ `picture-ending-tiles-1024.png` (mỗi ô một `ImageLabel` với `ImageRectOffset` 128 px), lộ dần như hiện nay. Thoại 7 câu mới, câu 7 thay `[player_name]` bằng `DisplayName` của người chơi ngay trên client. Bỏ màn đen, dòng đề tặng (`ENDING.last`) và nút Back; nút `One more game?` về Main Menu | Lune: `BlockRain` không còn trạng thái chậm; `ArgContent.ENDING` có 7 câu và không có `last`. Studio: đi hết ván cuối bằng chuột và bàn phím; Esc trong mưa không thoát; ending tới `One more game?` rồi về menu; Reduce Motion: tranh hiện ngay |
| **M50** Gói tri ân và Menu Kỷ Vật | `Cosmetics.Item` có thêm `description: string?`. Slot và tab: Wallpaper, Blocks, Board, Combo FX, SFX, mỗi slot một món mặc định miễn phí. Món secret: `memory` (atlas v2), hình nền `moonlit` ("Moonlit Keepsake", thay `promise`), board `sketchbook` ("River's Sketchbook"), combo `paperstars` ("Paper Stars & Moonlight"), sfx `musicbox` ("Music Box"); mô tả như bảng ở MOCKUP_CH05 mục B7. Thẻ secret có nhãn `✦ A gift from River?`, nền ánh trăng trắng–lavender; Equip thì sáng dịu và toast `✦ Equipped`. Server lúc ghi `ending`: cấp và **mặc luôn** cả 5 món. Danh hiệu `✦ Remembered` sau ending. Menu Kỷ Vật (khi mặc `moonlit`): bỏ mascot và tagline, ảnh nền PC/mobile, tiêu đề và nút theo bảng màu đêm, đom đóm và gió nhẹ, huy hiệu `Lv N · ✦ Remembered`, ngôi nhà pixel 2D đúng hình The Promise (20 ô, không cửa, như menu hiện nay) và đúng 2 khối hồng–xanh góc dưới trái; bấm ngôi nhà mở khung Polaroid với tranh sáp màu `✦ The Promise`. Menu Sky giữ như cũ, không có ngôi nhà | Lune: `canEquip` cho 3 slot mới; người đang có `promise` được đổi sang `moonlit` (sở hữu và đang mặc); `endingRewards` cấp và mặc đủ 5 món một lần; mọi món secret có `description`. Studio: sau `arg ending`, menu vào thẳng Menu Kỷ Vật, khởi động lại vẫn vậy; Wardrobe có 5 tab, đổi từng món; easter egg mở và đóng bằng chuột, chạm và tay cầm |

Quyết định cho M47–M50:
- **`promise` thành `moonlit`.** Hình nền 64 ô bị bỏ. Ai đã có `promise` (tài khoản thử, chưa ai ngoài đó) được đổi sang `moonlit` lúc nạp profile; `Cosmetics.equipped` vốn trả về mặc định khi id không còn trong catalog.
- **Danh hiệu `✦ Remembered`** chỉ thay chữ danh hiệu trên menu và Wardrobe. Bảng xếp hạng vẫn lưu chỉ số danh hiệu theo milestone như cũ, để không đổi dữ liệu đã lưu.
- **Tên người chơi trong câu 7:** server gửi câu với `[player_name]`, client tự thay bằng `DisplayName` của chính mình. Không gửi tên qua mạng, không cần lọc.
- **Asset có tính spoil** (tranh sáp màu, bức tranh 64 ô, hình nền Moonlit, tiếng nhạc hộp) để id trên server, gửi kèm `ArgState` hoặc `ArgEvent` như Quyết định 13. Mẩu giấy và con trỏ không spoil, để trong `Theme`.
- **Asset còn thiếu** cho M50: **đã đủ toàn bộ asset** (âm thanh `Music Box` đã upload; board `River's Sketchbook` đã xuất tại `docs/mockups/ch05/assets/board-river-sketchbook-*`, chờ upload Roblox). Combo `Paper Stars & Moonlight` vẽ bằng code như preview.

Thứ tự: M47 trước vì dòng Echo dùng ở mọi chương. M48, M49, M50 làm theo thứ tự nào cũng được.

## Kết quả M41

Làm ngày 2026-12-11. Lune: 595 test pass (thêm `tests/Arg.spec.luau`); selene sạch.

- `src/server/Arg.luau`, `ArgConfig.luau`, `ArgContent.luau`, `ArgPatterns.luau`; trường `arg` trong `PlayerData` (Reconcile, không migration).
- `ArgService`: `discover`, `found` (badge key `arg_<egg>`, analytics `ArgEgg` + `LogProgressionCompleteEvent("Arg", n)`), `ArgReport`, `ArgClock` (trả lời bằng `ArgState`), `event` (`FireClient`), `context` cho `Arg.check`.
- Client: `ArgController` (giữ `ArgState`, gửi múi giờ, hiện `ArgEvent("line", { text })`), `Views/EchoLine`.
- Debug: server `ChikaServerDebug("arg", nil, nil, "state" | "chapter <n>" | "find <egg>" | "reset" | "ending")`; client `ChikaDebug("arg", "line", text)` / `("arg", "report", id)`.

Khác plan:
- Không có `PlayerData.argDiscover`: `Arg.discover` làm trực tiếp trên `data.arg`.
- Pacifist không tăng chương; `ending` (cần Pacifist trước `ENDING_MIN_SECONDS`) đưa lên chương 6.
- Báo cáo `forgotten_move` luôn bị từ chối cho tới M42 (`GameService` chưa ghi lúc của nước đi cuối vào `idleSince`).
- Hai câu "I don't need you to remember me." / "I just don't want her to disappear." đặt làm câu Chapter 05 của `REMEMBER` / `FRIEND` (cần bạn duyệt).

Studio (2026-12-11, Play một người): `ArgClock` → `ArgState` tới client với múi giờ +420; `arg find missing_player` ở chương 1 bị từ chối; `rotate` mở chương 2 và client thấy ghi chú #01–#07, cửa Lobby mở; `ArgReport("lobby")` bị bỏ qua khi Music bật, được nhận khi Music = 0; `house_drawing` bị bỏ qua ở chương 2, ở chương 3 thì mở chương 4 (16 ghi chú); `arg ending` lên chương 6 (20 ghi chú, không còn egg client, `third_player` bị từ chối); `EchoLine` hiện và mờ đi đúng; Output có log "no badge id yet" và các sự kiện analytics, không lỗi.

## Kết quả M42

Làm ngày 2026-12-11. Lune: 597 test pass (thêm `Arg.turned` và các trường hợp `forgotten_move`); selene sạch.

- Rotate Secret: `GameService` gọi `ArgService.turned(player, slot)` mỗi lần xoay được nhận; `Arg.turned` đếm theo khay, đổi khay hoặc đặt khối (`ArgService.moved`) thì đếm lại. Chỉ ván `normal` một người (`runStarted` ghi `mode`; Co-op, PVP, tutorial không đếm). Đủ `turns` thì gửi `ArgEvent("rotate", { text })`: nhạc tắt ngay (`Audio.setHushed`), câu hiện trên lớp tối của `EchoLine`, xong thì nhạc trở lại chậm.
- Silence Secret: `SettingsService` gọi `ArgService.musicChanged` sau khi lưu `SetVolume`; Music = 0 thì gửi `ArgEvent("silence")`. Client: mascot buồn, khối bay dừng (`MenuView.setSilent`), loop `Theme.Ambient.whisper` dưới kênh SFX. Music > 0 thì trở lại bình thường.
- The Forgotten Move: client đếm thời gian không có input trong ván `normal` một người (menu đóng, không pause, chưa thua); đủ `idleSeconds` thì `ArgReport("forgotten_move")` một lần cho mỗi lần đứng yên. Server kiểm lại bằng `idleSince` (lúc bắt đầu ván hoặc nước đi cuối) rồi gửi `{ text, pieces = ArgPatterns.PROMISE, shows }`. Client hiện từng khối mờ (`BoardView.flashEcho`, lớp `Echo` riêng, không đổi ô của bàn) ở vị trí của chúng trong The Promise; câu thoại đi cùng khối thứ hai; bất kỳ input nào cũng dừng chuỗi.
- `GameController.getBoardView()`, `EchoLine.show` trả về thời gian hiện.
- Debug: server `arg show <egg>` / `turn <n>` / `idle`; client `ChikaDebug("arg", "idle")`, `ChikaDebug("volume", "music" | "sfx", level)` (đi đúng đường thả thanh trượt).

Khác plan:
- Chưa có tiếng SFX trầm xuống ở Silence và chưa có hình The Promise loé một phần ở Rotate (**optional**, mục [Việc optional](#việc-optional)).
- `Theme.Sounds.knock` và `Theme.Ambient.whisper` lúc đó để id trống; nay đã có (mục [Kết quả asset âm thanh](#kết-quả-asset-âm-thanh-2026-12-12)).
- Khối mờ hiện theo thứ tự của The Promise, bắt đầu từ một khối ngẫu nhiên (không xáo hẳn).
- Trạng thái im lặng chỉ ở client: vào lại game với Music vẫn 0 thì menu không im lặng nữa (egg đã tìm được thì không gửi lại).

Studio (2026-12-11, Play một người, PC ngang): `volume music 0` → server ghi `silence`, client mascot buồn, khối bay dừng (ảnh), `ambient=whisper`; `volume music 0.5` → hết im lặng. Xoay khay 2 qua `tryRotate` 20 lần → chương 2, câu "Turning it won't make it fit..." hiện, `hushed=true` (ảnh). `ArgReport("forgotten_move")` 47 giây sau khi bắt đầu ván bị từ chối; sau `arg idle` thì nhận: 5 khối mờ lần lượt (mỗi khối ~4 giây, cách ~2 giây), đúng ô của The Promise, câu thoại cùng khối thứ hai; bấm chuột thì dừng và xoá khối đang hiện. Output không lỗi. Chưa xem Device Simulator (để vào lượt thử sau khi publish).

## Kết quả M43

Làm ngày 2026-12-11. Lune: 599 test pass (thêm: chỉ ghi chú bức vẽ mang ô của ngôi nhà; ghi chú mới cho tới khi vào Lobby trong chương của nó); selene sạch.

- Cửa vào: khi Lobby đã mở (chương ≥ 2), lưu Music = 0 thì server gửi `ArgEvent("quiet", { text })` và Settings hiện mờ "It's quieter on the other side." (`SettingsView.whisper`). Mỗi khi Music ở 0, menu im lặng (`ArgController.updateQuiet`): mascot buồn, các khối dừng, riêng khối `DOOR` trôi chậm khoảng 36 px về phía mascot. Khối đó là một nút (chạm, chuột; tay cầm: sang trái từ Play), bấm vào thì vào Lobby. Kéo Music lên thì menu trở lại bình thường. Vào game mà Music vẫn ở 0 thì cửa có sẵn.
- `LobbyController` + `Views/LiminalView`: bầu trời của menu với logo trượt xuống và mờ, không có nút hay mascot, vài khối đứng yên sai chỗ, lớp phai màu kiểu ảnh cũ phủ lên phòng nhưng không phủ ghi chú (tắt sau ending), tiếng gió (`Theme.Ambient.wind`, id trống). Các ghi chú nằm trên lưới 5×4, lệch khỏi lưới một chút, và mỗi ghi chú giữ chỗ khi có thêm ghi chú mới. Bấm ghi chú thì mở tờ giấy: số, tiêu đề ("Development Note", "Unsaved"), chữ, và hình với ghi chú #11. Quay lại bằng nút góc, Escape, Backspace hoặc nút B (đóng tờ giấy trước).
- Ghi chú mới sáng lên (viền vàng nhấp nháy, đứng yên khi Reduce Motion) nếu chương của nó lớn hơn `arg.seenChapter`. Server ghi `seenChapter` khi nhận `ArgReport("lobby")`. Đọc rồi thì hết sáng trong lần vào đó.
- Bức vẽ ngôi nhà: `stateFor` gửi `pieces = ArgPatterns.PROMISE` kèm ghi chú bức vẽ. Khi chưa có ảnh, client vẽ 20 ô màu phẳng, hơi lệch như nét trẻ con, trên nền xanh. Đọc nó thì gửi `ArgReport("house_drawing")`.
- Debug client: `ChikaDebug("lobby" [, "door" | "read", id | "back"])`.

Khác plan:
- **Giao diện Lobby là placeholder**: bạn sẽ làm lại mockup UI cho Lobby sau (2026-12-11). Bố cục, tờ giấy và bức vẽ hiện tại chỉ để chạy được cơ chế.
- Chưa có ảnh mascot nhìn nghiêng: `Theme.Images.MascotAside` để trống, mascot chỉ buồn. Đã thử cho mascot nghiêng bằng `Rotation` nhưng ở menu nó không được vẽ, nên bỏ.
- Mẩu giấy dùng ảnh `Theme.Images.NoteScrap*` (lúc đầu là khung màu kem do code vẽ). Bức vẽ ngôi nhà dùng ảnh tranh sáp màu trong `ArgContent`.
- `seenChapter` là trường mới trong `arg` (Reconcile, không migration).
- Ghi chú mới mở trong lúc đang ở Lobby (sau bức vẽ) chỉ hiện ở lần vào sau.

Studio (2026-12-11, Play một người, PC ngang 960×520): chương 1, Music = 0 → chỉ có Silence (không cửa). Chương 2: bấm chuột mở Settings, Music = 0 → câu mờ hiện dưới thanh trượt (ảnh); đóng Settings bằng chuột → chỉ khối cửa còn di chuyển (đo vị trí 10 khối trong 2 giây), nhưng ban đầu khối cửa trôi đè lên logo, nên rút quãng trôi lại. Bấm chuột vào khối cửa → Lobby mở, server ghi `lobby`, tiếng gió thay tiếng thì thầm, 5 ghi chú cùng sáng; đọc #05 thì hết sáng. Quay lại → menu, tiếng thì thầm trở lại. Chạy lại Play với Music vẫn 0 ở chương 3: cửa có sẵn, chỉ 6 ghi chú chương 3 sáng; đọc #11 → hình 20 ô, server mở chương 4. Chương 6: 20 ghi chú có #34, không còn lớp phai. Music lên 0,5 → hết im lặng, hết cửa. Output không lỗi.
Xem hình sau đó (ảnh): Lobby ở chương 4 với 16 ghi chú, 5 ghi chú mới có viền vàng, tờ giấy #11 có bức vẽ và chữ. Đã sửa: tờ giấy từng trống vì ScreenGui tạo bằng code mặc định xếp lớp `Global` (nay là `Sibling`); lớp phai từng phủ lên ghi chú làm viền sáng gần như không thấy (nay chỉ phủ phòng).
Chưa xem: tay cầm, Device Simulator (cảm ứng, màn dọc). Nền nhà màu xanh trên nền xanh của bức vẽ khó thấy, để mockup sau xử lý.

## Kết quả M44

Làm ngày 2026-12-11. Lune: 602 test pass (thêm: code ARG đã mở trả lời mỗi lần nhập và chỉ ghi `giftcode` lần đầu; code chưa mở không trả lời, không ghi gì; `RIVER` ở chương 4 mở chương 5); selene sạch.

- `RedeemService` kiểm code ARG trước catalog. Code đã mở trả về `{ status = "echo", line }`: không thưởng, không ghi `redeemed`, nên nhập lại được. Code chưa mở (kể cả `RIVER` trước chương 4) trả về `{ status = "invalid" }` và đi qua cùng đoạn tính `misses` và cooldown với code không tồn tại. Giới hạn tần suất `requests` áp cho mọi code như cũ.
- `Arg.enterCode(state, code, now)`: câu trả lời theo chương và các egg tìm được (`giftcode` ở code ARG đầu tiên, `river` khi nhập `RIVER` ở chương 4). `ArgService.found` lo badge, analytics và `ArgState`.
- `RedeemService` kiểm lúc khởi động rằng không code nào vừa là code thường vừa là code ARG.
- `RedeemCodes.Status` thêm `"echo"` và `Result.line` (chỉ là cơ chế, không có chữ của cốt truyện). Màn Enter code hiện câu đó bằng chữ nhạt dưới ô nhập, không viền đỏ, không lắc mascot, kèm tiếng gõ (`knock`, id trống).

Khác plan:
- Sau ending, các code khác `HELLO` vẫn trả lời câu của chương cao nhất đã mở (ARG_LORE 6.3 chỉ nói "một vài code đổi câu").

Studio (2026-12-11, Play một người): chương 1, `HELLO`, `RIVER`, `WHO`, `WHERE`, `FRIEND`, `GOODBYE`, `NAME` đều trả "Hmm, that code doesn't exist...", và lần thứ 8 (`STOP`) bị cooldown 30 giây như code sai. Chương 2: `HELLO` hai lần đều trả "Is anyone out there?", server ghi `giftcode` một lần; `WHO` → "I don't know."; `RIVER` → như code không tồn tại. Chương 4: `RIVER` → "You know her name." (ảnh), server ghi `river` và mở chương 5 (19 ghi chú). Output không lỗi. Không đọc được `redeemed` qua lệnh debug `data`; việc không ghi dựa vào code (nhánh ARG không chạm `data.redeemed`).

## Kết quả M45

Làm ngày 2026-12-11. Lune: 613 test pass (thêm 11). Arg: vị trí nền nhà; The Board Remembers lật ngược và mất 0–3 ô; The Third Player chỉ xảy ra nhờ người ở Chapter 02 trở lên nhưng được ghi cả ở Chapter 01; kịch bản của Echo; lời mời `■■■` sai id, sai kiểu, chưa gửi, hết hạn, ở Chapter 01 hay đã tìm thì bị bỏ qua; câu của `■■■` theo thứ tự rồi lặp câu cuối, nền đúng chỗ thì xong. CoopRuns: phòng đứng yên được liệt kê một lần cho mỗi lần đứng yên; đồng hồ AFK tạm dừng (thời gian Echo chơi không tính), `seq` và board không đổi; nước đi giữa chừng được giữ. PvpMatches: tô ô lên board không qua nước đi (điểm 0, `version` tăng); bộ khối chia lại luôn có khối bắt buộc ở ô 1. selene sạch.

- **The Missing Player.** Server giữ lời mời (id, hạn 30 giây) cho từng người và gửi `ArgEvent("invite")` lúc vào game, lúc mở Chapter 02 và sau mỗi ván solo, khi chưa có lời mời nào còn hạn. Client hiện nó bằng thẻ lời mời Duel có sẵn (`CoopInviteView`, tên `■■■`). Remote mới `ArgAccept(inviteId)` chỉ nhận khi đúng id của người đó, còn hạn, ở Chapter 02 trở lên và chưa tìm egg (điểm 6 của Bảo mật); có giới hạn tần suất chung với `ArgReport`.
- Trận là trận luyện tập kind `"bot"`, nên không đụng rank (Studio: rating 891 và số trận PVP trước và sau như nhau). Bot không bao giờ đặt khối: nó tô từng khối của The Forgotten lên board của mình mỗi 1,5 giây, rồi chờ. Vì bot không đặt khối nên không có garbage chiều nào, và hàng người chơi xóa không phá được nhà của nó. Nhà xong thì mọi bộ chia cho người chơi đều có `I4_H` ở ô 1. Đặt `I4_H` đúng chỗ (cột 2, hàng 6): "You remembered.", ghi egg, trận kết thúc ngay. Đặt sai: câu của `■■■` theo thứ tự, viền nền nhà nhấp nháy ở đúng chỗ. Hết giờ hoặc rời trận: "..." và lời mời quay lại sau ván solo kế tiếp hoặc lần vào game sau.
- **Sửa code PVP của teammate** (quyết định 12), chỉ ba chỗ:
  - `PvpService`: bảng `memoryOpponent`; trong `place`, nhìn khối ở ô trước khi đặt (chỉ khi đối thủ là bot `■■■`) rồi hỏi `ArgService.memoryPlaced`, đúng thì `finishNow` và `sendEnd`; khối mới `playMemory` / `startMemory` đặt trước `practice`; `start` đăng ký `ArgService.onMemoryAccepted`.
  - `PvpMatches.paint(key, cells, color)`: tô ô không qua nước đi, tăng `version`.
  - `PvpSession.forced`: chỉ ở server, `refill` thay ô 1 của bộ mới bằng khối này. Không gửi trong snapshot.
- **The Third Player.** `CoopService` xem mỗi giây các phòng không ai đặt khối trong `idleSeconds` (30). Nếu một trong hai người qua `Arg.thirdMay`, server bật `setEcho` (đồng hồ AFK dừng), ghi egg cho cả hai người thật, rồi gửi từng bước chỉ cho hai người đó: 4 khối của The Forgotten mỗi 3 giây kèm "[ ] placed a block.", rồi "[ ] is waiting for someone...", "No one joined.", rồi `done`. Client vẽ khối mờ đè lên board (không phải ô thật), tắt nhạc trong lúc đó. Ai đặt khối thì server gửi `done` ngay. Mỗi lần đứng yên chỉ có một lần. Ván tutorial và ván đã hết không tính. "Chạm vào khối" chỉ tính nước đặt (như đồng hồ AFK); xoay khối không tính.
- **The Wrong Piece.** `GameService` báo `ArgService.dealt` sau mỗi bộ mới và `runShown` sau trạng thái "start" của ván solo. Ở mode `"normal"`, nếu `Arg.check` trúng thì gửi `{ slot, text }` và ghi egg ngay (server tự gửi nên tự ghi). Client vẽ một khối 6 ô không có trong game, màu `Theme.Colors.Stray`, đè lên ô khay và ẩn khối thật. `DragController.setPickGuard` cho `ArgController` giữ lượt nhặt ô đó: kéo bằng chuột/cảm ứng thì khối trôi chậm theo tay, thả ra thì "Not there." và khối biến mất; bàn phím/tay cầm thì trả lời ngay. Khối thật vẫn ở đó và đặt được bình thường.
- **The Board Remembers.** Trong `runShown`, nếu trúng (`mode = normal`, 20 %, chắc chắn sau 10 lần) thì gửi ô của The Forgotten (có khi lộn ngược, mất 0–3 ô), client chớp 0,5 giây bằng `flashEcho`. Thêm điều kiện `mode` để tutorial không tính.
- Lệnh debug: `arg show wrong_piece | board_remembers | invite`.

Khác plan:
- Bot `■■■` tô ô thay vì đặt khối qua bộ chia (không cần điều khiển khay của bot, và không có garbage mà không phải sửa `PvpMatches.place`).
- "Thua" trong trận `■■■` là hết giờ hoặc rời trận: PVP không có thua vì hết chỗ (bị kẹt thì board được dọn giữa).
- Trận kết thúc vẫn hiện bảng kết quả PVP thường ("You win!") dưới câu "You remembered.".
- Lời mời vẫn hiện lúc đang chơi solo, như lời mời Duel thật.
- Rotate Secret, Wrong Piece, Board Remembers và Third Player lặp lại sau khi đã tìm (chỉ trao badge một lần).

Studio (2026-12-11, một client; cửa sổ Studio bị ẩn nên không chụp được ảnh, mọi kiểm tra qua lệnh debug và trạng thái GUI):
- Lời mời tới client: thẻ "■■■ invites you to a Duel". Chấp nhận với id 99 và `"1"` bị bỏ qua; chấp nhận sau khi hết hạn bị bỏ qua; đúng id trong hạn thì vào trận (kind `bot`, đối thủ `■■■`).
- Bot tô xong nhà, bộ tiếp theo của người chơi là `I4_H, O2, R2x3`. Đặt `I4_H` ở hàng 7: "I don't think it belongs there.", bộ sau lại có `I4_H`. Đặt ở cột 2 hàng 6: "You remembered.", trận kết thúc, server ghi `missing_player`, rank không đổi.
- Ván solo ở Chapter 03: khối lạ hiện trong DragLayer (7 khung), nhặt ô 1 thì "Not there." và khối lạ biến mất, khối thật đặt được. Pattern thoáng qua vẽ 15 ô. Mở 11 ván liền thì server tự ghi `board_remembers` và `wrong_piece`.
- Co-op với bot đứng yên (`coopbot afk`): sau 28 giây đứng yên, 4 khối mờ (T4_4, T4_3, L4_3, J4_3) mỗi 3 giây, ba câu, `done`; lớp mờ có đủ 16 ô; nhạc trở lại sau đó. Đặt khối ngay khi khối mờ đầu tiên hiện thì `done` tới cùng lúc. Ở Chapter 01, đứng yên 38 giây không có gì.
- Output không lỗi. ARG của tài khoản thử đã reset về Chapter 01.

Chưa kiểm tra được: nhìn tận mắt cả bốn hiệu ứng (cửa sổ ẩn); kéo khối lạ bằng chuột/cảm ứng thật (lệnh debug chỉ đi đường bàn phím); bấm nút Accept trên thẻ.

- **Test thủ công** (sau khi publish, hai tài khoản thật): Co-op hai người, một người Chapter 02 và một người Chapter 01, cùng đứng yên 30 giây: cả hai thấy khối mờ và câu, cả hai được ghi `third_player`; người thứ ba trong server không thấy gì; một người đặt khối thì cả hai màn hết khối mờ; nút Take over không hiện trong lúc Echo chơi. Lời mời `■■■` trên PC, điện thoại và tay cầm: bấm Accept, Decline, để hết hạn rồi chơi một ván solo để nó quay lại. Kéo khối lạ bằng chuột và cảm ứng (trôi chậm theo tay, thả ra thì biến mất), chọn nó bằng tay cầm. Trận `■■■`: xem nhà hiện dần trên board đối thủ, viền nền nhà sau lần đặt sai, bảng kết quả sau "You remembered.".

## Kết quả M46

Làm ngày 2026-12-11. Lune: 620 test pass (thêm 7). GameRuns: ván `"memory"` không đổi best, không hồi sinh, xoay mua không dùng được (chỉ lượt xoay miễn phí); `mode` lạ vẫn bị từ chối. Arg: Pacifist chỉ khi không xóa hàng nào và đang ở Chapter 05, chơi lại trước ending thì có Block Rain lần nữa nhưng không ghi gì thêm; `ending` cấp skin `memory` và hình nền `promise` một lần (hai món đều `source = "secret"`); `stateFor` có `memory` ở Chapter 05 và bức tranh, ngôi nhà sau ending. BlockRain (mới): nhà xong khi mọi ô đúng chỗ; khối sai được đưa tới chỗ gần nhất nó vừa, hoặc ra khỏi board; bộ sinh khối ra khối của nhà, có khối nhiễu theo `noiseShare`, và luôn có khối lấp được phần còn lại. selene sạch.

- **Mode `"memory"`.** `GameRuns.MODES` có thêm `memory`: không cập nhật best, `rotate` coi số xoay mua là 0, `revive` vẫn chỉ nhận `normal`. `GameService` chỉ ghi kỷ lục, `gamesPlayed`, EXP, `RunRewards`, bảng xếp hạng và gửi lời mời hồi sinh cho ván `normal` (cả khi gửi lại trạng thái). `PurchaseService` vốn chỉ xét ván `normal`. Client: ván memory hết nước thì không có bảng game over, âm thanh hay nút Revive; `requestRotations` vốn bỏ qua ván không phải `normal`. Analytics vẫn ghi ván memory với mode `"memory"`.
- **Pacifist.** `ArgService` đếm hàng xóa trong ván solo (`moved` nhận `linesCleared`). Ván memory hết nước với 0 hàng ở Chapter 05: `Arg.pacifist` ghi egg (lần đầu) và gửi `ArgEvent("pacifist")` kèm câu, lời mời, câu "Not there, silly.", ngôi nhà, câu gợi ý, `noiseShare`, `hintSeconds`. Ván có xóa hàng (hoặc không ở Chapter 05) thì 3 giây sau về menu.
- **Lobby.** Ở Chapter 05 có nút Play góc phải trên; bấm thì bắt đầu ván memory.
- **Lời mời và Block Rain** (`Views/BlockRainView.luau`, `Util/BlockRain.luau`). Câu Pacifist, rồi thẻ "■■■ invited you to play one last game." chỉ có nút Play, tự nhận sau 10 giây. Khối rơi khắp màn; chuột nhặt bằng `MouseButton1Down` rồi đọc vị trí và nút chuột mỗi frame (như `DragController`), cảm ứng theo `InputObject` của ngón tay, khối nằm trên ngón tay. Bàn phím/tay cầm: Tab/R1/L1 chọn khối, Enter/A cầm, mũi tên/D-pad/cần trái di chuyển trên board, Enter/A thả, Esc/B bỏ. Shift/X hoặc nút Slow làm chậm còn 20 %. Thả sai: "Not there, silly.", sau 0,5 giây bàn tay gợi ý (`Theme.Images.Hand`) kéo khối tới chỗ đúng hoặc ra ngoài. 20 giây không tiến triển thì nói câu gợi ý kế tiếp (5 câu, không lặp). Không thua, không giới hạn thời gian.
- **Ending.** Nhà xong: mưa dừng, nhạc tắt, board đứng yên 2,5 giây, client gửi `ArgReport("ending")` (gửi lại mỗi 3 giây cho tới khi server nhận, vì `ENDING_MIN_SECONDS`). Server ghi `ending` (mở chương 6), `Arg.endingRewards` thêm `memory` và `promise` vào `cosmetics.owned`, gửi Profile, rồi `ArgEvent("ending")` kèm lời thoại và bức tranh. Client: "Oh... that's how it looked.", lớp phai màu tan đi, 64 ô lần lượt tô thành bức tranh, 5 câu thoại, lặng 2 giây, màn đen với dòng cuối, 4 giây sau có nút Back về menu. `ReducedMotionEnabled`: lớp phai và bức tranh hiện ngay, không có rung hay chớp nào trong Block Rain.
- **Sau ending.** Lobby hết lớp phai và không còn nút Play; `Arg.check` im lặng với mọi egg. Menu luôn có ngôi nhà nhỏ (12 px mỗi ô) và cặp khối hồng–xanh trôi cùng nhau góc dưới trái; khi mặc hình nền `promise`, bức tranh phủ kín màn (vuông theo cạnh dài) thay bầu trời.
- **Wardrobe.** `Cosmetics`: slot `Wallpaper` (tab "Menu") với `sky` (mặc định) và `promise` ("Picture"); skin `memory` ("Memory Blocks"); `source = "secret"` chỉ server cấp. Món secret chỉ hiện khi đã có; tab chỉ hiện khi có từ hai món để chọn, nên trước ending không ai thấy tab Menu. Atlas của Memory Blocks chưa vẽ: `BlockSkins.pending` vẽ nó như classic.
- Lệnh debug: client `rain [<pieceId> <x> <y>]`, `wardrobe equip <id>` nhận mọi slot; server `arg show pacifist | ending`.

Khác plan:
- Không có `BlockRainController` riêng: luồng Pacifist → lời mời → Block Rain → ending nằm trong `ArgController` (khoảng 60 dòng); luật thuần nằm ở `Util/BlockRain.luau` để Lune kiểm.
- Lời mời là thẻ trong màn Block Rain, không dùng `CoopInviteView` (thẻ đó có nút Decline).
- Khối nào cũng lấp được nhà nếu đúng hình và đúng chỗ, kể cả khối nhiễu (ARG_LORE 7.1 cho phép). Khối thả sai được đưa tới chỗ gần nhất nó vừa, nên đôi khi một thanh 4 ô lấp ngang tường.
- Ngôi nhà và bức tranh trên menu gửi kèm ArgState sau ending (không còn câu chuyện gì để giấu).
- Badge `Reminiscence` dùng cơ chế badge có sẵn (id 0 thì chỉ log ở Studio).

Studio (2026-12-11, một client, viewport 960×520):
- Chapter 05: nút Play trong Lobby hiện, bấm bằng chuột thì vào ván memory. Chơi 11 nước không xóa hàng (điểm 43): câu Pacifist, thẻ lời mời, tự nhận sau 10 giây; server ghi `pacifist`, `mode=memory`. Ván thứ hai sau khi khởi động lại Play: Block Rain lại mở (đã có Pacifist), nhận lời mời bằng Enter.
- Thả sai `I4_H` ở (0, 7): "Not there, silly.", bàn tay hiện và kéo khối về nền nhà (ô 51–54). Câu gợi ý "It was right in the middle." sau 20 giây.
- Chuột: nút Slow bật/tắt; nhặt một khối đang rơi, kéo vào board, thả, các ô được tô. Bàn phím: Shift làm chậm; Tab, Enter, ba lần mũi tên xuống, một lần trái, Enter đặt đúng bức tường `L4_3` (ô 26, 27, 35, 43).
- Xong nhà: board đứng yên, server mở chương 6 và ghi `ending`; 64 ô của bức tranh được tô; 6 tiếng gõ (câu mở và 5 câu thoại); dòng cuối và nút Back; Back về menu, nhạc trở lại.
- best = 1200, games = 7, EXP 63/450 giữ nguyên sau hai ván memory.
- Menu sau ending: ngôi nhà và cặp khối hiện; Wardrobe có tab Menu, chọn "Picture" bằng chuột thì bức tranh phủ màn (960×960); Lobby không còn lớp phai và nút Play; `eggs=` rỗng. Skin `memory` mặc được.
- Sửa trong lúc thử: chuột của Studio MCP không bắn sự kiện `UserInputService` nên đổi cách nhặt bằng chuột như trên; hình nền ban đầu bị nền gradient che (`MenuBackdrop` vẽ theo ZIndex toàn cục) và chỉ vừa chiều cao; ngôi nhà nằm sau các nút menu.
- Output không lỗi. Tài khoản thử: ARG về Chapter 01, mặc lại classic và sky (vẫn còn sở hữu `memory` và `promise` trong `PlayerData_Dev`).

Chưa kiểm tra được: tay cầm thật (đường phím dùng chung code với Tab/Enter/mũi tên, nhưng không có tay cầm để bấm R1/A/D-pad/cần trái); cảm ứng trong Device Simulator; `ReducedMotionEnabled` (không bật được bằng script); hai cú click của MCP rơi lệch khoảng 20 px so với tọa độ GUI nên phải bù tay.

- **Test thủ công** (sau khi publish): đi hết Block Rain bằng cảm ứng (Device Simulator và điện thoại thật: khối nằm trên ngón tay, nút Slow) và bằng tay cầm (R1 chọn khối, A cầm/thả, D-pad và cần trái, X làm chậm, B bỏ, A nhận lời mời và bấm Back); bật Reduce Motion của Roblox rồi xem phần ending; xoay điện thoại ở menu sau ending (bức tranh phải phủ kín cả hai chiều); thoát game giữa Block Rain rồi vào lại Lobby chơi lại.

## Kết quả M47

Làm ngày 2026-12-12. Lune: 620 test pass (test Board Remembers viết lại). selene sạch ở mọi file đã sửa.

- **Echo** (`EchoLine`): lớp tối `#1d1720` 28 %, chữ `#f4eef2` đậm căn giữa, rộng tối đa 672 px, cỡ 24 / 18 (màn hẹp hơn 600 px) / 30 px ExtraBold (tay cầm), bóng là lớp chữ `#120c18` lệch 2 px, trong suốt 0,3. `DisplayOrder` 25.
- **Ghi chú trong Lobby** (`LiminalView`): ký ức là mẩu giấy xé (`Theme.Images.NoteScrapA/B/C`, chọn theo id; khi chưa upload thì giấy `#f8eed9` có băng dính màu), số note font mono `#8f7a6d`, chữ `#4e3d4a`, sau ending giấy `#fffbf0`. Development Note: giấy `#f3f0f8` kẻ ô 16 px, lề hồng, nhãn `#19 · DEVELOPMENT NOTE` trên nền `#e4ddf2`, chữ RobotoMono `#453c54`. Unsaved: giấy `#f6efec`, góc dưới phải mờ dần (`UIGradient`), `#33 · Unsaved_` có `_` chớp 0,55 giây (không chớp khi Reduce Motion), chữ nghiêng `#52434f`. #11: chỉ bức tranh 330 px (360 px với tay cầm) trong khung `#fffdf8` viền `#dfd3c3`, băng dính lavender, không chữ. Tay cầm: chữ note 24 px.
- **Silence Secret:** câu trong Settings nghiêng `#756773`, trong suốt 0,66. Menu giữ mascot vui (bỏ `MascotSad`/`MascotAside`); khối cửa đổi sang khối lavender `T4_2`; không có hover; với tay cầm có viền chọn vàng `#ffd36e` 3,5 px (`SelectionImageObject`).
- **Enter code** (`RedeemView`): code ARG phủ lớp `#221830` 22 % lên bầu trời, các lớp art (trừ Submit) nhuộm `#e2dbef`, viền ô nhập `#a795d4`, 7 hạt bụi pastel bay lên (không có khi Reduce Motion), câu trả lời trong hộp `#f4effa` viền `#c9b6f2` chữ `#52436b`, tiếng gõ.
- **Lời mời `■■■`** (`CoopInviteView.add(..., worn)`): giấy `#f5ede0`, góc dưới phải ố và mờ, cứ 2–4,5 giây tiêu đề tách hồng/xanh 0,12 giây kèm một vết cắt ngang (không có khi Reduce Motion).
- **Trận với `■■■`:** server gửi `memory = true` trong trạng thái trận (PvpService `wireState`) và `ArgEvent("missing_floor")` khi bot dựng xong nhà; client vẽ khung nét đứt `#4c96cc` trên nền `#8ccfff` 22 % ở chỗ đặt sàn (`BoardView.setHint`) cho tới khi trận kết thúc. VS hiện `---` thay rank; thẻ đối thủ giấy `#faf4ea`, chấm tròn gradient lavender–hồng thay avatar. Đặt đúng sàn: server gửi `ArgEvent("remembered")` thay vì `"line"`; client bỏ bảng kết quả, hiện `RememberedView` (tối 44 %, "You remembered.", nút `Continue` xám `#e6dfe3`, `Continue  [A]` với tay cầm, A/Enter cũng được) rồi về menu.
- **Khối mờ:** The Forgotten Move vẫn hiện từng khối một; The Board Remembers giờ chỉ hiện **một khối** của The Forgotten (có khi lộn ngược), đúng màu khối đó (`Arg.rememberedCells` trả về ô và id). Ô mờ là nền pastel 35 % với viền nét đứt cùng màu (`BoardView.flashEcho`).
- **Khối lạ:** `#8b8196`, viền `#5f556b`, bản hồng và xanh lệch ±2 px phía sau; viền cũng tan khi khối biến mất.
- **The Third Player:** khối mờ 55 % (`Theme.Transparency.Echo` 0,45); `"■■■ placed a block."` và `"■■■ is waiting for someone..."` là toast góc trái trên (`CornerToast`: nền `#f7f1f8`, viền `#9f8fb0`, chấm lavender nhấp nháy), `"No one joined."` vẫn là Echo giữa màn. `ArgContent` đổi `[ ]` thành `■■■`; bước của Third Player có cờ `toast`.

Khác plan:
- Viền nét đứt vẽ bằng 3 gạch mỗi cạnh ô (Roblox không có `UIStroke` nét đứt).
- Ảnh mẩu giấy và tranh sáp màu chưa upload: `Theme.Images.NoteScrap*` để `""` và note #11 vẫn vẽ ngôi nhà từ các khối cho tới khi server có id (Quyết định 13).
- Góc mờ của Unsaved chỉ làm mờ nền giấy, không làm mờ chữ.

Studio (12/12/2026, 960×520, qua Rojo, tài khoản test về lại chương 1 sau khi thử):
- Đã thấy đúng: câu Echo trên menu và trên bảng; mảnh Board Remembers (một khối J hồng nét đứt); khối lạ ở khay 1 và câu "Not there." khi chọn bằng bàn phím (Q/E, Space); câu thì thầm trong Settings; menu im lặng (chỉ khối cửa lavender trôi, mascot vui, viền chọn vàng); Enter code với `HELLO` (sương, art nhuộm, ô nhập, hộp câu trả lời) và code sai quay về giao diện thường; giấy #01, #19 Development Note, #33 Unsaved (`_` chớp), tranh #11; thẻ mời cũ; trận với `■■■` (VS `---`, thẻ đối thủ ngả màu, sàn nét đứt, đặt sàn → "You remembered." → Enter → menu); Forgotten Move hiện từng khối; toast góc trái.
- Sửa khi thử:
  - `PvpService.startMemory` gán `memoryOpponent` **trước** `pairWithBot`: trạng thái trận đầu tiên được gửi ngay lúc ghép cặp nên trước đó client nhận `memory = nil` (không có `---`, thẻ không ngả màu).
  - Giấy ghi chú: bỏ `AutomaticSize` của tờ giấy và đặt chiều cao theo phần chữ (lưới ô vuông, lớp mờ dùng Scale nên tờ #19 bị kéo dài hết màn hình); số note căn trái; chữ bắt đầu dưới nút đóng.
  - Khối cửa trôi tại chỗ (`DOOR_REACH` 20, −11 px) thay vì bay về phía mascot rồi chạm nút Tutorial.
  - Góc mờ của Unsaved dịu hơn; ô nhập của Enter code nhuộm cùng tông art; tranh sáp tạm (#11) căn giữa khung 330/360 px.
- Ghi chú: toast góc trái chạm mép trên trái của bảng ở màn solo 960×520 (3,2 giây rồi tắt). Nếu thấy vướng trong Co-op thật thì dời xuống dưới HUD.
- Thử tay sau khi publish: Third Player thật trong Co-op với người chơi khác (toast + khối mờ 55 %), thẻ mời và Remembered với tay cầm (`Continue  [A]`, viền chọn cửa), màn hẹp dưới 600 px (chữ Echo 18), Reduce Motion (không bụi, không chớp, không glitch).

## Kết quả M48

- **Lobby là chính Main Menu** (`LiminalView` tạo một `MenuView` thứ hai, đổi tên gui thành `LobbyBackdrop`/`Lobby`), nên bố cục, cỡ chữ và chế độ dọc/ngang giống hệt menu thật. Ghi chú nằm ở gui `LobbyNotes` (DisplayOrder 12), hộp thoại ở `LobbyDialog` (14), tờ ghi chú vẫn là `LobbyNote` (13).
- **Cũ dần theo chương** (Lobby mở từ Chapter 02 nên có 4 giai đoạn 2→5, số theo preview `ch05_revised_preview.html` tab 2):
  - Trời phủ lớp phai `#c6d8e4 → #dcd9dc → #e8dad9`, đậm dần (trong suốt 0,45 → 0,15). Cụm logo và mascot nghiêng `-0,55°` mỗi chương.
  - Nút Clay viền liền: màu phai (bảng `WEAR`, màu "cũ" từ Chapter 03), viền và chữ nhạt dần, gờ dưới mỏng còn 3 px rồi 2 px (Chapter 04), mỗi nút nghiêng một chút, vết ố tròn `#c4a676` ở góc từ Chapter 03. `Cosmetic` mờ 26 % từ Chapter 03.
  - Logo vẽ từng chữ: chữ lệch và xoay theo preview, ô khuyết `#dcd9dc` ở chữ h, k (Chapter 02), o (02), s (03), B (04).
  - Pill: `Best 1,2██` rồi `Best ----` (Chapter 04); `Lv 8 · ...` rồi `Lv ? · Forgotten`. Bỏ vương miện.
  - Tagline `Drag blocks. ... Stay cozy.` rồi `Stay... cozy.` (Chapter 04), mờ dần. Mascot trong suốt 6 % mỗi chương (tối đa 32 %).
- **Nút:** `Wake up` ở chỗ `Support us` (xám xanh `#cedde6`, `[B]  Wake up` với tay cầm) về menu; `?` tròn ở chỗ `Tutorial`. Codes và Settings ẩn. `?`, `Ranked`, `Co-op`, `Leaderboard` mở hộp thoại `#faf3e6` viền `#5b4d5a` với câu trong `ArgContent.LOBBY`; `Cosmetic` không phản hồi. `Play`: Chapter 02–04 màu phai (`Play...` từ Chapter 03), sau ending màu phai nhẹ, bấm không làm gì; Chapter 05 hồng sáng có quầng vàng `#ffd36e` nhấp nháy (`Play  [A]` với tay cầm), bấm vào ván `"memory"` ngay. Enter/Space cũng là Play.
- **Chuyện nhỏ khi Lobby mở** (không có khi Reduce Motion): mỗi 3,8 giây mascot có 45 % mất 75 ms (từ Chapter 02) và 35 % có khối hồng bên cạnh 2,4 giây kèm `Waiting for ████` hiện 0,26 giây (từ Chapter 03); mỗi 6,5 giây 50 % con trỏ thứ hai trôi rồi tan (từ Chapter 03); khối pastel nhạt rơi (tối đa 3 + 2 × chương), 48 % vỡ thành 3 mảnh giữa chừng rồi biến mất. Sau ending chỉ còn khối rơi.
- **Sau ending:** không có lớp phai, trời sáng lại, nút chỉ cũ như Chapter 02, Play phai và không phản hồi.
- **Ghi chú:** đặt trên lưới quanh phòng, không bao giờ đè cụm nút và nút góc, chỉ đè logo/mascot khi hết chỗ; cỡ theo cạnh ngắn của màn (52–76 px), sắp lại khi màn đổi cỡ.
- **Server:** `ArgContent.LOBBY` (các câu, tagline, danh hiệu, `Waiting for ████`) gửi trong `ArgState.lobbyText` từ Chapter 02. Test: `lobbyText` chỉ có khi `lobby`.
- **Main Menu:** nút Wardrobe ghi `Cosmetic` (cả khi hàng nút ngắn).

Khác plan:
- Con trỏ thứ hai cần ảnh `cursor-3a2-idle-128.png`: `Theme.Images.CursorIdle`/`CursorHold` để `""` nên chưa hiện cho tới khi upload (M49 cũng dùng).
- Không làm lớp patina ố góc màn hình (Roblox không có gradient tròn; lớp phai và vết ố trên nút thay cho nó).
- Sau ending dùng mức cũ của Chapter 02 (spec chỉ nói lớp phai biến mất và Play mờ).

Studio (12/12/2026, 960×520): Chapter 03, 05 và sau ending hiển thị như trên; hộp thoại Co-op mở và đóng bằng `...`; Play/Cosmetic ở Chapter 03 không phản hồi; Play ở Chapter 05 vào ván; Backspace về menu; khối hồng bật tắt đúng nhịp; không lỗi console. Tài khoản test đã về chương 1.
- Công cụ click của Studio MCP không kích hoạt được `Wake up` (cả `Support us` của menu thật cũng vậy: có `MouseButton1Down`, không có `Activated`). Công cụ gửi chạm lệch lên khoảng 20 px, mà nút này nằm sát mép trên nên không nhắm thấp hơn được. Vì vậy `Wake up` bằng chuột chưa thử được. Esc trong Studio mở menu Roblox nên không tới game.
- Thử tay sau khi publish: bấm `Wake up` và `?` bằng chuột/chạm, màn dọc 390×844 (Device Simulator), tay cầm (`[A]`/`[B]`, chọn ghi chú, viền chọn), Reduce Motion (không khối rơi, không nháy, Play không nhấp nháy).

## Kết quả M49

- **Lời mời 1A** (`BlockRainView`, ScreenGui `RainInvite`, DisplayOrder 20, phủ cả thanh trên): màn tối `#251d28` 32 %, thẻ `#fbf5ea` viền `#4e3d4a` 3 px rộng 340 px (460 px, chữ 24 px khi dùng tay cầm). Bên trái avatar vuông có khối lavender–hồng; thanh vàng bơ `#ffd36e` co từ đầy về 0 trong 10 giây; một nút `Play` hồng (`Play  [A]` với tay cầm), Enter/A cũng nhận. Hết giờ thì tự nhận. Thanh đếm nằm giữa chữ và nút như preview, không ở mép dưới như bảng mốc ghi.
- **Màn Block Rain dựng theo màn Solo** (hai bố cục như `Gui.luau`: ngang thì board trái, HUD trên cột khay bên phải; dọc thì HUD, board, hàng khay). Trời và lớp phai nằm ở gui riêng `BlockRainBackdrop` (DisplayOrder 15, phủ cả thanh trên của Roblox); màn chơi là `BlockRain` (16).
  - **Board:** nền `#f4ecd9`, viền `#625458`. 64 ô vẫn sạch, phủ 5 vệt ố vàng loang (mỗi vệt 3 hình elip lồng nhau nhạt dần, trong một `CanvasGroup`).
  - **HUD:** thẻ cũ `#f2e8d6`, nghiêng −1°, có vệt ố. `SCOR_` và `1314` (Roboto Mono) không bao giờ đổi. Cứ 2,9 giây có 55 % mất một ký tự trong 0,21 giây (`13█4`, `1 14`, `131░`, `░314`; nhãn `SC█RE`…), rồi trở lại. Không glitch khi bật Reduce Motion.
  - **Nút Pause** (hoặc `Menu`/Start trên tay cầm): không có menu tạm dừng. Nó chỉ hiện câu Echo `"Won't you finish this last game with me?"` (`ArgContent.LINES.rainPause`, gửi kèm Pacifist trong `pause`).
  - **Khay:** thẻ 1 (`#f2e8d5`, viền `#82767d`, −1,3°, có vệt ố, khối `L3_3` mờ); thẻ 2 (+1,1°, tan dần về góc dưới phải bằng `UIGradient`, khối `I3_H`, 3 hạt bụi trôi); thẻ 3 chỉ còn khung mờ 18 %. Chỉ để nhìn: không nhặt được, không nhận chọn của tay cầm.
  - **Tay cầm:** hiện thanh gợi ý `R1 / L1 Pick · A Take / Drop · D-Pad Move · B Let go`.
- **Bỏ làm chậm:** không còn nút Slow, phím Shift/X hay hệ số 20 %. Esc/B chỉ bỏ khối đang cầm; không có đường thoát.
- **Bóng ngôi nhà:** viền đứt của 20 ô nhà (`BoardView.ghostCell`, nay dùng chung) ẩn lúc đầu, hiện rất mờ (trong suốt 78 %) sau câu gợi ý thứ 2.
- **Con trỏ ảo:** khi thả sai, dùng `Theme.Images.CursorHold` (hotspot 35, 28; cỡ khoảng 1,1 ô; lệch 0,4 ô về dưới phải). Ảnh chưa upload thì dùng bàn tay cũ.
- **Bức tranh:** lớp phai và các vệt ố tan trong 1,5 giây; 64 ô hiện dần (0,035 giây/ô, mỗi ô 0,4 giây), xong thì ẩn ô cũ bên dưới. Có `Theme.Images.EndingPicture` thì mỗi ô là một `ImageLabel` cắt 128 px từ ảnh 1024; chưa có thì tô màu `ArgPatterns.PICTURE`. Bật Reduce Motion thì hiện ngay.
- **Ending:** lúc bắt đầu, HUD và khay biến mất, bức tranh nằm giữa, chừa chỗ ở dưới. 7 câu mới (`ArgContent.ENDING.lines`) hiện bằng dòng Echo; câu 7 thay `[player_name]` bằng `DisplayName` ngay trên client. Không còn màn đen, `ENDING.last` hay nút Back. Sau câu 7, nút xám `One more game?` hiện ở dưới (với tay cầm thì có `[A]` và được chọn sẵn); bấm nút, hoặc Enter/A/Esc/B, thì về Main Menu.
- **Test:** `ArgContent.ENDING` có 7 câu, câu 7 có `[player_name]`, không có `last`. 621 pass. Debug: `rain pause`.

Khác plan:
- Hạt bụi của thẻ 2 trôi trong thẻ (thẻ là `CanvasGroup` nên cắt mất phần ra ngoài).
- Không làm vệt rách ngang chạy qua màn (có trong preview, không có trong spec).
- Khối rơi vẫn to bằng ô board (để thả khớp ô), không nhỏ như preview.

Studio (12/12/2026, 960×520):
- Đã qua: lời mời có thanh đếm và tự nhận sau 10 giây; Enter nhận lời mời; HUD glitch; `rain pause` hiện câu Echo; thả sai thì "Not there, silly." và con trỏ kéo khối; bóng nhà hiện; xếp xong nhà thì mưa dừng; ending (gửi bằng `show ending`) có lớp phai tan, 64 ô, 7 câu với đúng tên hiển thị, rồi `One more game?`; Enter về menu. Không lỗi console. Tài khoản test đã về chương 1.
- Không thử được bằng công cụ: bấm nút Pause và `One more game?` bằng chuột (xem ghi chú click ở M48), Start trên tay cầm, Reduce Motion.
- Server không nhận `ending` khi Block Rain được bật bằng `show pacifist`, vì Pacifist chưa thật sự được tìm (`after = "pacifist"`). Điều này đúng thiết kế.
- Khi đẩy tài khoản test thẳng lên chương 5, lời mời ■■■ của chương 2 vẫn hiện trong lúc chơi Block Rain. Người chơi thật đã tìm egg đó rồi nên không gặp.
- Thử tay sau khi publish: đi hết ván cuối bằng chuột, chạm (Device Simulator, màn dọc 390×844) và tay cầm (R1/L1, A, D-pad, B, Start); bấm Pause bằng chuột; Reduce Motion (tranh hiện ngay, không glitch, không bụi); `One more game?` bằng chuột.
- Đã upload (12/12): `cursor-3a2-{idle,hold}-128.png` → `Theme.Images.CursorIdle`/`CursorHold`; `picture-ending-tiles-1024.png` → `Theme.Images.EndingPicture`.

## Kết quả M50

- **Catalog** (`Cosmetics`): `Item.description`. 5 slot theo thứ tự tab: Blocks, Wallpaper, Board, Combo FX, SFX. Món mặc định miễn phí mới: `cream` (Cream Classic), `pop` (Classic Pop), `classicSfx` (Classic Pop). Món secret: `memory`, `moonlit`, `sketchbook`, `paperstars`, `musicbox`, mô tả đúng bảng B7. `promise` bị bỏ khỏi catalog.
- **Server:**
  - `ArgConfig.ENDING_REWARDS` nay là `{ slot, id }`. `Arg.endingRewards(data.cosmetics)` cấp và mặc luôn những món còn mới, nên lần sau không đổi lựa chọn của người chơi.
  - `PlayerData` migration 3 (v3 → v4): `promise` được đổi thành `moonlit`, cả lúc sở hữu và lúc đang mặc.
  - Profile có `title = ArgContent.TITLE` (`★ Remembered`) khi `arg.chapter >= ENDED`. Bảng xếp hạng không đổi.
  - `ArgState.picture` được thay bằng `keepsake` (`ArgConfig.KEEPSAKE_IMAGES`: pc, mobile, crayon), chỉ gửi sau ending.
- **Wardrobe** (tiêu đề `Cosmetic`):
  - 5 tab co giãn, xuống dòng khi màn hẹp. Một tab chỉ hiện khi có từ hai món để chọn, nên trước ending chỉ có Blocks.
  - Thẻ có dòng mô tả; món miễn phí ghi `Default`. Slot không phải Blocks dùng ô màu kèm ký hiệu.
  - Thẻ secret có nền trắng sang lavender, viền `#c7bce8` và nhãn `★ A gift from River?`. Bấm Use thì thẻ loé sáng và toast `★ Equipped` bay lên (tắt khi Reduce Motion).
  - Tay cầm: L1/R1 đổi tab và chọn thẻ đầu, B đóng.
- **Menu Kỷ Vật** (`MenuView.setKeepsake`, khi đang mặc `moonlit` và đã qua ending):
  - Bỏ mascot, tagline, mây và khối bay. Logo `#fffbe6`/`#ffbe78`, viền `#0b1e4d`. Pill và nút dùng bảng màu đêm của preview (`Clay.setColors`, màu riêng cho từng nút).
  - Nền: ảnh Moonlit (PC hoặc mobile theo tỉ lệ màn), hoặc trời đêm gradient có trăng, quầng sáng và sao khi chưa upload ảnh.
  - 10 đom đóm sáng tắt và trôi nhẹ. Pill ghi `Lv N · ★ Remembered`.
  - Góc dưới trái có ngôi nhà 20 ô The Promise và cặp khối hồng–xanh trôi. Bấm cặp khối thì chúng nảy lên.
  - Bấm ngôi nhà (hoặc Y trên tay cầm) mở Polaroid: nghiêng −1,2°, băng dính lavender, tranh sáp màu, hoặc ngôi nhà bằng khối khi chưa có ảnh, chữ `★ The Promise`. Đóng bằng X, bấm ra ngoài, Esc/Backspace/Enter hoặc B.
  - Menu Sky giữ như cũ, không có ngôi nhà.
- **Combo FX `paperstars`:** `ComboPopup` thả 8 sao `★ ☆ ◆` pastel, hiện dần rồi rơi chậm và mờ đi, thay cho sparkle.
- **Asset:** lúc làm M50 chưa có `sketchbook`, `musicbox`, `memory`; nay đã có đủ (mục [Kết quả upload ảnh](#kết-quả-upload-ảnh-2026-12-12)).
- **Sửa thêm:** Enter đóng ending của Block Rain cũng lọt xuống menu vừa hiện và bấm Play. Nay menu bỏ qua phím trong 0,3 giây đầu sau khi hiện (`SHOW_KEY_GRACE`). Chưa thử lại trong Studio.
- **Test:** `canEquip` cho 3 slot mới; mô tả của mọi món secret; `promise` thành `moonlit`; `endingRewards` cấp và mặc 5 món một lần, không ghi đè lựa chọn sau đó. 624 pass. Debug: `photo [open|close]`; `wardrobe equip <id>` mặc được mọi slot.

Khác plan:
- **`★` thay cho `✦`** ở `★ Remembered`, `★ A gift from River?`, `★ Equipped`, `★ The Promise`. Đã thử 14 font Roblox trong Studio, không font nào vẽ được `✦ ✧ ⋆ ✎` (chỉ ra ô vuông). `★ ☆ ◆ ❖` thì vẽ được.
- Bố cục Menu Kỷ Vật lúc đó vẫn như menu thường; đã tách hai bên ngày 2026-12-13 (mục [Bố cục Menu Kỷ Vật](#bố-cục-menu-kỷ-vật-2026-12-13)).
- Chưa có tiếng gió nhẹ (cần asset `wind`) và tiếng hộp nhạc khi bấm cặp khối (cần bộ Music Box).

Studio (12/12/2026, 960×520):
- **Đã qua:**
  - Sau ending, menu có `Lv 8 · ★ Remembered`.
  - Mặc `moonlit` thì vào Menu Kỷ Vật; khởi động lại Play vẫn vậy.
  - Y mở Polaroid; B đóng; Enter đóng mà không vào ván.
  - Wardrobe có 5 tab; R1 sang Wallpaper (chỉ Sky và Moonlit); Enter trên nút đang chọn đổi qua lại Sky và Moonlit, menu đổi theo; hiệu ứng equip có chạy.
  - Sao Paper Stars hiện rồi tự xoá.
  - Console không có lỗi của game.
  - Tài khoản test đã về chương 1.
- **Chưa thử tự cấp và mặc lúc ending:** tài khoản test đã có `memory` và `promise` từ M49, nên `endingRewards` không có món mới để mặc. Lune đã thử phần này.
- **Không thử được bằng công cụ:** bấm ngôi nhà và cặp khối bằng chuột (cú bấm thử rơi trúng nút Tutorial); nút A ảo không bấm được nút đang chọn.
- **Thử tay sau khi publish:**
  - Một tài khoản mới đi tới ending: 5 món được mặc ngay.
  - Bấm ngôi nhà và cặp khối bằng chuột và bằng chạm.
  - Polaroid với tay cầm.
  - Menu Kỷ Vật ở màn dọc 390×844.
  - Reduce Motion: không có đom đóm động, không loé khi equip.
- **Ảnh nền Moonlit và tranh sáp màu** đã upload và điền vào `ArgConfig.KEEPSAKE_IMAGES` (mục [Kết quả upload ảnh](#kết-quả-upload-ảnh-2026-12-12)).

## Mockup UI (Đã chốt & Xóa bản nháp cũ)

**Toàn bộ UI ARG (Chapter 01–05 & Ending) đã được chốt 100% và tổng hợp duy nhất tại [MOCKUP_CH05.md](MOCKUP_CH05.md)** (kèm 4 file HTML preview tương tác trong `docs/mockups/ch05/previews/`). Bảng yêu cầu mockup nháp cũ trước đây đã bị xóa để tránh xung đột khi triển khai [M47–M50](#m47m50-thay-giao-diện-tạm-bằng-mockup-đã-duyệt).

**Cần mockup lại (2026-12-17): Liminal Lobby.** Lobby hiện là bản sao trơn của Main Menu cũ nên trông thô cạnh bộ art menu mới. Đặc tả cho agent vẽ mockup từng phase (Ch.02 → sau Ending), lớp phủ, tờ ghi chú và danh sách asset cần cắt: [MOCKUP_LIMINAL_LOBBY.md](MOCKUP_LIMINAL_LOBBY.md); ảnh hiện trạng ở `docs/mockups/liminal/current/`. Khi duyệt xong thì chốt vào MOCKUP_CH05 mục B1/A1 rồi dựng lại `LiminalView`. Lobby giữ bố cục menu cũ (`LobbyMenuView`), không theo layout menu mới.

**Cần mockup (2026-12-17): màn ký ức.** Ghi chú đã dời khỏi phòng: `?` hỏi "Do you want to remember?", `Yes` vào màn đen có đốm lửa theo con trỏ (`MemoryLight` + `LiminalView`). Đang là bản tạm: quầng sáng là các vòng tròn chồng nhau (còn vân), lớp tối sau tờ đọc vẫn màu tím. Đặc tả: [MOCKUP_LIMINAL_LOBBY.md](MOCKUP_LIMINAL_LOBBY.md) mục 5.4, ảnh `docs/mockups/liminal/current/13–15`. Chưa thử: điện thoại (đèn theo ngón tay) và tay cầm (cần trái, `A`), chờ đợt test sau publish.

## Điều kiện kích hoạt

Điều kiện nằm trong `ArgConfig` (server); egg nào mở khóa egg nào nằm trong `Arg.EGGS`. Mỗi egg có:

- **Ngưỡng riêng của egg:** số lần xoay, giây đứng yên, xác suất...
- **Danh sách điều kiện chung**, phải thỏa hết. `Arg.luau` có sẵn các loại sau, nên phiên chốt điều kiện chỉ cần chọn và điền số:

| Loại | Ví dụ | Ghi chú |
|---|---|---|
| `chapter` | Ở Chapter 02 trở lên | Mặc định theo chương của egg |
| `found` | Đã tìm Silence Secret | Egg khác, ngoài chìa khóa của chương |
| `hours` | 0h–3h | Theo **giờ máy người chơi** (đã chốt): client chỉ gửi múi giờ, server tự tính giờ địa phương (mục [Bảo mật](#bảo-mật), điểm 4) |
| `dates` | Ngày 14/3 mỗi năm | Ví dụ sinh nhật River. Theo giờ máy người chơi như trên |
| `weekdays` | Chỉ Chủ nhật | |
| `waitAfterChapter` | 24 giờ sau khi mở chương | Thời gian thật. Giãn nhịp ARG để không ai làm hết trong một tối |
| `runs` | Đã chơi 5 ván kể từ khi mở chương | Đếm trên server |
| `level`, `bestScore` | Level 10 trở lên | |
| `mode` | Chỉ solo / chỉ Co-op | |
| `chance` + `pityAfter` | 2 %, chắc chắn ở lần thứ 30 | Đảm bảo người chơi kiên nhẫn sẽ gặp (ARG_LORE 9.3) |
| `cooldown` | Không xuất hiện lại trong 10 phút | |
| `perSession` | Tối đa 1 lần mỗi phiên chơi | |

Đã chốt ngày 2026-12-12. "Mở khóa" nghĩa là từ lúc đó cách kích hoạt của egg mới có tác dụng; trước đó làm đúng cũng không có gì xảy ra (`Arg.EGGS[id].needs`, kiểm trong cả `Arg.canDiscover` và `Arg.check`).

| Chương | Egg | Mở khóa khi | Cách kích hoạt | Xong thì |
|---|---|---|---|---|
| 1 | Rotate Secret | Từ đầu | Ván solo, xoay 22 lần liên tiếp một khay; `rotateStage` 2 từ chương 3, 3 từ chương 5 | Mở khóa The Forgotten Move |
| 1 | The Forgotten Move | Có Rotate Secret | Ván solo, đứng yên 75 giây; khối mờ hiện 5 lần | Mở khóa Silence Secret |
| 1 | 🔑 Silence Secret | Có The Forgotten Move | Kéo Music về 0 | Mở Chapter 02 (cửa Lobby hiện ngay nếu Music vẫn 0) |
| 2 | Liminal Lobby | Ở Chapter 02 | Music = 0, bấm khối tím trên menu | Mở khóa 4 egg dưới |
| 2 | 🔑 The Missing Player | Có Lobby | Xét lúc vào game, lúc mở Chapter 02 và sau mỗi ván solo, khi không còn lời mời đang mở: chỉ 7:00–10:00 theo giờ máy, 15 % mỗi lần, chắc chắn ở lần thứ 15 (chỉ đếm lần xét trong khung giờ; giữ qua các ngày) | Mở Chapter 03 |
| 2 | The Third Player | Có Lobby (người kích hoạt) | Co-op, cả phòng đứng yên 30 giây. Một người đủ điều kiện là đủ; **mọi người trong phòng** được ghi egg và badge, kể cả người chưa tới Chapter 02 hay chưa vào Lobby | Mở khóa mẩu #11 |
| 2 | Giftcode | Có Lobby | `HELLO`, `WHO`, `WHERE`; trước đó trả lời như code sai | — |
| 2 | The Wrong Piece | Có Lobby | Ván solo, 2 % mỗi bộ khối, chắc chắn ở bộ thứ 50 | — |
| 3 | 🔑 Bức vẽ ngôi nhà | Ở Chapter 03 và có The Third Player (mẩu #11 mới hiện) | Mở mẩu #11 trong Lobby | Mở Chapter 04, mở khóa 2 egg dưới |
| 3 | The Board Remembers | Có bức vẽ | Ván solo, 20 % mỗi lần reset, chắc chắn ở lần thứ 10 | — |
| 3 | Giftcode | Có bức vẽ | `FRIEND`, `REMEMBER` (và câu chương 3 của `WHO`) | — |
| 4 | 🔑 Code `RIVER` | Ở Chapter 04 | Đọc tên ở mẩu #14, nhập `RIVER` | Mở Chapter 05 |
| 5 | 🔑 Pacifist → Ending | Ở Chapter 05 | Như cũ (Block Rain: 20 % khối nhiễu, gợi ý sau 20 giây) | Ending |

Mẩu **#10** (Chapter 03) gợi ý The Third Player: "Sometimes we'd spend hours doing nothing but chatting. Time always flew by at those times." Dòng chữ nút Co-op trong Lobby không đổi.

Người chơi đang ở giữa chương lúc đổi luật vẫn giữ chương của mình (không có migration), chỉ các egg còn lại theo luật mới.

Tùy chọn: chuyển các giá trị này sang `ConfigService` để chỉnh live mà không phải publish lại (skill `roblox-analytics-liveops`; `Config.luau` đã ghi hướng này). Chỉ đọc nó trên server để điều kiện không lộ cho client. Không làm trong phase này trừ khi bạn muốn.

## Asset

Upload dưới cùng chủ sở hữu với experience (tài khoản hoặc Group) thì mới hiện và phát được (PHASE8). Asset có tính spoil (bức vẽ ngôi nhà, nhạc hộp; icon badge thì đằng nào cũng công khai trên trang game) nên upload dưới Group hoặc tài khoản có inventory ẩn, và id của chúng chỉ nằm trên server (mục [Bảo mật](#bảo-mật), điểm 1).

### Hình

**Đã xuất đầy đủ (2026-12-12)** tại `docs/mockups/ch05/assets/`, sẵn sàng upload Roblox (`MascotAside` đã bỏ vì menu im lặng giữ 100% mascot gốc):

| Asset | Dùng ở | File & Quy cách | Trạng thái |
|---|---|---|---|
| 3 mẫu giấy note xé rách | Ghi chú Ký ức trong Lobby | `note-scrap-{a,b,c}-512.png` (`512×512`, nền trong, 0 chữ) | ✅ Đã xuất |
| Bức tranh Ending (Hướng A) | Mục 4 & 5 Ending | `picture-ending-tiles-1024.png` (`1024×1024`) | ✅ Đã xuất |
| Tranh sáp màu (Hướng B) | Note #11 (0 chữ) & Easter Egg Menu Kỷ Vật | `picture-keepsake-crayon-1024.png` (`1024×1024`) | ✅ Đã xuất |
| Con trỏ ảo `3A-2` | Block Rain (Idle & Hold) | `cursor-3a2-{idle,hold}-128.png` (`128×128`, hotspot `(35, 28)`) | ✅ Đã xuất |
| Skin Memory Blocks v2 | Phần thưởng Ending | `memory-blocks-v2-atlas.png` (`992×992`, 3×3 `tile=320`, `gap=16`) + `manifest.json` | ✅ Đã xuất |
| Board `River's Sketchbook` | Phần thưởng Ending (BoardTheme) | `board-river-sketchbook-frame-1024.png` (có băng dính), `board-river-sketchbook-page-clean-1024.png` (nền giấy tách riêng), `board-river-sketchbook-preview-512.png`, `washi-tape-{pink,lavender}-256.png`, `board-river-sketchbook-manifest.json` | ✅ Đã xuất |
| Wallpaper `Moonlit Keepsake` | Menu Kỷ Vật & thẻ Cosmetic | `wallpaper-moonlit-keepsake-{pc,mobile}.png`, `wallpaper-starlit-preview.png` | ✅ Đã xuất |
| 13 icon badge | Badge | PNG `512×512` (giữ hình trong vòng tròn giữa) | ✅ Đã tạo 13 badge, id trong `ArgConfig.BADGES` |

Những thứ **không cần asset ảnh** (vẽ bằng code):
- Ngôi nhà pixel 2D và cặp khối hồng–xanh trên Menu Kỷ Vật.
- Khối lạ 6 ô (`#8b8196` + bóng lệch kênh màu).
- Khối mờ từng mảnh (~4 ô) & bóng mờ.
- Hiệu ứng Combo `Paper Stars & Moonlight`, gió đêm & đom đóm Live2D.

### Âm thanh

| Asset | Dùng ở | Quy cách |
|---|---|---|
| Tiếng thì thầm | Silence Secret | Vòng lặp 10–20 giây, không nghe rõ chữ, nhỏ |
| Tiếng gió | Liminal Lobby | Vòng lặp khoảng 30 giây, nhẹ |
| Tiếng gõ khẽ | Lúc Echo xuất hiện (dòng chữ, khối mờ) | Một tiếng ngắn dưới 1 giây |
| Nhạc hộp (tùy chọn) | Lúc bức tranh hiện ra trong ending | Phiên bản music box của nhạc menu, 30–60 giây |

Âm thanh quen thuộc "bị biến đổi" ở Silence Secret dùng lại SFX sẵn có với cao độ thấp và chậm, không cần asset mới.

### Asset còn thiếu (2026-12-12)

Asset 1–5 đã có file trong `assets/audio/arg/` và đã upload (mục [Kết quả asset âm thanh](#kết-quả-asset-âm-thanh-2026-12-12)); mục 6 (`River's Sketchbook`) đã upload (mục [Kết quả upload ảnh](#kết-quả-upload-ảnh-2026-12-12)); mục 7 (13 badge) đã tạo id trong `ArgConfig.BADGES`. Code chạy được khi id rỗng (im lặng, hoặc vẽ như món mặc định).

| # | Asset | Dùng ở | Quy cách | Id để ở |
|---|---|---|---|---|
| 1 | Tiếng gõ khẽ (`knock`) | Mọi câu Echo, khối mờ, câu Echo ở Enter code | Một tiếng dưới 1 giây, nhẹ | `Theme.Sounds.knock` · file `knock.flac` |
| 2 | Tiếng thì thầm (`whisper`) | Silence Secret | Vòng lặp 10–20 giây, nhỏ; giọng nữ ngọt, mềm thủ thỉ sát tai kiểu ASMR Nhật (bạn đổi lại 12/12) | `Theme.Ambient.whisper` · file `whisper.flac` |
| 3 | Tiếng gió (`wind`) | Liminal Lobby, lúc bấm khối cửa | Vòng lặp khoảng 30 giây, nhẹ | `Theme.Ambient.wind` · file `wind.flac` |
| 4 | Nhạc hộp ending | Lúc bức tranh 64 ô hiện ra | Bản music box của nhạc menu, 30–60 giây | Server (spoil): `ArgConfig.ENDING_MUSIC` · file `ending_musicbox.flac` |
| 5 | Bộ Sfx `Music Box` (7 tiếng) | Món Sfx tri ân: thay `pick`, `place`, `invalid`, `rotate`, `clear`, `combo`, `boardClear` | Mỗi tiếng dưới 1,5 giây, cùng âm sắc hộp nhạc; `clear`/`combo` đổi cao độ như bản thường. Một nốt của bộ này dùng lại cho cặp khối hồng–xanh ở Menu Kỷ Vật | Server, gửi sau ending: `ArgConfig.MUSIC_BOX_SFX` · file `musicbox_<cue>.flac` |
| 6 | Board `River's Sketchbook` | Món BoardTheme tri ân | Nền board PNG `1024×1024` (giấy vở vẽ kem, ô kẻ chì mờ, mép giấy hơi quăn) + 2 mảnh băng dính washi PNG nền trong khoảng `256×96` (hồng chấm bi, lavender sọc), xem `06-board-river-sketchbook.jpg` | Server, gửi sau ending |
| 7 | 13 icon badge | Badge | PNG `512×512`, giữ hình trong vòng tròn giữa | `ArgConfig` |

### Kết quả upload ảnh (2026-12-12)

11 ảnh trong `docs/mockups/ch05/assets/` đã upload qua Open Cloud dưới tài khoản sở hữu experience (user 11894223600), đều được duyệt:

| Ảnh | Id ở |
|---|---|
| `wallpaper-moonlit-keepsake-{pc,mobile}.png`, `picture-keepsake-crayon-1024.png`, `board-river-sketchbook-frame-1024.png` | `ArgConfig.KEEPSAKE_IMAGES` (`pc`, `mobile`, `crayon`, `board`): gửi sau ending |
| `picture-keepsake-crayon-1024.png` (cùng id) | Ghi chú #11 (`ArgContent`) |
| `picture-ending-tiles-1024.png`, `cursor-3a2-{idle,hold}-128.png`, `note-scrap-{a,b,c}-512.png` | `Theme.Images` |
| `memory-blocks-v2-atlas.png` | `BlockSkins.images.memory` (bỏ khỏi `pending`) |

Không upload: `page-clean`, hai băng washi riêng, `preview-512`, `wallpaper-starlit-preview` (code không dùng).

Board `River's Sketchbook`: `BoardView:setPaper(image)` đặt ảnh dưới các ô, cỡ `1024/856` vùng lưới để lưới 8×8 của ảnh trùng các ô; tắt nền và viền board; ô trống `#efe3cb` trong `0.72` (`Block`, thuộc tính `Paper`). `ArgController.updateMenu` bật khi đã qua ending và mặc `sketchbook`.

Studio (12/12, 959×520): ending hiện bức tranh 64 ô từ ảnh; Menu Kỷ Vật có ảnh nền Moonlit; Polaroid có tranh sáp màu; board Sketchbook đo đúng từng pixel (lưới ảnh và lưới ô cùng ở `89.5, 15.9`, cạnh `430.2`); khối Memory Blocks hiện trong khay. Còn để ý:
- Ảnh board lớn hơn board 1,16 lần nên ở màn này mép dưới bị cắt vài px.
- Nút Play và các nút bên phải che hai nhân vật trong ảnh nền Moonlit: đã sửa (mục [Bố cục Menu Kỷ Vật](#bố-cục-menu-kỷ-vật-2026-12-13)).
- Chưa thử: con trỏ 3A-2 và mẩu giấy ở Lobby, ghi chú #11, màn dọc.

### Kết quả asset âm thanh (2026-12-12)

- **Làm bằng ElevenLabs** (Sound Effects v3 cho 1–3 và 5, Music v2.5 cho 4), 2–3 take mỗi tiếng, giữ take tốt nhất theo số đo (một tiếng gõ duy nhất, gió đều không giật, peak/RMS, độ sáng gần nhau trong bộ Music Box). `assets/audio/arg/process.py` cắt đầu, fade, chuẩn hoá và xuất FLAC 44,1 kHz.
- **File:** `knock` 0,60 s; `whisper` 16,00 s (giọng thư viện "Yuki – Japanese ASMR Whisper" thì thầm một câu liền mạch, để nghe chứ không cần hiểu: 静か… こうしていると、時間がゆっくり流れていくみたい。音を消してくれて、ありがとう。もう少しだけ、ここにいてもいいかな… またあとでね。 "Yên tĩnh quá… Cứ thế này, thời gian như trôi chậm lại. Cảm ơn vì đã tắt tiếng đi. Mình ở lại đây thêm chút nữa được không… Hẹn gặp lại nhé."; cắt ù dưới 90 Hz, ~3,5 s lặng sau câu chào để vòng lặp nghỉ, hai đầu đều lặng nên nối không vết); `wind` 30,00 s (vòng lặp liền của ElevenLabs, giữ nguyên từng mẫu, không fade); `ending_musicbox` 42,8 s, chỉ hộp nhạc, chậm dần ở cuối; `musicbox_{pick,place,invalid,rotate,clear,combo,boardClear}` 0,6–1,45 s, cùng độ to (RMS).
- **Cùng âm sắc:** `place` và `invalid` dựng từ chính nốt của `pick` (hạ 5 cung; hạ 8 rồi gần 12 cung, hơi lệch, thành hai nốt rơi). `clear`/`combo`/`boardClear`/`rotate` là take riêng.
- **Code:** `Audio.setMusicBox` (bộ id từ `ArgState.musicBox`, chỉ có sau ending) và `Audio.wearMusicBox` (CosmeticController, Sfx = `musicbox`): đang mặc thì 7 cue phát bản Music Box, vẫn đổi cao độ như cũ; id rỗng thì phát cue thường. Cặp khối ở Menu Kỷ Vật phát `place` của bộ (`Audio.play(cue, nil, true)`), kể cả khi không mặc. `ArgEvent("ending")` mang `music`; Block Rain gọi `Audio.setSong` lúc tranh hiện, dừng khi đóng. Debug `sounds` ghi `pick~musicbox` khi cue dùng bộ này.
- **Test:** `MUSIC_BOX_SFX` chỉ gửi sau ending, đúng 7 cue, id dạng `rbxassetid://`. 625 pass.
- **Optional:** tiếng gió nhẹ trên Menu Kỷ Vật (mục [Việc optional](#việc-optional)).
- **Duyệt (12/12):** bạn duyệt `knock`, `wind`, nhạc hộp ending và bộ Music Box. `whisper` làm lại ba lần theo hướng giọng ASMR; bạn duyệt lần ba (một câu nói liền, không còn ねぇ/しー lặp lại).
- **Đã upload (12/12)** qua Open Cloud dưới tài khoản của bạn, đều đang chờ Roblox kiểm duyệt (Reviewing): `knock` 90968282073528, `whisper` 126379555075540, `wind` 85185751001332 (`Theme`); nhạc hộp ending 139852580478039 (`ArgConfig.ENDING_MUSIC`); Music Box pick 98777890200755, place 110534686670747, invalid 127441958134453, rotate 77157094861430, clear 109894141793967, combo 129559543012429, boardClear 115895940836192 (`ArgConfig.MUSIC_BOX_SFX`). Tên trên Roblox trung tính ("ChikaBlocks knock", "ChikaBlocks lullaby", "ChikaBlocks chime …").
- **Thử trong Studio (12/12):** cả 11 id tải được, đúng độ dài. Echo phát `knock`; Music về 0 thì `whisper` lặp; ending phát nhạc hộp (nhóm Music, 42,84 s) khi tranh hiện; sau ending, Sfx `musicbox` được mặc và ván solo ghi `place~musicbox`, `clear~musicbox`. Tài khoản test đã về chương 1.
- **Bản quyền:** tài khoản ElevenLabs đang ở gói free, theo điều khoản của ElevenLabs gói này không có quyền dùng thương mại. Cần xem lại điều khoản (hoặc lên gói trả phí) trước khi publish game có các tiếng này.

Không cần asset riêng: combo `Paper Stars & Moonlight`, gió và đom đóm của Menu Kỷ Vật, ảnh đại diện mờ của `■■■`, ảnh xem trước trên thẻ Board/Combo FX/SFX (vẽ bằng code như preview).

### Bố cục Menu Kỷ Vật (2026-12-13)

Theo MOCKUP_CH05 B8, để ảnh nền Moonlit lộ trăng và hai nhân vật ở giữa:
- **Màn ngang:** logo ở trái, cột nút ở phải, cùng canh trên dưới hàng nút góc. Cột nút hẹp hơn menu thường (30 % chiều ngang, tối đa 330 px thay vì 34 %, 380 px).
- **Màn dọc:** ảnh mobile giữ tỉ lệ vuông, nằm sát mép trên (trăng và hai nhân vật), mép dưới mờ dần vào nền cỏ tối `#0e231e`; logo và cột nút dồn xuống dưới, ngay trên ngôi nhà và cặp khối. Nếu ảnh bị phóng cho đầy chiều cao (như preview) thì nút Play che hai nhân vật.
- Màn rất rộng (hơn 2:1) vẫn bị cắt mất phần trên của trăng, vì ảnh PC được phóng cho đầy chiều ngang; 16:9 thì còn đủ trăng.
- **Đom đóm** làm lại theo preview: cùng danh sách vị trí PC/mobile, bay theo sin/cos và nhấp nháy, cập nhật từng frame (`RenderStepped`, chỉ khi menu hiện; Reduced Motion thì đứng yên). Quầng sáng là 6 vòng tròn chồng nhau để mờ dần như radial gradient, kích thước co theo màn hình.
- **Gió đêm** như preview: 3 dải cong mờ (độ đậm tối đa 12–18 %) lướt từ trái sang phải, mỗi dải là chuỗi thanh mảnh nối các điểm của sóng sin, đậm nhất ở giữa; chạy chung vòng cập nhật với đom đóm.
- `MenuView.layout` dùng `HorizontalFlex`/`VerticalFlex = SpaceBetween` khi `self.house` có; Menu Sky giữ nguyên bố cục cũ.

## Việc optional

Không cần cho bản phát hành ARG; làm khi có thời gian hoặc asset:
1. Tiếng SFX trầm xuống khi Silence Secret kích hoạt.
2. Hình The Promise loé lên một phần khi Rotate Secret kích hoạt.
3. Tiếng gió nhẹ trên Menu Kỷ Vật (Audio chỉ có một kênh ambient; cần chỗ biết lúc menu đang hiện).

## Rủi ro

- **Client báo gian egg** để lấy badge. Badge và skin chỉ là cosmetic; các chìa khóa do server phát hiện giữ đúng thứ tự chương, và server kiểm các báo cáo còn lại (mục [Egg do client báo](#egg-do-client-báo)).
- **Sửa code PVP của teammate** (bot `■■■`). Giữ thay đổi hẹp trong một nhánh riêng của bot luyện tập, ghi lại ở "Kết quả M45" như đã làm ở M39.
- **Board và hiệu ứng của Echo chạy song song** với animation đặt khối và xóa hàng. Bóng mờ và khối lạ phải nằm trên lớp vẽ riêng để không lẫn với `playMoveEffects`.
- **Lộ ARG qua code client.** Nội dung đã nằm trên server, nhưng code client vẫn cho thấy có Lobby, mưa khối và remote `ArgReport`. Ai đào code sẽ biết có ARG, nhưng không đọc trước được câu chuyện. Tên file và tên item cố ý trung tính.
- **Nội dung đến trễ một round-trip.** Ghi chú và thoại chỉ tới client khi server gửi. `ArgState` được gửi ngay khi profile nạp xong, trước lúc người chơi kịp mở Lobby. Thoại của một egg đi cùng sự kiện của chính egg đó, nên không phải chờ thêm.
- **Asset chưa có** làm nhiều egg mất cảm giác (thì thầm, gió). Code chạy được với id rỗng; thứ tự làm asset ở mục "Sau M46".

## Câu hỏi mở

Tất cả đã chốt ngày 2026-12-11:

1. **Egg do client báo:** server tự quyết Wrong Piece và Board Remembers, kiểm tra Forgotten Move, Lobby, bức vẽ và ending. Giữ badge cho mọi egg.
2. **Đổi hình nền:** slot `Wallpaper` trong Wardrobe.
3. **Sửa `PvpService`:** mình sửa hẹp, có ghi lại ở "Kết quả M45".
4. **Asset:** danh sách ở mục [Asset](#asset).
5. **Khung giờ và ngày:** theo giờ máy người chơi. Các loại điều kiện giữ như bảng; phiên chốt điều kiện có thể thêm loại mới nếu cần.

Ngoài plan này còn phiên chốt điều kiện kích hoạt (mục [Điều kiện kích hoạt](#điều-kiện-kích-hoạt)). M41 không cần chờ phiên đó.
