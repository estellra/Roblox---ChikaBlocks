# Storyboard Trailer Trang Game ChikaBlocks (40s · 16:9)

Video giới thiệu đăng trực tiếp lên **trang game Roblox (Experience Page)**. Đọc kèm [VIDEO_PROMO_LESSONS.md](VIDEO_PROMO_LESSONS.md) và [VIDEO_SHORT_IDEAS.md](VIDEO_SHORT_IDEAS.md): mọi quy tắc quay 60 FPS, kiểm tra trực quan, chống dữ liệu test, âm thanh và Concat vẫn bắt buộc.

---

## 1. Thông số & định hướng

| Hạng mục | Chốt phương án |
|---|---|
| Vị trí đăng | Trang game Roblox (Storefront Trailer) |
| Khung hình & FPS | **Ngang 16:9** (`1920×1080`, 60 FPS, quay `dxcam` crop sát UI) |
| Thời lượng | **~40 giây** (nằm gọn trong mục tiêu 30–45s) |
| Cấu trúc cảm xúc | Đã tay (Solo) → Vui cùng bạn (Co-op) → Căng thẳng (PVP) → Fake-out Endcard → Bí ẩn (ARG) |
| Ngôn ngữ & giọng điệu | Caption tiếng Anh, viết thường, ngắn gọn kiểu indie dev. Xem **tắt tiếng vẫn hiểu đủ 3 mode** |
| Âm thanh | Không voiceover. Dùng BGM & SFX gốc (`D:\TikTok\ChikaBlocksSounds\`) |
| Tên bot hiển thị | Co-op: **`MochiKuma`** (danh sách mời thêm `YuzuTea`, `KokoBlocks`, `PeachyBun`) · PVP: **`YuzuTea`** |
| Thư mục project dự kiến | `D:\TikTok\ChikaBlock_Promo\trailer_game_page\` *(tạo mới, không đụng các project cũ)* |

### Nguyên tắc ARG trong trailer (chống spoil & chống clickbait)
- **Không quay cảnh chỉnh Settings / kéo Music về `0`**, không quay cảnh nhập code `HELLO`: vì các cơ chế này cần điều kiện mở khóa trước đó; người mới vào thử mà chưa hiện gì sẽ nghĩ game clickbait.
- **Chỉ cho thấy hiện tượng thật của Ch01–Ch02**, không lộ cách kích hoạt: `MascotSad`, Liminal Lobby phai màu, bóng mờ & toast Co-op `■■■ is waiting for someone...`, và câu Echo `"Turning it won't make it fit..."`.
- **Cấm tuyệt đối:** Không đụng Ch03–05, Ending, Block Rain, Pacifist, tên River; không đóng khung `■■■` là "hacker"; không jumpscare.

---

## 2. Storyboard chi tiết (40.0s)

Font caption: `Arial Rounded MT Bold` (`ARLRDBD.TTF`), chữ tối `#4e3d4a` viền trắng `#ffffff` (không nền thẻ, không đổ bóng) cho phần gameplay sáng; chữ trắng sạch cho phần ARG/Endcard tối. **Tuyệt đối không dùng ký tự `·`** (dùng `-` hoặc `/`).

| Thời gian | Phần | Hình ảnh (16:9) | Caption | Âm thanh | Ghi chú dựng |
|---|---|---|---|---|---|
| **0:00–0:03** | **Hook (Solo)** | Khung 0 đã có chuyển động: bàn 8×8 gần đầy, khối đang kéo giữa chừng → thả 1 phát xóa đồng thời hàng + cột (`Board Clear` / `Combo x3`). | **`one piece. watch.`** *(0:00–0:02)* | `main_bgm` vào ngay `0.0s`, `pick` 0.0s, `place`, `clear` + `combo` + `boardClear` | Không logo, không menu, không fade-in. Cú xóa đầu tiên trước `1.5s`. |
| **0:03–0:10** | **Mode 1: Solo** | 2 nhịp cắt gọn:<br>• `0:03–0:06`: Khối dài nằm ngang không vừa chỗ nào → dùng **1 lượt xoay miễn phí**, cắm lọt khe xóa 2 cột.<br>• `0:06–0:10`: Cú nối combo lớn dọn sạch bàn, điểm nhảy vượt highscore. | **`solo - clear it or get stuck.`** *(0:03.5–0:06.5)* | `rotate`, `place`, `clear`, `combo` | Kéo khối mượt 1:1, không teleport. Không quay màn mua Robux. |
| **0:10–0:18.5** | **Mode 2: Co-op** | • `0:10–0:12`: Màn Co-op Invite (`MochiKuma`, `YuzuTea`, `KokoBlocks`, `PeachyBun`), tay bấm **`Invite` → `Invited`**.<br>• `0:12–0:18.5`: Vào bàn 16:9 thấy rõ 2 khối mình + 2 khối `MochiKuma`. Mình đặt chừa 1 khe → bóng tím `MochiKuma` lấp nổ hàng → hai bên thả xen kẽ nối `Combo x2 → x3`, `TEAM SCORE` nhảy mạnh. | **`co-op - one board, two players.`** *(0:11.5–0:14.5)* | `click`, `invite`, `matchFound`, `pick`, `place`, `partnerPlace`, `clear`, `combo` | Không có `Player 1`, `In tutorial`, `Joining...`. Bàn tay chỉ bám lúc mình kéo khối, không hiện lúc partner đặt. |
| **0:18.5–0:27.5** | **Mode 3: PVP Ranked** | • `0:18.5–0:19.5`: Màn VS `You` vs `YuzuTea` (`1.0s`).<br>• `0:19.5–0:24.5`: Khung ngang 16:9 thấy đồng thời cả 2 bàn. Xóa ≥ 2 hàng đẩy cột rác sang `YuzuTea` → `YuzuTea` phản đòn (`+1 garbage from YuzuTea`).<br>• `0:24.5–0:27.5`: Cắt nhanh `0:05 → 0:00`, combo lật kèo → màn kết quả **`You win!`** + `Bronze +24`. | **`1v1 ranked - send junk. climb.`** *(0:20.0–0:23.0)* | Cắt sang `pvp_bgm` ở `0:18.5` + `matchFound`, `garbageSend`, `garbageHit`, `tick` (3 nhịp cuối), `win` | Tỉ số sát nút (chênh < 15%). Khung ngang 16:9 không cần chia đôi dọc. |
| **0:27.5–0:29.5** | **Fake-out Endcard** | Màn menu/endcard pastel sáng, bầu trời xanh, mascot cười tươi + Logo `ChikaBlocks`. Giữ bình thường `1.8s` như thể video đã hết. | **`just a cute block puzzle.`** | `pvp_bgm` đang vui → **cắt cụt hoàn toàn ở `0:29.3`** | Tạo cảm giác tưởng đã kết thúc trailer. |
| **0:29.5–0:31.0** | **ARG — Match-cut** | Ngay tại khung menu đó: màu **phai đi như ảnh cũ**, các khối trên trời đứng yên, mascot đổi sang **`MascotSad`** (mất nụ cười). | *(không caption)* | Im lặng `0.3s` rồi tiếng gió nhẹ | Cắt cứng đúng khung (match-cut) để người xem tắt tiếng vẫn khựng lại. |
| **0:31.0–0:32.3** | **ARG — Flash 1 (Liminal Lobby)** | Màn **Liminal Lobby** phai màu, nút bấm bị thiếu/sai chỗ, các mẩu giấy ghi chú rải rác trên màn hình. | *(không caption)* | Tiếng gió nhẹ | Chỉ lướt qua hiện tượng, không mở ghi chú #11+, không lộ cách vào. |
| **0:32.3–0:34.3** | **ARG — Flash 2 (Co-op AFK Toast)** | • `0:32.3–0:32.8`: Toàn cảnh bàn Co-op đứng yên, bóng khối mờ của Echo tự hiện trên bàn.<br>• `0:32.8–0:34.3`: Ngay lúc toast góc trên bật ra (**`■■■ is waiting for someone...`** hoặc **`■■■ placed a block.`**), **zoom thẳng 190–210% khóa vào vùng toast + vignette tối mờ xung quanh**. | *(không caption đè lên)* | Âm nền tối nhẹ / im lặng đúng khung zoom | Giữ đủ `1.5s` sau khi zoom để người xem (kể cả trên điện thoại) đọc trọn dòng toast `■■■`. |
| **0:34.3–0:36.3** | **ARG — Flash 3 (Echo Line)** | Bàn chơi tối nhẹ, trống trải, giữa bàn hiện dòng chữ trắng thật của game: **`"Turning it won't make it fit..."`** | *(để chữ game tự nói)* | **Im lặng hoàn toàn** | Gợi mở tinh tế đúng câu Ch01 (Rotate Secret) mà không spoil cách làm. |
| **0:36.3–0:40.0** | **Endcard tối** | Nền tối trầm (tông tím tối của ARG) + Logo `ChikaBlocks` sạch sẽ. | **`maybe there's more to this game than just a block puzzle...`** | Tiếng gió rất nhỏ mờ dần về `0` | Giữ đủ `3.7s` để người xem đọc hết câu và bấm nút Play. |

---

## 3. Danh sách cảnh cần quay (Shot List 16:9 @ 60 FPS)

Tất cả quay bằng `dxcam` (`D:\TikTok\ChikaBlock_Promo\start_60fps_recorder.bat`) qua IPC (`capture_ipc\cmd.json`), tuyệt đối không dùng `video_capture` của Studio MCP.

### Đổi code tạm trước khi quay *(nhớ `git checkout` trả sạch sau khi quay xong)*
| File | Đổi tạm | Mục đích |
|---|---|---|
| `src/shared/PvpTutorial.luau:184` | `BLOCKY_NAME = "YuzuTea"` | Tên bot PVP tự nhiên |
| `src/server/Services/CoopService.luau:694` | `newBot("CoopBot", "MochiKuma")` | Tên bot Co-op tự nhiên |
| `src/server/Services/PvpService.luau:56` | Tăng `BOT_RATE` (`0.9–1.2`) | Trận PVP sát điểm (< 15%) |
| *(nếu quay PVP nhiều take trong ngày)* | Đổi tạm `BOT_FIRST_USER_ID` | Tránh `PairLimits` đánh dấu `Unrated`, sau khi quay trả về `-8001` |

### 6 Take cần quay liền mạch
1. **Take 1 — Solo (Hook + Rotate + Highscore):**
   - Vào ván: `ChikaDebug "play normal"`.
   - Kéo khối mượt 1:1 (`DragController.pick` → `movePointer` theo `RenderStepped` → `drop`). Quay 1 cú xóa chéo hàng+cột (`Board Clear` / `Combo x3`), 1 tình huống dùng 1 lượt xoay miễn phí cứu ván, và 1 cú combo vượt highscore.
2. **Take 2 — Co-op Invite + Gameplay:**
   - Màn mời: dựng `CoopView` thật với 4 tên tự nhiên (`MochiKuma`, `YuzuTea`, `KokoBlocks`, `PeachyBun`), bấm `Invite → Invited` cho `MochiKuma`.
   - Vào ván với bot: `ChikaServerDebug "coopbot" nil 0.9`. Quay đoạn mình đặt chừa khe để bóng tím `MochiKuma` lấp nổ hàng và 2 bên nối `Combo x2 → x3`.
3. **Take 3 — PVP Ranked (ngang 16:9 full):**
   - Đưa bot vào hàng chờ: `ChikaServerDebug "pvpbot" nil 995 "queue"` → `ChikaDebug "queue open"`.
   - Quay trọn 1 mạch từ màn VS → trận đấu (có gửi rác, có nhận `+1 garbage from YuzuTea`, nếu bot chưa gửi dùng `ChikaServerDebug "pvp" nil 1 "garbage"`) → 5 giây cuối lật kèo → màn `You win!`.
4. **Take 4 — Menu sáng & Match-cut `MascotSad` + Liminal Lobby:**
   - Quay 3s màn menu sáng bình thường (cùng vị trí khung hình).
   - Bật trạng thái im lặng / `MascotSad` (`ChikaServerDebug "arg" nil nil "chapter 2"` + `ChikaDebug "volume" "music" 0` trong hậu trường, **chỉ quay màn Menu đã đổi sang `MascotSad`**, không quay cửa sổ Settings).
   - Vào Liminal Lobby (`ChikaDebug "lobby" "door"`) quay 3s toàn cảnh phai màu + các mẩu giấy rải rác (không mở ghi chú #11+).
5. **Take 5 — Co-op AFK Toast (`■■■ is waiting for someone...`):**
   - Ở trạng thái đã mở Ch02 (`ChikaServerDebug "arg" nil nil "chapter 2"`), vào phòng Co-op với bot và cho bot đứng yên (`ChikaServerDebug "coopbot" nil nil "afk"`), không đặt khối để The Third Player kích hoạt (hoặc dùng hook debug tương ứng) → quay dư thêm 1–2s sau khi toast góc trên bật ra để dựng cú zoom 200% + vignette.
6. **Take 6 — Echo Line (`"Turning it won't make it fit..."`):**
   - Đưa ARG về Ch01 (`ChikaServerDebug "arg" nil nil "reset"`), vào ván Solo, kích hoạt hiệu ứng Rotate Secret (`ChikaServerDebug "arg" nil nil "show rotate"` hoặc `"turn 22"`) để bàn tối nhẹ và dòng chữ trắng `"Turning it won't make it fit..."` hiện sạch sẽ giữa bàn.

---

## 4. Checklist dựng Concat & kiểm tra

- **Thư mục dự án:** `D:\TikTok\ChikaBlock_Promo\trailer_game_page\` (đủ cả `project.concat` và `concat.json`).
- **Đơn vị thời gian Concat:** `705,600,000` ticks/giây.
- **Lane âm thanh:** Bắt buộc đặt mã `t<số nguyên>` (`t1`, `t2`...), **không** để 2 SFX chồng nhau trên cùng 1 lane; cắt sạch BGM tại `0:29.3`.
- **Kiểm tra trực quan (`read_file` contact sheet + `preview_frame`):**
  - `actual_fps` từng clip đạt ~57–60 FPS.
  - Không dính frame cũ đầu clip (DXGI), không khung trắng, không tên dummy (`Player 1`), không thanh icon đen Roblox góc trên trái.
  - Flash 2 zoom vào toast `■■■ is waiting for someone...` đọc rõ ràng, sắc nét, không bị mờ vỡ chữ.
  - Không tự ý xuất MP4 cho tới khi người dùng duyệt xong trong Concat GUI.
