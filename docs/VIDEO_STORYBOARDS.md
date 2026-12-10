   # Storyboard 3 video promo ngắn (15–20s): Skins, Co-op, PVP

Cho TikTok, YouTube Shorts, Facebook Reels và Instagram Reels. Đọc kèm [VIDEO_PROMO_LESSONS.md](VIDEO_PROMO_LESSONS.md): mọi quy tắc trong đó vẫn bắt buộc.

## 1. Những gì đã chốt

| Chủ đề | Quyết định |
|---|---|
| Ngôn ngữ | Caption tiếng Anh, một bản dùng cho cả 4 nền tảng |
| Âm thanh | Không voiceover. Chỉ caption + BGM và SFX gốc của game (`D:\TikTok\ChikaBlocksSounds\`) |
| Kiểu hook | Indie dev POV: caption ngôi thứ nhất, viết thường, không hype |
| Người chơi thứ 2 | Bot của game, đổi tên tạm khi quay: Co-op là **MochiKuma**, PVP là **YuzuTea** |
| Khung PVP | Quay màn ngang (có thẻ đối thủ), dựng chia đôi dọc: bảng mình trên, bảng đối thủ dưới |
| Kêu gọi cuối | Game đã public: "search ChikaBlocks on Roblox" |
| Người quay | Agent, bằng Studio + bộ quay 60 FPS `dxcam` (mục 6) |
| Thời lượng | Mỗi video khoảng 17s |

## 2. Quy tắc chung cho cả 3 video

### Giữ người xem trong 2 giây đầu
- **Khung 0 đã có chuyển động:** khối đang được kéo giữa chừng. Không logo, không màn đen, không menu, không fade-in.
- **Caption hook hiện ngay ở 0.0s**, cả câu cùng lúc (không gõ chữ từng ký tự), tắt ở 2.0s.
- **SFX đầu tiên trước 0.3s** (`03 pick` hoặc `22 garbageSend`), cú xóa hàng đầu tiên trước 1.5s.
- Cứ tối đa 2s phải có thứ gì thay đổi trên hình: cắt cảnh, xóa hàng, đổi skin, popup.
- **Cú đã nhất nằm ở khoảng 70% video (11–13s)**, không đặt ở đầu rồi để phần sau xẹp.
- **Kết thúc vòng lặp:** khung cuối cắt thẳng về một khung giống khung 0 (cùng skin, cùng kiểu khối đang kéo), để người xem không nhận ra video đã chạy lại. Không màn kết tĩnh dài quá 1.5s.

### Caption: ít chữ, để người xem nhìn game
- **Mỗi video chỉ có 2 lần chữ:** thẻ hook (0.0–2.0s) và thẻ kêu gọi ở 2s cuối. Ở giữa không có chữ nào: không caption giải thích, không chip tên skin, không mũi tên kèm chữ. Hình và SFX tự kể cơ chế.
- Thẻ hook: viết thường, ngôi thứ nhất, tối đa 6 chữ. Thẻ kêu gọi: một dòng duy nhất.
- Phần giải thích đã bỏ khỏi video (luật PVP, skin miễn phí...) đưa vào mô tả khi đăng (mục 7).
- Một từ khóa trong thẻ hook được tô màu (hồng `#d9668c` / `#ff6fa3` hoặc xanh `#5aa9ff`), phần còn lại màu chữ tối `#4e3d4a` **có viền trắng `#ffffff` (`stroke_width: 0.01`), bỏ nền thẻ trắng (`plate`), không đổ bóng** — đúng theo phong cách text người dùng đã chỉnh tay trong project Concat cũ `ChikaBlocks_60s_60fps`.
- Font tròn `Arial Rounded MT Bold`. **Không dùng ký tự `·`** (vỡ thành ô vuông với `ARLRDBD.TTF`); dùng `-` hoặc `/`. Tránh từ lẻ rớt xuống dòng.
- **Endcard cuối video (cập nhật 2026-12-07 cho Co-op):** Dùng trực tiếp `D:\TikTok\ChikaBlock_Promo\assets\card_10_endcard_clean.png` + dòng chữ `"Try it out on Roblox :D"` + hiệu ứng `Outro Dreamy` giống cuối video 60s cũ, thay vì quay lại gameplay cuối clip.

### Vùng an toàn khung 1080×1920 (chung cho 4 nền tảng)
| Vùng | Khoảng | Lý do |
|---|---|---|
| Trên | y 0–220 | Thanh tab/tìm kiếm của app |
| Dưới | y 1500–1920 | Tên kênh, mô tả, tên nhạc |
| Phải | x 960–1080 | Nút like, comment, share |

- **Caption đặt trong dải y 230–460**, x 80–940.
- **Bàn cờ 8×8 nằm gọn trong y 480–1450.** Khay khối được phép xuống tới y ~1650 (bị chữ mô tả che một phần cũng không sao), nhưng bàn cờ thì không được bị che.
- Che hoặc crop thanh icon đen của Roblox ở góc trên trái viewport.

### Âm thanh
- BGM: `main_bgm.mp3` (Skins, Co-op), `pvp_bgm.mp3` (PVP). Vào ngay ở 0.0s, không fade-in; nhỏ hơn SFX khoảng 6 dB.
- SFX đặt khớp đúng khung có hành động (bộ quay không ghi tiếng): `03 pick`, `04 place`, `07 clear`, `08 combo`, `09 boardClear`, `16 partnerPlace`, `17 invite`, `18 matchFound`, `21 tick`, `22 garbageSend`, `23 garbageHit`, `24 win`.
- Cuối video cắt nhạc đúng nhịp để vòng lặp không bị giật tiếng.

---

## 3. Video 1: Skins (Standard)

> **TẠM HOÃN (2026-12-07):** chưa quay video này, chờ người dùng tạo thêm skin mới. Khi có skin mới, cập nhật lại trước khi quay: danh sách skin ở đoạn 0–11s và ở màn Wardrobe (13–15s), cùng lệnh `wardrobe equip <id>` ở mục 6. Video Co-op và PVP vẫn quay bình thường.

**Ý tưởng:** cùng một ván chơi, cứ mỗi lần xóa hàng thì cả bàn đổi sang skin khác. Người xem thấy đủ 4 skin (Classic, Gem, Plush, Sketch) mà không cần ai giải thích.
**BGM:** `main_bgm.mp3`. **Dài:** 17s.

| Thời gian | Hình | Caption | Âm thanh | Ghi chú dựng |
|---|---|---|---|---|
| 0.0–2.0 | Skin **Classic**. Một hàng gần đầy, khối đang kéo giữa không trung, thả ở 0.8s, hàng nổ ở 0.9s. Ở 1.6s cắt đúng nhịp sang **Gem** | **couldn't pick one block style** | `pick` 0.0, `place` 0.8, `clear` 0.9 | Khung 0 là khối đang kéo, không phải bàn đứng yên. Bỏ khung trắng lúc đổi skin |
| 2.0–3.6 | Gem: kéo tiếp một khối, xóa 1 hàng | — | `place`, `clear` | |
| 3.6–5.8 | Đổi sang **Plush**. Xóa 2 hàng, popup linh vật "Combo x2" | — | `clear`, `combo` | |
| 5.8–8.0 | Đổi sang **Sketch**. Đặt khối, xoay 1 khối trong khay rồi đặt | — | `rotate`, `place` | |
| 8.0–11.0 | Montage nhanh: mỗi lần đặt khối là đổi skin một lần (4 lần, mỗi lần ~0.7s), bàn ngày càng đầy | — | `place` theo từng nhịp | Nhịp cắt bám beat của BGM |
| 11.0–13.0 | **Cú đã nhất:** một khối lấp chỗ trống, xóa 3 hàng cùng lúc, combo x3, điểm nhảy | — | `clear` + `combo` (lớp chồng) | Punch-in nhẹ 110% vào bàn cờ trong 0.3s |
| 13.0–15.0 | Màn Wardrobe trong menu: bấm lần lượt 4 skin, ô xem trước đổi theo | — | `click` mỗi lần bấm | |
| 15.0–17.0 | Quay lại ván chơi, skin Classic, khối đang kéo (giống khung 0) | **ChikaBlocks on Roblox** | `pick` | Khung cuối nối thẳng về khung 0 |

---

## 4. Video 2: Co-op *(cập nhật 2026-12-07 theo góp ý người dùng)*

**Ý tưởng:** Mở đầu bằng lời mời Co-op thật (tên tự nhiên, bấm Invite → Invited), chuyển cảnh mượt qua thẻ `"MochiKuma joined!"`, rồi vào ván chơi chung một bàn cờ — bàn tay hiển thị rõ nước bạn đang kéo khối mượt 1:1 đối lập với nước MochiKuma tự thả, nổi bật khoảnh khắc mình chừa khe MochiKuma lấp nổ hàng và cú nổ đôi liên hoàn. Kết bằng Endcard cũ của game.
**BGM:** `main_bgm.mp3`. **Dài:** ~17.4s.

| Thời gian | Hình | Caption | Âm thanh | Ghi chú dựng |
|---|---|---|---|---|
| 0.0–2.2 | **Màn Co-op Invite mở đầu:** danh sách tên tự nhiên (`MochiKuma`, `YuzuTea`, `KokoBlocks`, `PeachyBun`), bàn tay bấm **Invite** của MochiKuma → nút chuyển sang **Invited** | **one board, two players** (tô `"two"` hồng `#d9668c`, viền trắng `#ffffff`, không nền thẻ) | `click` 0.90, `invite` 0.96 | Không có `Player 1`, `In tutorial`, `Joining...`. Bàn tay rút ra sau khi bấm để chữ **Invited** rõ hoàn toàn |
| 2.2–3.6 | **Màn Filler chuyển cảnh (`coop_joined_card.png`):** thẻ Clay kem trên nền trời pastel *"MochiKuma joined! Sharing one 8x8 board together"* + `You` / `MochiKuma` + nút *"Starting Co-op..."* | — | `matchFound` 2.24, `open` 3.35 | Transition `blur-dissolve` vào, `push` sang gameplay |
| 3.6–5.6 | Vào ván Co-op: punch-in 115% xuống khay thấy rõ **2 khối của mình + 2 khối trong ô "Partner"**, zoom ra rồi bàn tay kéo mượt khối đầu tiên, MochiKuma lấp khe nổ `+13` | — | `deal`, `pick`, `place`, `partnerPlace`, `clear` | HUD `TEAM SCORE` và `With Partner` rõ nét; tuyệt đối không dính khung thua |
| 5.6–8.4 | **Khoảnh khắc chính:** bàn tay kéo mượt khối từ khay đặt lên bàn chừa khe → MochiKuma hiện bóng tím lấp khe, hàng nổ (`+15`) → bạn kéo tiếp khối kế | — | `pick`, `place`, `partnerPlace`, `clear` | Bàn tay bám khít 1:1 đúng khối đang bay khi mình đi; **không** có bàn tay lúc MochiKuma thả |
| 8.4–11.2 | Hai người đặt liên tục, `TEAM SCORE` tăng mạnh, kéo nổ 2 hàng `+49` hiện popup linh vật **`Combo x2`** rồi MochiKuma nối nhịp lên **`Combo x3`** (`+26`) | — | `pick`, `place`, `clear`, `combo`, `partnerPlace` | |
| 11.2–14.4 | **Cú đã nhất (Take A đồng thời `< 0.5s`):** MochiKuma nổ `+15`, ngay sau đó (`0.48s`) bàn tay bạn kéo khối hồng L4 nổ **2 hàng `+49` (`Combo x2`)**, tiếp nối kéo khối xanh 3×3 nổ **`+29` (`Combo x3`)** | — | `partnerPlace`, `clear`, `pick`, `place`, `clear` + `combo` | Punch-in `110%` trong `0.3s` trên cú nổ `+49` |
| 14.4–17.4 | **Endcard cũ (`card_10_endcard_clean.png`):** mascot ChikaBlocks + logo + lớp `Outro Dreamy` (`opacity 0.2`) | **Try it out on Roblox :D** | `main_bgm` fade-out êm `0.75s` | Style chữ & bố cục giống hệt cuối video `ChikaBlocks_60s_60fps` |

---

## 5. Video 3: PVP *(đã quay & dựng tại `D:\TikTok\ChikaBlock_Promo\short_pvp\`)*

**Ý tưởng:** Mở đầu đồng bộ với Video 2 Co-op: từ Menu bấm nút vàng **`Ranked`** (có tay bấm) → màn **`Ranked - Finding an opponent...`** (loading ghép trận) → màn **VS `"Ranked match"` (`You` vs `YuzuTea`)** → **`3-2-1 Get ready!`** → vào trận chia đôi khung dọc 9:16 (nửa trên bảng mình + HUD, nửa dưới thẻ đối thủ layout mới phóng lớn mini-board & tên/điểm YuzuTea bên phải). Bàn tay `hand_cursor.png` bám 1:1 theo từng nước kéo đặt khối của mình, không dùng hiệu ứng vệt sáng giả. Kết bằng cú nổ `+66 Combo x12!` trong 10 giây cuối, thắng sát nút (`1,916 vs 1,721`, `+11.3%`, `Bronze 1019 +24`) và Endcard cũ của game.
**BGM:** `pvp_bgm.mp3`. **Dài:** 21.1s (`60 FPS`, `1080×1920`).

Bố cục chia đôi (trừ Menu, Loading ghép trận, màn VS, kết quả và Endcard): dải trên (`y 0–248`) cho caption; HUD (`y 248–409`); bàn 8×8 của mình + cột IN (`y 418–1078`); dải giữa (`y 1082–1130`) hiện dòng `+1 garbage from YuzuTea`; nửa dưới (`y 1136–1624`) là thẻ đối thủ YuzuTea (mini-board `439×438` px, cột IN, tên & điểm to rõ), chừa hẳn đáy `y 1624–1920` tránh UI TikTok.

| Thời gian | Hình | Caption | Âm thanh | Ghi chú dựng |
|---|---|---|---|---|
| 0.0–1.2 | **Menu ChikaBlocks 9:16:** logo + mascot + nút vàng **`Ranked`**, bàn tay `hand_cursor.png` trượt vào bấm nút **`Ranked`** | **i added 1v1 to my puzzle** (tô `"1v1"` hồng `#d9668c`, viền trắng `#ffffff`, không nền thẻ) | `click`, `open` | Không có dữ liệu test; nền trời sạch liền mạch |
| 1.2–2.3 | **Màn Loading ghép trận (`Ranked`):** thẻ kem *"Finding an opponent..."* + 3 chấm tròn pastel nhún chuyển động | *(giữ caption trên đến hết 2.3s rồi mờ dần)* | — | `blur-dissolve` vào, zoom nhẹ `98% → 103.5%` |
| 2.3–3.5 | **Màn VS `"Ranked match"`:** `"You"` (`Bronze · 945`) **`VS`** `"YuzuTea"` (`Bronze · 995`), `"Starting..."` | — | `matchFound` | Full khung 9:16, `blur-dissolve` |
| 3.5–4.4 | **`3 → 2 → 1 Get ready!`** trên bố cục chia đôi 9:16 | — | `countdown` ×3, `go` | Transition `push` vào trận đấu |
| 4.4–6.6 | Giữa trận sát nút (`1,159 vs 1,189`, `0:58 → 0:56`). Tay bám 1:1 kéo đặt khối nổ **`+46` (`Combo x8!`)** → cột IN YuzuTea sáng lên & cột rác xám đập sang bảng YuzuTea, tay kéo tiếp nổ `+51` | — | `pick`, `place`, `clear`, `garbageSend`, `garbageHit`, `pick`, `place`, `clear` | Gameplay sạch tự nhiên (không dùng hiệu ứng vệt cam) |
| 6.6–8.6 | Tay bám 1:1 kéo mượt khối chữ L đỏ, nổ tiếp **`+30` (`Combo x4!`)** đẩy rác sang bàn YuzuTea | — | `pick`, `place`, `clear`, `combo`, `garbageSend`, `garbageHit` | |
| 8.6–10.7 | Tay kéo đặt khối → YuzuTea phản đòn: mũi tên cảnh báo `>` ở cạnh trái → 7 ô rác xám trồi lên cột 1 bàn mình kèm dòng **`+1 garbage from YuzuTea`** → tay kéo đặt khối đáp trả | — | `place`, `garbageHit`, `pick`, `place` | Punch nhẹ `104.5%` đúng khung rác đập vào; dòng `+1 garbage` là chữ thật của game |
| 10.7–13.6 | Cắt nhanh đồng hồ giằng co `< 10%` kèm tay bám 1:1 từng nước đặt: **`0:59`** (`1,150 vs 1,189`) → **`0:30`** (`1,477 vs 1,439`, nổ `+34`) → **`0:15`** (`1,711 vs 1,557`) | — | `place`, `clear`, `garbageSend` | Điểm hai bên chênh `< 10%` ở cả 3 mốc |
| 13.6–16.6 | **10 giây cuối:** `0:10 → 0:09` (punch-in `111%` vào đồng hồ) → `0:07 → 0:06` tay kéo khối vàng nổ **`+66` (`Combo x12!`)** (punch-in `111%` vào điểm `1,907`) → `0:02 → 0:00` tay đặt khối cuối | — | `tick` đều nhịp, `pick`, `place`, `clear` + `boardClear` + `combo`, `garbageHit` | Cao trào âm thanh & hình ảnh, không cần chữ `"last 10 seconds"` |
| 16.6–18.5 | Hết giờ, full khung bảng kết quả **`"You win!"`** (`1,916` vs `1,721`, `Garbage sent 10 · Blocked 0`, **`Bronze 1019  +24`**) | — | `win` | Full khung 9:16 trên nền gameplay tối mờ sạch, zoom nhẹ `96.5% → 104%` |
| 18.5–21.1 | **Endcard cũ (`card_10_endcard_clean.png`):** mascot ChikaBlocks + logo + lớp `Outro Dreamy` (`opacity 0.2`) | **Try it out on Roblox :D** | `levelUp`, `pvp_bgm` fade-out `0.85s` | Đồng bộ bố cục & style chữ với Video 2 Co-op và `ChikaBlocks_60s_60fps` |

---

## 6. Hướng dẫn kỹ thuật cho agent quay

### Trước khi quay
1. **Đọc lại [VIDEO_PROMO_LESSONS.md](VIDEO_PROMO_LESSONS.md).** Không dùng `video_capture` của Studio MCP. Dùng daemon `D:\TikTok\ChikaBlock_Promo\start_60fps_recorder.bat`, điều khiển start/stop bằng file IPC, không gọi lệnh terminal giữa lúc quay.
2. **Thư mục:** mỗi video một thư mục mới trong `D:\TikTok\ChikaBlock_Promo\` (`short_skins\`, `short_coop\`, `short_pvp\`). Không động vào `ChikaBlocks_60s_60fps\` và các file đã giao. Nếu công cụ nào từ chối ghi vào ổ D: dừng lại và hỏi người dùng, không tự tạo bản sao ở ổ C.
3. **Đổi code tạm để quay (chỉ trong lúc quay, không commit):**
   | File | Đổi | Mục đích |
   |---|---|---|
   | `src/shared/PvpTutorial.luau:184` | `BLOCKY_NAME = "YuzuTea"` | Tên bot PVP |
   | `src/server/Services/CoopService.luau:694` | `newBot("CoopBot", "MochiKuma")` | Tên bot Co-op |
   | `src/server/Services/PvpService.luau:56` | `BOT_RATE` tăng lên (thử 0.9–1.2) | Bot PVP đủ mạnh để tỉ số sát nút |

   Quay xong chạy `git diff` để xem lại, rồi `git checkout -- <3 file trên>` để trả về như cũ.
4. **Độ phân giải:** clip cũ chỉ 392×698 rồi phóng lên 1080×1920 nên bị mờ. Lần này ẩn hết panel của Studio, phóng viewport lớn nhất có thể; quay dọc thì cố đạt chiều cao ≥ 1000 px. Quay thử 3 giây và kiểm tra kích thước trước khi quay thật. Với PVP, đo kích thước thẻ đối thủ trên ảnh: nếu bảng nhỏ của đối thủ dưới ~400 px thì báo người dùng trước khi quay, vì nửa dưới sẽ bị mờ.
5. Dọn dữ liệu Studio cho đẹp: điểm, level và highscore không để giá trị lạ (dùng `ChikaServerDebug "setbest"` / `"addexp"` nếu cần). Bật hết SFX trong Settings vẫn được (bộ quay không ghi tiếng).

### Video 1: Skins (quay dọc, device emulator portrait) — tạm hoãn, xem mục 3
- Ván solo thường: `ChikaDebug "play normal"`.
- Đổi skin giữa ván: `ChikaDebug "wardrobe equip <classic|gem|plush|sketch>"`, gọi ngay sau khung hàng nổ. Kiểm tra từng khung quanh chỗ đổi skin, cắt bỏ khung trắng hoặc khung vẽ dở.
- Cần ít nhất một lần xóa 3 hàng cùng lúc cho đoạn 11–13s. Chơi bằng `place` từng nước và dựng sẵn bàn cờ; quay dư, lấy take đẹp nhất.
- Màn Wardrobe: `ChikaDebug "wardrobe open"` rồi `equip` lần lượt 4 skin.

### Video 2: Co-op (quay dọc, mẫu `Promo_540x960` Fit to Window, ẩn Simulation bar → `486×866` @ 60 FPS)
- Ghép bot: `ChikaServerDebug "coopbot" nil <moves/s>`. Thử 0.85–1.0 nước/giây để hai bên đặt khối xen kẽ đều.
- **Bắt buộc kéo khối thật để bàn tay bám khít 1:1:** Không dùng `ChikaDebug "place"` (nhảy tức thì khiến cursor overlay không đuổi kịp khối). Dùng thao tác kéo mượt qua `DragController.pick(slot, false)` + `movePointer` từng frame `RenderStepped` (~0.42s) rồi `drop` (có thể thêm lệnh tạm `dragplace` trong `DebugController.luau` khi quay rồi `git checkout` trả sạch sau khi quay xong), và đo tọa độ thực của khối đang bay để gắn keyframe bàn tay khớp 1:1.
- Màn danh sách mời (mở đầu video): **không dùng `coop people 4` để lên hình** (ra `Player 1..4` và các dòng mờ). Dựng qua `CoopView` thật với 4 tên tự nhiên (`MochiKuma`, `YuzuTea`, `KokoBlocks`, `PeachyBun`), bấm **Invite → Invited** cho `MochiKuma`, kèm thẻ filler chuyển cảnh (`coop_joined_card.png`) trước khi vào gameplay. Xem `assets\coop_lobby_1.jpg` / `coop_lobby_2.jpg` để đối chiếu.

### Video 3: PVP (quay ngang, cửa sổ Studio tối đa, không bật device emulator)
- Đưa bot vào hàng chờ Ranked: `ChikaServerDebug "pvpbot" nil <rank points> "queue"`, rồi `ChikaDebug "queue open"` để vào hàng chờ và được ghép (có màn VS "Ranked match" và dòng rank cuối trận).
- Quay **trọn trận 3 phút trong một mạch** rồi cắt. Cần có: lần mình gửi rác (xóa ≥ 2 hàng), lần bị gửi rác (nếu bot không gửi thì dùng `ChikaServerDebug "pvp" nil 1 "garbage"`), 10 giây cuối sát điểm, và thắng.
- Nếu tỉ số chênh nhiều (như video cũ 82–4), đổi `BOT_RATE` rồi quay lại. Tiêu chí: thắng, cách biệt dưới 15%.
- Lấy tọa độ crop bằng `ChikaDebug "layout"`: một vùng cho bảng của mình + HUD (nửa trên), một vùng cho thẻ đối thủ (nửa dưới). Màn VS và bảng kết quả crop full khung, không chia đôi.

### Kiểm tra trước khi dựng
- `actual_fps` của mỗi clip đạt ~60.
- Contact sheet mỗi clip: không có tên test, không khung trắng, không có hint tutorial, thanh icon Roblox đã che/crop được.
- Xem trước khung đã dựng trong vùng an toàn 9:16: caption không đè bàn cờ, không có từ lẻ rớt dòng, không có ký tự `·`.
- Chỉ lưu project dựng. **Chỉ xuất MP4 khi người dùng yêu cầu** (lessons mục 1).

---

## 7. Mô tả khi đăng (gợi ý)

| Video | Mô tả | Hashtag |
|---|---|---|
| Skins | 4 block skins, all free. which one are you picking? ChikaBlocks on Roblox | `#roblox #blockpuzzle #indiedev #robloxgames` |
| Co-op | one board, 2 pieces each. tag who you'd play this with. ChikaBlocks on Roblox | `#roblox #coop #blockpuzzle #indiedev` |
| PVP | 3 min 1v1, same pieces, clear lines to send junk. ranked is live, come beat me. ChikaBlocks on Roblox | `#roblox #pvp #blockpuzzle #indiedev` |

Giữ 3–4 hashtag, không nhồi. Nếu muốn dùng nhạc trending trên TikTok thay cho BGM thì cần một bản chỉ có SFX (bảo agent xuất thêm khi cần).
