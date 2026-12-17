# Giai đoạn 4: Cosmetic

> Mới làm phần đầu: **skin cho khối** và tủ đồ, đã code và thử trong Studio (2026-12-03). Ngày 2026-12-04 thay skin mèo "Block Cats" bằng ba skin **Gem**, **Plush**, **Sketch**, xem [Đổi bộ skin](#đổi-bộ-skin-2026-12-04). Shop, theme bảng, hiệu ứng combo và SFX chưa làm. Chưa publish.

## Bối cảnh

- Trước giai đoạn này khối chỉ có một kiểu vẽ (màu pastel, viền đậm, đốm sáng), nằm trong `Views/Block.luau`; màu lấy từ `Theme`.
- Dữ liệu người chơi chưa có chỗ lưu đồ cosmetic; menu chưa có nơi chọn.
- Tranh mẫu: [mockups/skins](mockups/skins) (thẻ màu và bảng chơi PC / điện thoại của từng skin). Hình thật vẽ bằng `assets/block_skins/blocky.py`, ra `assets/block_skins/<skin>/` (`atlas.png`, `manifest.json`, `preview.png`).

## Quyết định đã chốt

1. **Ba skin, màu theo `Theme`:** mỗi skin vẽ 8 màu khối đúng bảng màu của game. Màu 9 (rác PVP) là bản xám: Gem là viên đá không lấp lánh, Plush thêu chữ X thay tim, Sketch gạch chéo dày hơn. (Bản đầu là skin mèo, đã gỡ vì nhìn gây cảm giác "uncanny".)
2. **Skin miễn phí cho tất cả**, `classic` vẫn là mặc định. Cấu trúc sở hữu đã sẵn cho shop sau này.
3. **PVP hiện skin của đối thủ** trên bảng đối thủ (server đặt attribute trên `Player`). **Co-op dùng bảng chung, mỗi người thấy theo skin của mình.**
4. **Tủ đồ** làm theo kiểu panel có sẵn, không vẽ mockup.

Ngoài phạm vi: shop, mua bằng Robux, theme bảng, VFX/SFX combo. Không chuyển sang StyleSheets; vẫn dùng token trong `Theme.luau`.

## Kiến trúc

| File | Mới? | Vai trò |
|---|---|---|
| `src/shared/Cosmetics.luau` | Mới | Danh mục (slot, id, tên, nguồn `free` / `level` / `product`) và luật được mặc. Luau thuần, server, client và Lune dùng chung |
| `src/server/Services/CosmeticService.luau` | Mới | Nhận `EquipCosmetic`, kiểm tra, lưu, gửi lại Profile, đặt attribute `BlockSkin` |
| `src/client/Cosmetics/BlockSkins.luau` | Mới | Hình của từng skin ảnh (asset id, ô trong atlas, tỉ lệ mặt, màu viền) và skin đang mặc |
| `src/client/Controllers/CosmeticController.luau`, `Views/WardrobeView.luau` | Mới | Áp skin theo Profile, màn Tủ đồ, tải trước atlas |
| `src/client/Views/Block.luau` | Sửa | Vẽ khối kiểu cũ hoặc kiểu ảnh; thêm `repaint`, `flash`, `accent` |
| `BoardView`, `OpponentBoardView`, `PvpRunController` | Sửa | Hiệu ứng xóa hàng qua `Block`; bảng đối thủ vẽ theo skin của họ |
| `MenuView`, `MenuController` | Sửa | Nút "Wardrobe" cạnh Leaderboard |
| `PlayerData`, `GameService`, `Net`, `Validate`, `DebugService`, `DebugController` | Sửa | Trường dữ liệu mới, remote mới, `Validate.string`, lệnh debug |

### Dữ liệu và remote

- `cosmetics = { owned = {}, equipped = {} }`. `owned` chỉ ghi id của món **không** miễn phí; `equipped` là slot → id. Không cần migration: `Reconcile` thêm trường rỗng, và rỗng nghĩa là `classic`. Nằm trong profile của người chơi nên công cụ xóa dữ liệu hiện có xóa luôn.
- Id đã lưu trong dữ liệu người chơi: **không dùng lại một id cho món khác**. Id không còn trong danh mục thì tự về mặc định.
- `EquipCosmetic(slot, id)`: giới hạn tần suất (5 lần / 5 giây), kiểm tra kiểu và độ dài chuỗi, rồi `Cosmetics.canEquip` (id có thật, đúng slot, miễn phí hoặc đã sở hữu). Sai thì bỏ qua, không trả lời. Đúng thì lưu, đặt attribute và gửi lại Profile.
- Client chỉ đổi hình khi nhận Profile mới, không tự đoán trước.
- Attribute `BlockSkin` được đặt khi người chơi vào (chờ dữ liệu tối đa 60 giây) và mỗi lần đổi. Chưa có thì coi là `classic`; bot PVP luôn là `classic`.

### Vẽ khối

- Mỗi skin là **một atlas** (một asset id). Mỗi khối chọn ô bằng `ImageRectOffset` / `ImageRectSize`.
- Ảnh mặt to `faceScale` lần khối: Gem và Plush ≈ 1,03 (vừa ô), Sketch ≈ 1,18 vì nét vẽ thừa ở góc tràn ra ngoài. Khung khối trong suốt, không viền, không đốm sáng.
- **Tải khi cần:** atlas của một skin chỉ được tải khi có khối đầu tiên vẽ bằng skin đó (skin đang mặc, bảng đối thủ, hoặc thẻ trong tủ đồ). Thẻ xem trước trong tủ đồ chỉ dựng khi mở tủ lần đầu.
- **Ảnh hỏng thì vẽ classic:** atlas tải lỗi (`Failure`) hoặc quá lâu (`TimedOut`) thì skin đó vẽ kiểu classic tới hết phiên, kèm cảnh báo trong Output. `PreloadAsync` phải nhận `ImageLabel` đang hiện ảnh: đưa chuỗi id thì luôn `Failure`, kể cả với ảnh tốt.
- Khi xóa hàng, ô nháy trắng như trước. Viền nhấn (nước của bạn chơi trong Co-op) vẫn hiện rồi mờ hẳn đi vì skin ảnh không có viền riêng.
- Đổi skin thì các khối đã vẽ (khối trôi ở menu, bảng của ván trước) được vẽ lại ngay.
- Không đổi: ô đích hồng của tutorial và các ô xám ở cột IN của PVP (là chỉ báo, không phải khối).

### Tủ đồ

- Menu → "Wardrobe" (màn ngắn, bốn nút một hàng: "Skins"). Có tab theo slot (hiện chỉ "Blocks"), mỗi thẻ xem trước 3 khối của skin, nút "Use" / "In use".
- Đóng bằng X, Esc, Backspace hoặc nút B tay cầm; mở bằng tay cầm thì thẻ đầu được chọn sẵn.
- Chữ trên màn là tiếng Anh như phần còn lại của game (đổi 2026-12-03; bản đầu là tiếng Việt).
- Debug (chỉ Studio): `wardrobe [open|close|equip <id>]`.

### Thêm một skin mới

1. Thêm một hàm vẽ vào `assets/block_skins/blocky.py` (mục `SKINS`: hàm vẽ, lề quanh khối, màu viền nhấn) và chạy `python -I assets/block_skins/blocky.py assets/block_skins`. Atlas tối đa 1024×1024, đủ 9 màu.
2. Upload `atlas.png`, rồi chạy lại script kèm `<skin>=<asset id>`: nó in sẵn mục để dán vào `BlockSkins.images`.
3. Thêm món vào `Cosmetics.ITEMS`.
4. Chạy test: thiếu ô cho màu nào, thiếu hình hay sai slot đều báo lỗi.

Gỡ một skin: xóa món khỏi `Cosmetics.ITEMS` và `BlockSkins.images`, ghi id vào dòng "Retired" trong `Cosmetics.luau`. Ai đang mặc sẽ tự về `classic`.

### Upload ảnh

`upload_image` của Studio MCP chỉ nhận URL `http/https`, không nhận đường dẫn máy. Phục vụ thư mục `assets/block_skins` qua HTTP trên `127.0.0.1` (`python -I -m http.server`) rồi upload.

| Skin | Asset id |
|---|---|
| Gem | `87646705664316` |
| Plush | `76114008041887` |
| Sketch | `120641032675344` |

Atlas mèo cũ (`114012196607284`) vẫn còn trên Roblox nhưng không còn được dùng.

## Kết quả

### Test

- `lune run tests/run.luau`: **525 pass, 0 fail**. Mới: `tests/Cosmetics.spec.luau` (danh mục hợp lệ; từ chối id lạ, sai slot, sai kiểu, món chưa sở hữu; id cũ về mặc định; mọi skin ảnh đủ 9 màu và nằm trong 1024 px), thêm test cho `Validate.string` và template dữ liệu.
- `stylua --check src tests`: sạch. `selene src`: 0 lỗi, 2 cảnh báo có sẵn ở `MenuView.luau`. `rojo build`: được.

### Studio (skin mèo, 2026-12-03)

- Server từ chối tham số sai; đổi skin thì Profile và attribute đổi theo; còn nguyên sau khi chạy lại.
- Màn máy tính (1276×584): mở tủ đồ, bấm nút dùng skin và đóng bằng chuột thật; khối ở menu vẽ lại theo cả hai chiều.
- Solo (bảng, khay, khối đang cầm, Game Over), Co-op với `coopbot` (theo skin của mình), PVP với bot (mèo của mình, mèo ngủ là rác, bảng bot là `classic`, màn kết quả).
- Bảng đối thủ vẽ mèo khi đối thủ mặc mèo dù mình đang mặc `classic` (thử bằng một bảng dựng tạm, vì bot không có attribute).
- Điện thoại dọc (401×777): menu, tủ đồ, tutorial solo bài 1–2, tutorial Co-op, tutorial PVP bài 1 và 3. Ở chế độ giả lập này chuột của MCP không tới game nên thao tác qua lệnh debug.
- Output: không có lỗi từ phần này (chỉ có cảnh báo `ContentId 203785492` đã có từ trước).

### Chưa kiểm được

Xem [Test thủ công](#test-thủ-công).

### Ghi nhận

- Sau khi đổi sang tiếng Anh: đã xem lại menu và tủ đồ trên iPhone 17 Pro ngang (giả lập); các màn khác chưa xem lại.
- Ảnh không tải được (ví dụ bị gỡ do kiểm duyệt) thì khối skin ảnh **vô hình**. Đã sửa 2026-12-04: skin đó vẽ kiểu classic.
- Dữ liệu `PlayerData_Dev` của tài khoản thử đã đổi do chơi thử; skin để lại là `classic`.

## Đổi bộ skin (2026-12-04)

- Gỡ skin mèo `meoKhoi` (script, atlas, mockup); id ghi là đã bỏ, không dùng lại. Ai đang mặc tự về `classic` (có test).
- Thêm Gem, Plush, Sketch (miễn phí). Tủ đồ có 4 thẻ trong lưới cuộn.
- Bỏ đoạn tải trước mọi atlas lúc vào game; thêm tải khi cần và vẽ classic khi ảnh hỏng (xem [Vẽ khối](#vẽ-khối)).
- `lune run tests/run.luau`: **525 pass, 0 fail**. `stylua --check`: sạch. `selene src`: 0 lỗi, 2 cảnh báo có sẵn. `rojo build`: được.
- Studio, PC (1348×620): trước khi mở tủ đồ không có atlas skin nào được tải; mở tủ thì đủ 3 skin. Đổi giữa Gem / Plush / Sketch giữa ván, khối trên bảng và khay vẽ lại ngay. PVP với bot (Sketch): rác PVP hiện bản xám gạch dày, bảng bot là `classic`.
- Studio, iPhone 17 Pro dọc (401×777): ván solo với cả 3 skin, khối nhìn rõ ở ô nhỏ.
- Vẽ classic khi ảnh hỏng: đã thấy chạy thật (lần đầu, khi còn đưa chuỗi id vào `PreloadAsync`, cả 3 skin rơi về classic kèm cảnh báo, game không lỗi). `ImageLabel` với id không tồn tại trả `Failure` như mong đợi.
- Chưa thử: viền nhấn Co-op trên 3 skin mới.
- Dữ liệu `PlayerData_Dev` của tài khoản thử: skin để lại là `classic`.

## Test thủ công

Sau khi publish, một lượt với hai tài khoản và thiết bị thật:

- Đổi skin, thoát, vào lại (kể cả vào server khác): vẫn đúng skin, hình của skin hiện trên server thật.
- PVP (Duel, Ranked, đấu lại): mỗi người thấy bảng đối thủ đúng skin của đối thủ.
- Co-op: mỗi người thấy bảng chung theo skin của mình; viền nhấn nước của bạn chơi nhìn được trên cả Gem, Plush và Sketch.
- Tay cầm: tới nút "Wardrobe" trong menu, chọn thẻ, "Use", đóng bằng B.
- Điện thoại thật: chạm nút trong tủ đồ; ánh lấp lánh của Gem, tim của Plush và gạch chéo của Sketch còn nhìn ra ở cỡ ô nhỏ.
