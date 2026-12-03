# Giai đoạn 4: Cosmetic

> Mới làm phần đầu: **skin cho khối** (skin "Block Cats") và tủ đồ, đã code và thử trong Studio (2026-12-03), xem [Kết quả](#kết-quả). Shop, theme bảng, hiệu ứng combo và SFX chưa làm. Chưa publish.

## Bối cảnh

- Trước giai đoạn này khối chỉ có một kiểu vẽ (màu pastel, viền đậm, đốm sáng), nằm trong `Views/Block.luau`; màu lấy từ `Theme`.
- Dữ liệu người chơi chưa có chỗ lưu đồ cosmetic; menu chưa có nơi chọn.
- Tranh mẫu: [mockups/skins](mockups/skins). Hình thật vẽ bằng `assets/block_skins/meo_khoi.py`, ra `assets/block_skins/meo_khoi/` (`atlas.png`, `manifest.json`, `preview.png`).

## Quyết định đã chốt

1. **Mỗi màu khối là một con mèo:** 1 vàng cam, 2 tam thể xanh, 3 Xiêm, 4 xanh lá lông xù, 5 hồng đeo nơ, 6 tím, 7 xám vằn, 8 đen, 9 mèo xám đang ngủ (hàng rác PVP).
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

- Cả bộ mèo là **một atlas** (một asset id, `rbxassetid://114012196607284`). Mỗi khối chọn ô bằng `ImageRectOffset` / `ImageRectSize`.
- Ảnh mặt to **1,25 lần** khối: tai, ria và bóng đổ tràn ra ngoài ô. Khung khối trong suốt, không viền, không đốm sáng.
- Khi xóa hàng, ô nháy trắng như trước. Viền nhấn (nước của bạn chơi trong Co-op) vẫn hiện rồi mờ hẳn đi vì skin ảnh không có viền riêng.
- Đổi skin thì các khối đã vẽ (khối trôi ở menu, bảng của ván trước) được vẽ lại ngay.
- Không đổi: ô đích hồng của tutorial và các ô xám ở cột IN của PVP (là chỉ báo, không phải khối).

### Tủ đồ

- Menu → "Wardrobe" (màn ngắn, bốn nút một hàng: "Skins"). Có tab theo slot (hiện chỉ "Blocks"), mỗi thẻ xem trước 3 khối của skin, nút "Use" / "In use".
- Đóng bằng X, Esc, Backspace hoặc nút B tay cầm; mở bằng tay cầm thì thẻ đầu được chọn sẵn.
- Chữ trên màn là tiếng Anh như phần còn lại của game (đổi 2026-12-03; bản đầu là tiếng Việt).
- Debug (chỉ Studio): `wardrobe [open|close|equip <id>]`.

### Thêm một skin mới

1. Vẽ atlas tối đa 1024×1024 có đủ 9 màu, upload, thêm mục vào `BlockSkins.images`.
2. Thêm món vào `Cosmetics.ITEMS`.
3. Chạy test: thiếu ô cho màu nào, thiếu hình hay sai slot đều báo lỗi.

### Upload ảnh

`upload_image` của Studio MCP chỉ nhận URL `http/https`, không nhận đường dẫn máy. Đã phục vụ riêng `atlas.png` qua HTTP trên `127.0.0.1` rồi upload. Ảnh tải được trong Studio.

## Kết quả

### Test

- `lune run tests/run.luau`: **525 pass, 0 fail**. Mới: `tests/Cosmetics.spec.luau` (danh mục hợp lệ; từ chối id lạ, sai slot, sai kiểu, món chưa sở hữu; id cũ về mặc định; mọi skin ảnh đủ 9 màu và nằm trong 1024 px), thêm test cho `Validate.string` và template dữ liệu.
- `stylua --check src tests`: sạch. `selene src`: 0 lỗi, 2 cảnh báo có sẵn ở `MenuView.luau`. `rojo build`: được.

### Studio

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
- Ảnh không tải được (ví dụ bị gỡ do kiểm duyệt) thì khối skin ảnh **vô hình**, chưa có phương án dự phòng.
- Dữ liệu `PlayerData_Dev` của tài khoản thử đã đổi do chơi thử; skin để lại là `classic`.

## Test thủ công

Sau khi publish, một lượt với hai tài khoản và thiết bị thật:

- Đổi skin, thoát, vào lại (kể cả vào server khác): vẫn đúng skin, hình mèo hiện trên server thật.
- PVP (Duel, Ranked, đấu lại): mỗi người thấy bảng đối thủ đúng skin của đối thủ.
- Co-op: mỗi người thấy bảng chung theo skin của mình; viền nhấn nước của bạn chơi nhìn được trên mặt mèo.
- Tay cầm: tới nút "Wardrobe" trong menu, chọn thẻ, "Use", đóng bằng B.
- Điện thoại thật: chạm nút trong tủ đồ; mèo nhìn rõ ở cỡ ô nhỏ.
