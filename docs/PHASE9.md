# Giai đoạn 9: Ghép trận liên server (M29 chi tiết)

> Plan lập ngày 2026-12-08. Đây là bản chi tiết của mục "M29: Ghép liên server (phác thảo)" trong `PHASE6.md`; khi được duyệt thì `PHASE6.md` chỉ cần trỏ sang đây (việc sửa `PHASE6.md` để người dùng quyết). Gồm 3 mốc M37–M39, và M40 là tùy chọn. Sáu câu hỏi mở đã chốt ngày 2026-12-08 theo đề xuất (xem [Câu hỏi mở](#câu-hỏi-mở)); M37 làm ngay trong các session này.

## Bối cảnh

- **Đã có (M27):** hàng chờ ranked **trong một server**.
  - `Matchmaker` là phần thuần: cửa sổ điểm nới dần, ưu tiên người chưa gặp, rồi người chờ lâu nhất.
  - `PvpService` nối nó với remote `PvpQueue`/`PvpQueueState`, `RankedRules.canQueue`, `PairLimits` (đã dùng MemoryStore `PvpPairs`), `RoomService.form(a, b, "pvp")`, bot luyện tập và analytics `PvpQueue`/`PvpQueueWait`.
- **Vấn đề:** mỗi server 12–16 người, nên hàng chờ trong server thường chỉ có 0–2 người. Người chơi phải chờ lâu hoặc phải đánh với bot.
- **Đã chốt ở BQ (PHASE6):** chỉ làm liên server khi số liệu `PvpQueueWait` cho thấy cần. Ngày 2026-12-08 người dùng chốt làm luôn, không chờ số liệu (câu hỏi 1).
- Teleport **không chạy trong Studio**. Luồng thật chỉ kiểm được sau khi publish, với hai tài khoản ở hai server.

## Dùng gì có sẵn của Roblox

| Việc cần làm | Dùng | Ghi chú |
|---|---|---|
| Hàng chờ chung mọi server | `MemoryStoreSortedMap` `MM_<mode>` | Không dùng `MemoryStoreQueue`: queue chỉ lấy ra theo thứ tự FIFO, không chọn được người theo cửa sổ điểm. Sorted map cho đọc cả hàng (`GetRangeAsync`) và giành từng mục nguyên tử (`UpdateAsync`). |
| Chỉ một server ghép cho mỗi mode | `MemoryStoreSortedMap` `MM_Lock`, khóa giành bằng `UpdateAsync`, hết hạn 10 giây | Lý do ở mục [Vì sao một server ghép](#vì-sao-một-server-ghép). |
| Server riêng cho trận | `TeleportService:ReserveServerAsync(placeId)` rồi `TeleportAsync` với `ReservedServerAccessCode` | Mỗi người được teleport từ server của chính họ, nên cần mã trước. `ShouldReserveServer` chỉ dùng được khi mọi người ở cùng một server. |
| Thông tin trận | `MemoryStoreSortedMap` `MM_Match`, khóa là `PrivateServerId` | **Không tin `TeleportData`**: client sửa được. |
| Thử lại teleport | `TeleportInitFailed` + retry (theo mẫu của skill) | |
| Màn chờ khi chuyển server | `TeleportService:SetTeleportGui` + màn tải trong `ReplicatedFirst` | |
| Dữ liệu người chơi khi đổi server | ProfileStore (đã có, có khóa phiên) | Server mới chờ server cũ nhả khóa. Không cần viết thêm. |
| Về lại server thường sau trận | `TeleportAsync(placeId, {player})` không kèm option | Hệ thống matchmaking của Roblox tự chọn server công khai. |
| Gom người gần rank vào cùng server công khai (tùy chọn, M40) | Custom matchmaking của Creator Hub: thuộc tính người chơi đọc từ DataStore theo đường dẫn trong JSON | Chỉ cần cấu hình, không cần code ghép trận. Tối đa 5 thuộc tính và 2 tín hiệu tùy chỉnh mỗi game. Xem câu hỏi 5. |

**Không dùng:**
- `MessagingService`: chỉ giao "cố gắng hết sức", không bảo đảm tới nơi. Vé trận đi qua chính mục hàng chờ.
- `TeleportData` cho bất cứ thứ gì quan trọng.
- Server ghép trận bên ngoài Roblox (Open Cloud).

## Kiến trúc module

Mục tiêu: phần liên server **không biết gì về PVP**. Mode mới (2v2, đấu nhiều người, sự kiện...) chỉ cần viết một adapter nhỏ rồi `register`.

```
src/server/Matchmaking/
  GlobalQueue.luau      -- thuần, store truyền vào: mục hàng chờ, giữ chỗ, giành mục, khóa người ghép, một lượt ghép
  MatchServer.luau      -- thuần: đọc vai trò server, xét người đến, hết giờ chờ
  Teleport.luau         -- safeTeleport + TeleportInitFailed (theo skill), dùng chung mọi mode
src/server/Services/MatchmakingService.luau
                        -- nối với Roblox thật: MemoryStore, TeleportService, vòng lặp, danh sách mode
src/server/PvpMatchmaking.luau
                        -- adapter PVP ranked: group = Matchmaker, startMatch = RoomService.form + startMatch của PvpService
```

Phần thuần nhận **store và đồng hồ truyền vào** (như `PairLimits` và `Matchmaker` hiện tại), nên Lune test được bằng store giả.

### Giao diện một mode

```luau
export type Entry = { userId: number, rating: number, since: number, jobId: string, data: { [string]: any }? }

export type Mode = {
	name: string,              -- "pvp_ranked"; cũng là tiền tố khóa MemoryStore
	groupSize: number,         -- 2 cho PVP
	globalAfter: number,       -- số giây chờ trong server trước khi đưa lên hàng chờ chung
	arrivalTimeout: number,    -- server trận chờ đủ người tối đa bao lâu
	group: (entries: { Entry }, now: number) -> { { Entry } },      -- chia nhóm; PVP bọc Matchmaker
	startMatch: (record: MatchRecord, players: { Player }) -> (),   -- chạy trên server trận khi đủ người
	onCancelled: ((record: MatchRecord, players: { Player }) -> ())?, -- thiếu người khi hết giờ
}
```

`MatchmakingService` cung cấp: `register(mode)`, `publish(player, modeName, rating, data?)`, `cancel(player) -> "cancelled" | "too_late"`, `isGlobal(player)`, `role() -> "lobby" | "match"`, `returnToLobby(players, hint?)`, sự kiện `Matched(player)` để giao diện hiện "Match found".

### Thay đổi ở code cũ (giữ nhỏ)

- `Matchmaker.enqueue(key, rating, since?)`: thêm tham số `since`, để người ghép dựng lại hàng từ các mục MemoryStore mà vẫn giữ thời gian chờ thật. Ngoài ra không đổi gì.
- `PvpService`:
  - Sau `globalAfter` giây chưa ghép được trong server: `matchmaker:cancel` rồi `MatchmakingService.publish`.
  - `leaveQueue`/`PlayerRemoving` gọi thêm `MatchmakingService.cancel`.
  - `startMatch` tách ra để adapter gọi được.
- `RankedRules`: thêm lý do từ chối `"match_server"` (trên server trận không vào hàng chờ, không mở solo hay Co-op).
- Client: `QueueView` thêm dòng "Searching all servers..." và "Match found, moving you to the match..."; màn teleport.
- `PvpMatches`, `PvpRating`, `PairLimits` không đổi.

## Luồng

1. **Lobby, trong server (như hiện nay):** người chơi vào hàng chờ `Matchmaker` của server.
2. **Đưa lên hàng chờ chung:** sau `globalAfter` (đề xuất 8 giây) chưa có cặp, server rút người đó khỏi `Matchmaker` và ghi mục `MM_pvp_ranked/<UserId>` = `{ rating, since, jobId, state = "waiting" }`, hết hạn 30 giây. Mỗi người chỉ nằm ở **một** hàng tại một thời điểm, nên không bao giờ bị ghép hai lần.
3. **Giữ chỗ (server nhà, mỗi 3 giây):** `UpdateAsync` từng mục của người mình:
   - `waiting`: gia hạn.
   - `claimed`: lấy mã truy cập, teleport người đó.
   - `jobId` khác `game.JobId` (người đó đã sang server khác): bỏ qua, để mục tự hết hạn.
4. **Người ghép (một server cho mỗi mode, mỗi 3 giây):**
   1. Giữ khóa `MM_Lock/<mode>` bằng `UpdateAsync`, hết hạn 10 giây.
   2. `GetRangeAsync` toàn bộ các mục `waiting`.
   3. Gọi `mode.group`.
   4. Với mỗi nhóm:
      - `ReserveServerAsync`.
      - **Ghi bản ghi trận trước:** `MM_Match/<PrivateServerId>` = `{ mode, userIds, jobIds, kind, createdAt }`, hết hạn 10 phút.
      - Giành từng mục bằng `UpdateAsync`, chỉ khi mục còn `waiting`. Mục được giành chuyển thành `claimed` kèm mã truy cập.
      - Giành hụt một mục (người đó vừa hủy): trả các mục đã giành về `waiting`. Server đã đặt chỉ bị bỏ không, vô hại.
5. **Hủy:** `UpdateAsync` xóa mục **chỉ khi** còn `waiting`. Nếu mục đã `claimed` thì trả `"too_late"`: giao diện báo "Match found", trận vẫn diễn ra.
6. **Server trận** (`PrivateServerId ~= ""` và `PrivateServerOwnerId == 0`):
   - Đọc bản ghi trận, có thử lại.
   - Người không có trong `userIds`: teleport về lobby (không được thì kick).
   - Chờ đủ người **và** dữ liệu của họ đã nạp, tối đa `arrivalTimeout` (30 giây), rồi gọi `mode.startMatch`.
   - Với PVP, `startMatch` dùng lại đúng đường hiện có: `RoomService.form`, `pairRated` lấy từ `PairLimits`, điểm thua được ghi khi trận bắt đầu. Bỏ trận giữa chừng vẫn bị trừ điểm như M27.
   - Hết giờ mà thiếu người: chưa trận nào bắt đầu nên không có điểm phải hoàn. Người đã đến được đưa về lobby với thông báo "Your opponent couldn't join" và hint `requeue`.
7. **Hết trận:**
   - **Queue again:** về lobby, kèm `TeleportData = { requeue = true }`. Đây chỉ là gợi ý cho giao diện; server lobby vẫn xét lại `canQueue`.
   - **Menu:** về lobby.
   - Server trận tự đóng khi hết người.
8. **MemoryStore lỗi:** người chơi ở lại hàng chờ trong server (đúng như hiện nay) và ghi một sự kiện analytics. Teleport hỏng sau khi đã thử lại: người kia hết giờ chờ ở bước 6 và được đưa về.

### Vì sao một server ghép

- Server nào cũng có thể tự giành người. Nhưng khi đó nhiều server tranh nhau cùng một mục, tốn request, và không giữ được thứ tự "chờ lâu nhất trước" trên toàn bộ game.
- Một người ghép mỗi mode cho phép dùng lại nguyên `Matchmaker.tick`, công bằng trên cả game, và chỉ tốn 1 lần đọc mỗi 3 giây.
- Khóa hết hạn sau 10 giây, nên server ghép sập thì server khác tự lên thay.
- Nếu có lúc hai server cùng ghép (khóa hết hạn khi server cũ chậm), việc giành mục vẫn nguyên tử, nên một người không thể bị ghép hai lần.
- Mất: danh sách "vừa gặp" của `Matchmaker` mất khi đổi người ghép. Chấp nhận được, vì giới hạn cứng 2 trận/cặp/24 giờ đã nằm trong `PvpPairs`.

### Hạn mức

- MemoryStore cho `1000 + 120 × CCU` request mỗi phút.
- Mỗi người đang chờ chung tốn khoảng 20 request/phút (giữ chỗ). Người ghép tốn khoảng 20 request/phút cho mỗi mode, thêm vài request cho mỗi trận.
- Dư xa so với hạn mức. Mỗi mục khoảng 100 byte.

## Bảo mật

- Mã truy cập server trận chỉ nằm trong MemoryStore, client không thấy.
- Server trận chỉ nhận những `UserId` có trong bản ghi trận.
- Đọc điểm rank từ profile vừa nạp, không từ mục hàng chờ hay `TeleportData`.
- `PvpQueue` vẫn qua `RateLimiter` như cũ.
- Server trận dùng **cùng place** (place khởi đầu), nên không áp được chế độ "Secure within universe only". Lớp chặn là mã truy cập và bước xét `userIds` ở trên.

## Các mốc

| Mốc | Nội dung | Kiểm |
|---|---|---|
| **M37** Hàng chờ chung thuần | `GlobalQueue` (mục, giữ chỗ, giành, khóa, một lượt ghép), `MatchServer` (vai trò, xét người, hết giờ), `Matchmaker.enqueue` thêm `since` | Lune với store và đồng hồ giả: hai người ghép cùng lúc chỉ một thắng; hủy chen với giành; mục hết hạn; người đã đổi server; khóa hết hạn và người ghép mới lên; giành hụt thì trả mục; hai mode không lẫn nhau; bài ngẫu nhiên kiểm bất biến "không ai bị ghép hai lần" |
| **M38** Dịch vụ và teleport | `MatchmakingService` với MemoryStore thật, `Teleport.luau`, vai trò server trận, về lobby; lệnh debug `xserver match <userId...>` giả làm server trận với bản ghi giả | Studio: MemoryStore ghi và đọc được; với "Start server + 2 player": người lạ bị đẩy ra, hết giờ chờ, trận bắt đầu khi đủ người |
| **M39** PVP dùng hàng chờ chung | `PvpMatchmaking` adapter, các thay đổi ở `PvpService`/`RankedRules`, giao diện hàng chờ và màn teleport, analytics | Sau publish (chỉ liệt kê, theo `QA.md`): hai tài khoản ở hai server ghép được; hủy đúng lúc được ghép; một người thoát giữa teleport; Queue again; điểm rank và `PvpPairs` đúng |
| **M40** (tùy chọn) Gom theo rank | Custom matchmaking: thuộc tính người chơi trỏ vào điểm rank trong profile, một tín hiệu tùy chỉnh | Thử bằng công cụ xem trước điểm số của Creator Hub |

### Tiến độ

- **M37 xong (2026-12-08), commit `bbd7c36`:**
  - `src/server/Matchmaking/GlobalQueue.luau`: `publish`, `heartbeat`, `cancel` (hủy chuyển mục sang `cancelled`, không xóa, nên một lượt ghép đã đọc mục đó sẽ giành hụt), `lead`, `pass`, `record`. Store chỉ có ba hàm `update`/`get`/`list`; M38 nối chúng với MemoryStore.
  - `src/server/Matchmaking/MatchServer.luau`: `role`, `admits`, `arrive`, `leave`, `present`, `check`.
  - `Matchmaker.enqueue(key, rating, since?)`; hàng xếp theo `since` rồi thứ tự vào.
  - Test: `GlobalQueue.spec` (gồm hai lượt ghép chen nhau, hủy giữa lượt, hủy rồi vào lại, bài ngẫu nhiên 300 bước), `MatchServer.spec`, thêm một test `Matchmaker`. 554 test pass.
- **M38 xong (2026-12-08), commit `5a4a9ea`:**
  - `Config.MATCHMAKING` (thời hạn các mục, nhịp heartbeat và lượt ghép, `ARRIVAL_TIMEOUT`), kèm test kiểm các nhịp làm mới ngắn hơn thời hạn.
  - `src/server/Matchmaking/Teleport.luau`: `toReserved`, `toPublic`, thử lại khi `TeleportAsync` lỗi và khi `TeleportInitFailed` báo lỗi tạm thời, `onFailed`.
  - `src/server/Services/MatchmakingService.luau`: `register`, `role`, `isQueued`, `publish`, `cancel`, `returnToLobby`; vòng heartbeat, vòng lượt ghép (chỉ server công khai), phần server trận. Không teleport được về lobby thì kick kèm lời nhắn vào lại.
  - **Mọi map đều là `MemoryStoreSortedMap`**, kể cả khóa và bản ghi trận. Lần thử đầu dùng hash map: `ListItemsAsync` trả về nhiều trang rỗng (map chia phân vùng), mỗi trang đều tốn request, và Studio vượt hạn mức chỉ với một mục. `GetRangeAsync` của sorted map đọc tối đa 200 mục trong một lần gọi.
  - Debug: `xserver [userId] nil "<lệnh>"` với `state`, `queue`, `fake <userId>`, `cancel`, `match <userId> ...`, `read`. Mode `debug` chỉ có trong Studio.
  - **Đã thử trong Studio:** vào hàng chờ chung, thêm một người giả, lượt ghép tạo trận, heartbeat thấy mục đã bị ghép rồi teleport. Server trận giả: đủ người thì trận bắt đầu; thiếu người thì hết 30 giây và đưa người về; người không có trong danh sách bị đẩy ra.
  - **Studio có teleport:** phiên Play khởi động lại thành một server mới (`PrivateServerId` rỗng; `TeleportData` vẫn đi qua, M39 đã thấy). Nghĩa là không giả được server đặt riêng; vai trò server trận chỉ thử được bằng `xserver match`. Teleport làm cắt ngang lệnh MCP đang chạy trên server cũ, và phiên dựng lại có thể chạy một bản code cũ hơn bản Rojo vừa sync.
- **M39 xong (2026-12-08), chưa commit.** Các thay đổi trong code PVP của teammate được giữ hẹp và liệt kê ở đây:
  - `src/server/PvpMatchmaking.luau` (mới): `MODE = "pvp_ranked"`, `group` dựng lại `Matchmaker` từ các mục, mỗi lượt một lần.
  - `PvpService`:
    - Đăng ký mode ranked. Người chờ trong server quá `QUEUE.GLOBAL_AFTER` (8 giây) thì chuyển lên hàng chờ chung (`goGlobal`). Không ghi được thì quay lại hàng chờ trong server và chờ `GLOBAL_RETRY_SECONDS` (30 giây) mới thử lại.
    - `leaveQueue` hủy cả mục trong hàng chờ chung. `joinQueue` không vào hai lần.
    - `PvpQueueState` thêm `global` và `matched`.
    - Server trận: `startMatch` lấy `pairRated` từ `PairLimits` rồi gọi `RoomService.form`, nên trận chạy đúng đường ranked cũ. Hết giờ chờ thì gọi `returnToLobby` kèm `{ requeue, reason = "opponent_missing" }`. Trên server trận, `PvpQueue(true)` (Queue again) và rời phòng (Menu) đưa người chơi về server công khai, mỗi người một lần (`sendBack`). Đường rời phòng chờ 1 giây, vì Queue again cũng rời phòng trước khi gửi `PvpQueue(true)` kèm `requeue`.
    - Bị từ chối vì dữ liệu đang nạp thì tự vào hàng khi dữ liệu nạp xong, trừ khi người chơi đã hủy (`joinWhenLoaded`).
  - `MatchmakingService`: `onMatched` trả về TeleportData (mã vé hàng chờ, chỉ dùng cho funnel), `hostedPhase()`, attribute `ServerRole`, lệnh debug nhận tên mode (`fake <id> pvp_ranked <điểm>`, `match pvp_ranked <id> ...`, `read pvp_ranked`).
  - Client:
    - `QueueController` có các trạng thái "Finding an opponent on all servers…", "Match found! Moving you to the match…" và `showArrival` (server trận: "Match found! Waiting for your opponent…"; Cancel đưa về server công khai).
    - Bị ghép đúng lúc vừa đóng màn hàng chờ thì màn tự mở lại.
    - Một lần mở được gọi trước khi màn được dựng thì chạy khi màn dựng xong.
    - `MenuController`: trên server trận thì mở màn chờ thay cho menu. Về lại kèm `requeue` thì mở màn hàng chờ, có lời báo "Your opponent couldn't join." khi đối thủ không vào được.
  - Analytics: `PvpQueueWait` có thêm `matched_global`; sự kiện `XServer` với `teleport_fail` và `arrival_timeout` (một sự kiện có trường, thay cho hai sự kiện như plan).
  - Bỏ so với plan: không thêm lý do `"match_server"` vào `RankedRules`, vì trên server trận `PvpQueue` không bao giờ tới `canQueue`. Không dùng `SetTeleportGui`.
  - Test: `PvpMatchmaking.spec`, thêm test `Telemetry` và `Config`. 559 test pass.
  - **Đã thử trong Studio:**
    - Sau 8 giây màn hình chuyển sang "on all servers", thời gian chờ không bị đặt lại.
    - Thêm đối thủ giả gần điểm: lượt ghép tạo trận, màn hình báo "Match found", funnel ghi Matched, teleport mang theo mã vé.
    - Server trận PVP giả thiếu đối thủ: sau 30 giây ghi `XServer arrival_timeout` và đưa người chơi về kèm `requeue`; client mở màn hàng chờ kèm lời báo.
  - **Chưa kiểm được trong Studio:** phiên Play dựng lại sau teleport chạy một bản code cũ, nên chưa thấy `joinWhenLoaded` tự vào hàng sau khi về. Màn chờ của server trận (`showArrival`) cũng chỉ hiện khi vào server trận thật.
  - **Test thủ công** (sau khi publish, hai tài khoản thật ở hai server khác nhau, cả hai đã xong tutorial và đủ level):
    1. Cả hai bấm Ranked. Sau khoảng 8 giây hai màn chuyển sang "on all servers", rồi "Match found", rồi teleport. Trên server trận thấy "Waiting for your opponent…", sau đó trận ranked bắt đầu.
    2. Chơi hết trận: điểm rank đổi đúng, và `PvpPairs` tính cặp (trận thứ ba trong ngày là "unrated").
    3. Queue again: về server công khai và màn hàng chờ tự mở, vào hàng được ngay. Menu: về server công khai, thấy menu.
    4. Bấm Cancel đúng lúc vừa được ghép: vẫn được đưa vào trận.
    5. Một người đóng game trong lúc teleport: người kia sau 30 giây về lobby với lời báo, và không mất điểm.
    6. Thoát giữa trận trên server trận: bị tính thua như M27.
    7. Server VIP: nút Ranked vẫn khóa.
    8. Xem trên Analytics: `PvpQueueWait` `matched_global`, `XServer`, funnel `PvpQueue` đủ 4 bước cho trận liên server.

Analytics thêm:
- `PvpQueueWait` có thêm cách kết thúc `matched_global`.
- Sự kiện `XServer` với trường `teleport_fail` hoặc `arrival_timeout`.
- Funnel `PvpQueue` giữ nguyên các bước.

## Rủi ro

| Rủi ro | Cách xử lý |
|---|---|
| Teleport chậm hoặc hỏng (nhất là mobile) | Thử lại theo skill; hết giờ chờ 30 giây; không trừ điểm khi trận chưa bắt đầu |
| ProfileStore chờ server cũ nhả khóa lâu | Hết giờ chờ tính cả lúc nạp dữ liệu. Cần đo trên server thật |
| Hàng chờ chung vẫn vắng khi ít CCU | Bot luyện tập và mời bạn vẫn còn sau `QUEUE_OFFER_SECONDS` |
| Không thử được teleport trong Studio | Phần thuần có Lune; vai trò server trận có lệnh debug; luồng thật thử sau publish |

## Câu hỏi mở

| # | Câu hỏi | Chốt |
|---|---|---|
| 1 | M29 trước đây giao cho teammate, và BQ chốt "chỉ làm khi số liệu cho thấy cần". Bây giờ làm luôn, và ai làm? | ✅ Làm luôn, trong các session này, bắt đầu từ M37 |
| 2 | Server trận dùng cùng place hay một place riêng? | ✅ **Cùng place**: không phải publish thêm place, code chọn vai trò bằng `PrivateServerId` |
| 3 | Ghép trong server trước rồi mới lên hàng chờ chung, hay lên hàng chờ chung ngay? | ✅ **Trong server trước 8 giây**: giữ nguyên M27, không teleport khi ghép được tại chỗ |
| 4 | Sau trận về lại đúng server cũ (`ServerInstanceId`; server đầy thì sang server khác) hay để Roblox chọn server công khai? | ✅ **Để Roblox chọn**: đơn giản hơn, server cũ có thể đã đầy |
| 5 | Có làm M40 (custom matchmaking gom người gần rank) không? Nó chiếm 1 trong 2 tín hiệu tùy chỉnh, và có thể chia người chơi solo/Co-op ra các server khác nhau | ✅ Chưa làm; xem lại khi có số liệu |
| 6 | Mời Duel một người bạn đang ở server khác? | ✅ Ngoài phạm vi. Module dùng được cho việc này sau (một nhóm có sẵn 2 người, không cần `group`) |
