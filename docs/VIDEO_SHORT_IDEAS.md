# Ý tưởng short 20–30s: Gameplay và ARG

Đọc kèm [VIDEO_PROMO_LESSONS.md](VIDEO_PROMO_LESSONS.md) và mục 2 của [VIDEO_STORYBOARDS.md](VIDEO_STORYBOARDS.md): quy tắc hook 2s, vùng an toàn, font, âm thanh, endcard vẫn áp dụng. Caption tiếng Anh, viết thường, ngôi thứ nhất.

Đã có (không làm lại): Co-op invite, PVP Ranked, Co-op POV "bae", Rotation comeback (`short_rotation` — đạt ~1k view/24h, vượt trội các short trước). Skins đang hoãn.

> **Công thức đã kiểm chứng từ `short_rotation` (xem phân tích chi tiết tại [VIDEO_PROMO_LESSONS.md](VIDEO_PROMO_LESSONS.md) mục 5):** vào thẳng thế cờ bế tắc ở `0.0s` (không menu/loading) → hook câu hỏi ngôi thứ 2 không mùi quảng cáo (*"What would you do in this situation?"*) → 1-take liền mạch không nhảy điểm → dẫn truyện Tension (`invalid`) → Twist → Payoff lớn ở 55–80% video → Endcard gọn ≤ 2.5s kèm CTA thách đấu/mồi comment thay vì *"Try it out on Roblox"*.

## 0. Nguyên tắc chung

**Đối tượng 16+:**
- Giọng khô, tự giễu, hơi "chronically online" (POV, "nobody talks about…", "i regret…"). Không giọng trẻ con, không hét, không emoji tràn.
- Bán **cảm giác**: thỏa mãn (xóa hàng), căng (10s cuối PVP), drama bạn bè (Co-op), bí ẩn (ARG). Không bán "game cute".
- ARG dùng tông analog-horror nhẹ: nhạc tắt đột ngột, khoảng lặng, chữ trắng giữa màn. Không jumpscare (đúng ARG_LORE 3.2).

**Hook:** khung 0 đã có chuyển động hoặc chữ đáng sợ/lạ. Caption hook ≤ 7 chữ. Mỗi video có một câu hỏi người xem muốn biết đáp án, và đáp án nằm ở khoảng 70–85% video.

**Chỉ dùng thứ game có.** Mỗi ý tưởng có dòng "Trong game" ghi cơ chế thật. Lệnh debug chỉ để dựng cảnh nhanh; hành động trên hình phải là thứ người chơi làm được.

**Spoil ARG (quan trọng):**
| Chương | Được làm gì trong short |
|---|---|
| 01 (Rotate, Forgotten Move, Silence) | Lộ hết cách kích hoạt. Đây là phễu kéo người chơi vào ARG |
| 02 (Lobby, `■■■`, Third Player, code, Wrong Piece) | Chỉ cho thấy **hiện tượng**, không nói cách làm (cùng lắm một gợi ý mơ hồ) |
| 03–05, Ending | Không lên short. Không bao giờ nói tên River, Block Rain, Pacifist, câu cuối |

Không đóng khung `■■■` là "hacker" hay "tài khoản bị xâm nhập" (ARG_LORE 9.5). Gọi là "a player that isn't a player", "it", "something".

---

## 1. Gameplay

### G1. Solo: "đặt 1 khối, xóa cả bàn" (thỏa mãn)
- **Hook (0–2s):** bàn gần đầy, khối đang kéo dở. Caption: **`one piece. watch.`**
- **Thân:** 0–8s chậm lại, khối thả → xóa nhiều hàng + cột cùng lúc, `boardClear`, combo popup. 8–20s: tua nhanh x2 cả ván dựng lại bàn từ trống tới gần đầy (người xem chờ cú thứ hai). 20–25s: cú xóa thứ hai to hơn.
- **Kết:** cắt về khung 0 (loop). Endcard 2s.
- **Trong game:** xóa hàng và cột cùng lúc, combo, board clear. Dựng bàn bằng chơi thật, quay dư.

### G2. Solo: "tôi trả giá vì xoay khối" (rotate là tài nguyên)
- **Hook:** khối dài nằm ngang, không vừa chỗ nào. Caption: **`this game charges you to rotate`**
- **Thân:** dùng lượt xoay miễn phí, khối dựng đứng, cắm vào khe → xóa 2 cột. Caption giữa (một lần): `1 free spin per run. use it wisely.`
- **Kết:** combo x3 sau đó. CTA: `would you have saved it?` (mồi comment).
- **Trong game:** 1 lượt xoay miễn phí mỗi run, các lượt sau mua. **Không** quay cảnh màn mua Robux.

### G3. Solo: "hết chỗ... nhưng chưa thua" (revive)
- **Hook:** khay 3 khối, bàn kín, viền đỏ/"No moves left" sắp hiện. Caption: **`it's over. right?`**
- **Thân:** revive → bàn dọn bớt một vùng 4×4, bộ khối mới chắc chắn đặt được → chơi tiếp, đẩy điểm vượt highscore cũ.
- **Kết:** số điểm nhảy qua mốc best. CTA "search ChikaBlocks".
- **Trong game:** revive dọn 4×4 + bộ khối đặt được (Config `REVIVE_CLEAR_SIZE`). Lưu ý: có màn trả phí thì cắt bỏ, chỉ giữ khoảnh khắc trước/sau, hoặc dùng revive thưởng nếu có.

### G4. Co-op: "người lạ cứu ván của tôi" / "tôi là gánh nặng"
- **Hook:** bóng tím của partner đang ngắm đúng khe mình vừa chừa. Caption: **`me leaving a gap and praying`**
- **Thân:** 3 lần liên tiếp mình chừa khe, partner lấp, combo đội tăng x2 → x3 → x4 (combo chung). Lần 4: partner ngắm, mình lỡ thả khối khác vào → combo vỡ.
- **Kết:** cắt sang khung chat-style caption `my bad` rồi về khung 0. (Khác video "bae": ở đây partner **không** bỏ phòng, chỉ là cú ngã ngớ ngẩn.)
- **Trong game:** bóng ngắm tím của partner, combo đội reset sau 3 nước không xóa (`COMBO_GRACE_MOVES`), mỗi người 2 khối.

### G5. Co-op: "2 người, 1 bàn, 4 khối" giải thích bằng hình (tutorial-ad)
- **Hook:** split nhỏ: khay mình (2 khối) + ô partner (2 khối). Caption: **`you only get half the pieces`**
- **Thân:** tình huống cần đúng khối của partner để xóa → mình đứng chờ, partner thả đúng → nổ 2 hàng. Lặp 2 lần nhịp nhanh, `TEAM SCORE` nhảy.
- **Kết:** CTA `bring a friend who can read your mind`.
- **Trong game:** thấy khay partner, team score.

### G6. PVP: "10 giây cuối" (căng)
- **Hook:** đồng hồ `0:10`, điểm thua sát. Caption: **`down 80 points. 10 seconds.`**
- **Thân:** mỗi giây một cắt, `tick` đều; bị đẩy garbage, gỡ, combo lớn ở 0:03, vượt điểm.
- **Kết:** `You win!` + rank `+24`. Hoặc **bản thua** (16+ thích tự giễu): thua 12 điểm, caption `ranked is a social experiment`.
- **Trong game:** trận 3 phút, garbage khi xóa ≥ 2 hàng, Ranked có điểm rank. Quay nhiều trận với bot, lấy trận sát.

### G7. PVP: "garbage là vũ khí"
- **Hook:** cột rác xám trồi lên bàn mình, mũi tên cảnh báo. Caption: **`clearing lines hurts them`**
- **Thân:** split dọc mình/đối thủ: xóa 2 hàng → rác bay sang đối thủ; đối thủ trả đòn; mình combo lớn → bàn đối thủ ngập.
- **Kết:** đối thủ hết chỗ hoặc thua điểm. CTA `1v1 me. ranked is live.`
- **Trong game:** cột IN, `+1 garbage from …`, garbageSend/garbageHit.

---

## 2. ARG và easter egg

Tông chung: nhạc game vui ở đầu → **cắt cụt** khi chuyện lạ xảy ra → chữ Echo trắng giữa màn → im 1s → endcard tối (không dùng endcard pastel vui; dùng nền tối + `ChikaBlocks on Roblox`, chữ nhỏ). Hashtag gợi ý: `#roblox #arg #robloxmystery #indiedev`.

### A1. "đừng xoay một khối 22 lần" (Chapter 01, lộ cách làm)
- **Hook:** caption **`don't rotate a block 22 times`**, khối đang xoay sẵn, bộ đếm số lần xoay ở góc (chèn khi dựng).
- **Thân:** xoay nhanh, đếm 1 → 21 (nhịp tăng dần, SFX rotate), 22: nhạc tắt, màn tối nhẹ, chữ **"Turning it won't make it fit..."**.
- **Kết:** giữ im 1.5s. Caption cuối: `why does it know` → endcard tối.
- **Trong game:** Rotate Secret (ván solo, 22 lần liên tiếp một khay, sau khi đã mở khóa lượt xoay). Dùng `arg` debug để đưa tài khoản quay về chương 1.

### A2. "tôi để game đứng yên 75 giây" (Chapter 01)
- **Hook:** caption **`i stopped playing for 75 seconds`**, timer đếm ở góc.
- **Thân:** tua nhanh khoảng chờ (bàn đứng yên, nhạc vẫn vui). Tới 75s: một khối mờ hiện ở chỗ không ai đặt, biến mất, hiện chỗ khác. Chữ **"Do you remember where I put it?"**
- **Kết:** caption `i didn't put anything there`. Endcard tối.
- **Trong game:** The Forgotten Move (cần đã có Rotate Secret). Khối mờ hiện 5 lần, mỗi lần một mảnh của ngôi nhà. Đừng ghép cả 5 lại cho người xem thấy hình nhà: để họ tự đoán.

### A3. "đừng tắt nhạc game này" (Chapter 01, chìa khóa)
- **Hook:** Settings, ngón tay kéo thanh Music. Caption: **`never turn the music off`**
- **Thân:** Music về 0 → thay vì im lặng là tiếng thì thầm (sfx `whisper`). Đóng Settings: mascot mất nụ cười, mọi khối trên trời đứng yên… trừ **một khối** vẫn trôi.
- **Kết:** zoom chậm vào khối đang trôi, cắt đen **trước khi bấm**. Caption: `should i click it?` (mồi comment, kéo sang A4).
- **Trong game:** Silence Secret + cửa Liminal Lobby (khối tím). Phải ở chương 2 thì khối mới trôi; quay bằng tài khoản đã qua Silence.

### A4. "phía bên kia menu" (Chapter 02, chỉ cho thấy, không giải thích)
- **Hook:** khung 0 là menu quen thuộc nhưng **phai màu**, không nhạc, chỉ có gió. Caption: **`this isn't the main menu`**
- **Thân:** lướt chậm: nút bị thiếu, mascot sai chỗ, các mẩu giấy rải rác. Mở một ghi chú chương 2 (chọn #05 hoặc #07: vui, không lộ cốt truyện), đọc 2s.
- **Kết:** tay hướng về một mẩu giấy khác, cắt đen. Caption: `there are more of these`.
- **Trong game:** Liminal Lobby, ghi chú #01/#02/#05/#06/#07. Không quay #11 trở đi.
- **Phần tiếp (comment):** nối với A3 để người xem tự tìm cửa.

### A5. "một người chơi tên ■■■ mời tôi lúc 7 giờ sáng" (Chapter 02)
- **Hook:** thẻ lời mời Duel cũ, nhòe, glitch, tên **`■■■`**. Caption: **`who invites you at 7am`**
- **Thân:** vào trận giao diện PVP thật nhưng VS hiện `---`. Đối thủ không chơi, chỉ dựng dần một hình (mái nhà, tường) rồi **dừng chờ**. Khung nét đứt hiện trên bàn mình. Mình đặt sai một lần: **"I don't think it belongs there."**
- **Kết:** đặt đúng khối xanh → **"You remembered."** Cắt ngay, không giải thích. Caption: `remembered what?`
- **Trong game:** The Missing Player (7:00–10:00 giờ máy, sau khi vào Lobby). Lấy lời mời bằng debug để quay, hành động trên hình là thật.
- Không nói "hacker", không gợi ý tài khoản bị xâm nhập.

### A6. "AFK trong Co-op 30 giây" (Chapter 02, cần 2 người)
- **Hook:** 2 người trong phòng Co-op, không ai đặt. Caption: **`we went afk in co-op`** (hoặc `pov: you and your friend stop moving`).
- **Thân:** nhạc nhỏ dần, khối mờ tự xuất hiện. Toast góc: **"■■■ placed a block."** → thêm khối → **"■■■ is waiting for someone..."** → giữa màn: **"No one joined."**
- **Kết:** một người hoảng thả khối, mọi thứ biến mất, nhạc quay lại như chưa có gì. Caption: `there were only two of us`.
- **Trong game:** The Third Player. Khối Echo chỉ là bóng, biến mất khi có người đặt khối.

### A7. "nhập HELLO vào ô code" (Chapter 02, tương tác)
- **Hook:** màn Enter code, gõ `HELLO`. Caption: **`try typing hello`**
- **Thân:** không phải "invalid code", ô nhập đổi tông tím sương, bụi sáng, câu trả lời: **"Is anyone out there?"** Gõ tiếp `WHO` → **"I don't know."** (câu đúng theo chương 2) → `WHERE` → **"Where we used to play."**
- **Kết:** tay gõ chữ thứ 4 rồi cắt đen trước khi bấm. Caption: `what else does it answer to`.
- **Trong game:** Giftcode ARG (chỉ trả lời khi đã có Lobby; trước đó như code sai). **Không** lộ `RIVER`, `FRIEND`, `REMEMBER`, `STOP`… để cộng đồng tự tìm.
- Lưu ý: người xem chưa tới chương 2 gõ `HELLO` sẽ nhận "invalid". Caption cuối có thể thêm `(it won't answer everyone)` để tránh comment "fake".

### A8. "khối này không phải của game" (Chapter 02)
- **Hook:** khay có một khối màu/hình lạ. Caption: **`that piece isn't in this game`**
- **Thân:** kéo nó: đi trễ hơn tay. Thả xuống: **"Not there."**, khối biến mất, khối thật lộ ra bên dưới.
- **Kết:** caption `2% chance. i got it on my 50th set` (hoặc bỏ số, để bí ẩn).
- **Trong game:** The Wrong Piece (ván solo, 2% mỗi bộ, chắc chắn ở bộ 50).

### A9. Badge bait: "badge 0.1% của game này" (không cần quay gameplay mới)
- **Hook:** quay màn trang game Roblox, cuộn tới danh sách badge: `■■■`, `Plus One`, `Not That One`, `???`… Caption: **`nobody knows how to get these`**
- **Thân:** dừng 1s ở mỗi mô tả badge mơ hồ ("Someone left a space for you.", "There were two of you. Weren't there?"). Tỉ lệ nhận hiển thị thật.
- **Kết:** caption `i made this game. good luck.` (giọng dev).
- **Trong game:** badge thật trên Creator Hub. Chỉ làm khi tỉ lệ nhận đã có số liệu thật (đợi vài ngày sau khi ARG lên).

### A10. Teaser hậu ending (làm sau cùng, khi đã có người phá xong)
- **Hook:** menu Moonlit Keepsake: trăng, đom đóm, ngôi nhà nhỏ, một khối hồng và một khối xanh bay cạnh nhau. Caption: **`why does my menu look like this`**
- **Thân:** so sánh nhanh với menu trời xanh bình thường. Không giải thích gì.
- **Kết:** caption `it took me 5 chapters`. Endcard tối.
- **Trong game:** phần thưởng ending (wallpaper Moonlit, skin Memory Blocks). Không quay Block Rain, không đọc thoại ending.

---

## 3. Thứ tự đăng đề xuất

1. G1, G6 (gameplay mạnh nhất, kéo người xem đầu tiên).
2. A1 → A2 → A3 (chuỗi chương 1, mỗi video kết bằng câu hỏi dẫn sang video sau).
3. G4, G7 xen giữa để kênh không thành kênh "horror".
4. A5, A6, A7, A8 (chương 2, chỉ hiện tượng).
5. A9 khi badge có tỉ lệ thật; A10 khi đã có người chơi qua ending.

Mô tả khi đăng ARG: một dòng mơ hồ, không hướng dẫn (ví dụ `it was never supposed to say anything. ChikaBlocks on Roblox`). Ghim comment hỏi `what did it say to you?` để người chơi kể trải nghiệm.
