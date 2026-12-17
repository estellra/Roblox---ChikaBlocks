# Storyboard Video 5: Co-op Showcase — "Can We Survive Together?" (~24.0s)

> Đọc kèm [VIDEO_PROMO_LESSONS.md](VIDEO_PROMO_LESSONS.md) (đặc biệt **Mục 5** — công thức đã kiểm chứng từ `short_rotation` đạt ~1k view/24h) và [ChikaBlocks_Short_Video_Guide.md](ChikaBlocks_Short_Video_Guide.md).
>
> **Thư mục quay/dựng:** `D:\TikTok\ChikaBlock_Promo\short_coop_survive\`

---

## 1. Thông tin tổng quan

- **Tên video:** Can We Survive Together? *(Co-op Rescue Comeback)*
- **Series:** Gameplay (Co-op Showcase)
- **Mode trong game:** Co-op 2 người chơi (1 bàn 8×8 chung, bạn + bot `MochiKuma`)
- **Mục tiêu:** Cho người xem hiểu ngay trong 10 giây đầu **Co-op khác Solo ở điểm gì** (bạn hết sạch nước đi nhưng ván chưa thua vì đồng đội vẫn cứu được), giữ retention cao bằng **1-take liền mạch** và kéo comment/tag bạn bè.
- **Đối tượng cảm xúc:** Tension (tưởng thua) → Surprise (đồng đội cứu) → Teamwork & Dopamine Payoff (combo chuyền tay nhau).
- **Thời lượng mục tiêu:** **~24.0 giây** (`60 FPS`, `1080×1920`, khung quay `Promo_540x960`).
- **Hook chính (0.0–2.8s):** **`Both my pieces are stuck. What now?`** *(tô `"stuck"` đỏ `#e8355e`)*
  - *A/B hook dự phòng:* **`Zero moves left. Would you survive?`** hoặc **`Solo is easy. Try surviving this together.`**
- **Payoff:** Cục **`3×3` xanh (`O3`)** bị kẹt từ giây `0.0s` cuối cùng cắm vừa khít vào giữa bàn `(2, 2)`, kích hoạt **3-LINE CROSS MEGA CLEAR (Row 2 + Row 3 + Col 4, `+159`, `Combo x4!`)** vượt mốc kỷ lục `Best 1,500` → **`1,635`**.
- **CTA / Ending:** **`Two players. One puzzle. Can you make it?`** *(hoặc A/B: `Two players. One puzzle. Tag your duo.`)*

---

## 2. Cơ chế game thật được khai thác (đã kiểm chứng trong code)

- **Luật thua của Co-op** ([CoopSession.luau](file:///D:/RobloxModule/ChikaBlock/src/shared/CoopSession.luau#L3-L5)): Mỗi người cầm **2 khối**, chỉ đặt được khối trong khay của mình, và ván chơi **chỉ Game Over khi cả 4 khối của cả 2 người đều không đặt được**.
- **Mẹo chống bắt bẻ *"sao không bấm xoay?"*:** Khay của bạn cầm đúng **`O3` (3×3)** và **`O2` (2×2)** — cả hai đều đối xứng nên không xoay được (`Pieces.canRotate == false`), giúp tình huống bế tắc ở 0–7s hoàn toàn chặt chẽ 100%.
- **Bóng ngắm màu tím của partner** (`CoopPartnerHover`) + **Combo chung cả đội** (`Combo x2! → x3! → x4!`) + **Tự động chia bộ 4 khối mới** (`10 deal`) ngay khi cả 4 khối được đặt xong.
- **AI bot `CoopTutorial.freePlayMove` tự phối hợp chuẩn xác:**
  - Khi `bot.afk = false`, vì bạn hết nước đi (`hasMove(1) == false`), `MochiKuma` tự chơi **Nước 1 (`I4_H`)** → mở chỗ cho `O2` của bạn → `MochiKuma` **tự đứng chờ** (`mine = 1 <= theirs = 2` và `hasMove(1) == true`).
  - Sau khi bạn thả `O2`, bạn chỉ còn `O3` vẫn chưa đặt được (`hasMove(1) == false`) → `MochiKuma` **tự ra tay cứu lần 2 (`L3_4`)** → mở toang hố `3×3` giữa bàn cho bạn chốt hạ `O3`!

---

## 3. Ma trận bàn cờ 8×8 đã kiểm chứng toán học (100% deterministic)

**Điểm bắt đầu:** `TEAM SCORE = 1,420` (mốc `Best = 1,500`)  
**Bộ 4 khối cố định:**
- **Seat 1 (Bạn):** Slot 1 = **`O3`** (3×3), Slot 2 = **`O2`** (2×2)
- **Seat 2 (`MochiKuma`):** Slot 3 = **`I4_H`** (4×1 ngang), Slot 4 = **`L3_4`** (`.#` / `##`)

**Bàn cờ ban đầu (`48/64` ô đầy — 0 hàng/cột đầy sẵn, 0 chỗ đặt cho cả `O3` lẫn `O2`):**
```text
y\x 0 1 2 3 4 5 6 7
r0: 5 . 2 6 3 7 4 .
r1: 3 6 1 5 4 . 8 2
r2: 7 2 8 1 . 5 3 6
r3: 4 5 3 7 . 2 8 1
r4: 6 1 4 2 . . . .
r5: 8 . . . 3 5 . 4
r6: 2 4 7 6 8 . 1 3
r7: . 3 5 8 1 4 . 7
```

**Chuỗi 4 nước đi & điểm số chính xác (`Config.CLEAR_POINTS = {10, 30, 60}`, `COMBO_STEP = 0.5`):**

| Nước | Người chơi | Khối & tọa độ `(x, y)` | Đường nổ | Điểm cộng | `TEAM SCORE` | Trạng thái bàn |
|---|---|---|---|---:|---:|---|
| 0 | — | Bắt đầu (`48/64` ô) | — | — | `1,420` | `O3` = 0 chỗ, `O2` = 0 chỗ (**Solo = Game Over!**) |
| **1** | **MochiKuma** *(Slot 3)* | **`I4_H`** tại `(4, 4)` *(rating `1084`, nước duy nhất)* | **Row 4** (1 hàng) | `+14` | **`1,434`** | Mở hố `2×2` tại `(1, 4)`; `O3` vẫn 0 chỗ → Bot tự chờ |
| **2** | **Bạn** *(Slot 2)* | **`O2`** tại `(1, 4)` | **Col 2** (`Combo x2!`) | `+19` | **`1,453`** | `O3` vẫn 0 chỗ (`Col 3` chặn) → Bot tự cứu tiếp |
| **3** | **MochiKuma** *(Slot 4)* | **`L3_4`** tại `(2, 4)` *(rating `1044` vs `43`)* | **Col 3** (`Combo x3!`) | `+23` | **`1,476`** | Mở toang **hố `3×3` ngay giữa bàn `(2, 2)`**! |
| **4** | **Bạn** *(Slot 1)* | **`O3`** tại `(2, 2)` | **Row 2 + Row 3 + Col 4** (**3-LINE CROSS**, `Combo x4!`) | **`+159`** | **`1,635`** *(Vượt Best `1,500`!)* | Bàn thoáng còn `22/64` ô + chia bộ 4 khối mới (`10 deal`) |

---

## 4. Bảng storyboard chi tiết theo timeline (~24.0s)

**BGM:** `main_bgm.mp3` (vol `0.24`, vào ngay `0.0s`, fade-out `0.6s` ở cuối). **Không voice-over.**

| Thời gian | Hình ảnh / gameplay | Hành động thật trong game | Text on screen | Audio / SFX | Cách dựng / chuyển cảnh |
|---|---|---|---|---|---|
| **0.0–3.0s** *(Hook)* | Vào thẳng bàn 8×8 chật cứng (`TEAM SCORE 1,420`, `Best 1,500`, góc phải `You & MochiKuma`). Khung `0.0s` bàn tay đang kéo cục **`3×3` xanh (`O3`)** rà qua các vùng bàn nhưng không vừa chỗ nào. | Kéo mượt `O3` thử 2–3 vị trí rồi thả → bật về khay (`invalid`). | **`Both my pieces are stuck. What now?`** *(tô `"stuck"` đỏ `#e8355e`, `offset_y -0.365`, tắt ở `2.85s`)* | `03 pick` (`0.02s`), `05 invalid` (`2.6s`). | Không menu, không logo, không fade-in. Bàn cờ full 1:1. |
| **3.0–6.8s** *(Setup — Xác nhận bế tắc)* | Bàn tay kéo tiếp cục **`2×2` (`O2`)** rà khắp bàn → lại không vừa ô nào, bật về khay. Cả 2 ô khay mình đều bất lực. | Kéo mượt `O2` thử đặt → không vừa, trả về khay. Dừng `0.7s`. | **`In solo, this is instant game over.`** *(tô `"game over"` đỏ `#e8355e`, hiện `3.3–6.3s`)* | `03 pick` (`3.2s`), `05 invalid` (`5.8s`). | Giữ khung sạch 1:1 cho người xem kiểm chứng đúng là Solo sẽ thua chắc. |
| **6.8–10.5s** *(Twist — Đồng đội cứu)* | Zoom nhẹ **`1.10x`** (lưu ý không để caption đè số `1,420`!) hướng mắt xuống khay **`MochiKuma`** → bóng ngắm **tím** của `I4_H` hiện trên Row 4 `(4, 4)` trong `0.85s` → thả xuống **nổ Row 4** (`1,434`)! | Server mở `bot.afk = false` ở `7.0s` → `MochiKuma` hover `0.85s` rồi đặt `I4_H` tại `(4, 4)`. | **`Wait... my teammate still has moves.`** *(tô `"teammate"` hồng `#d9668c`, hiện `7.0–9.8s`, nâng `offset_y` cao hơn số điểm)* | `16 partnerPlace`, `07 clear`. | Zoom `1.006x → 1.10x` lúc bóng tím hiện, trả về `1.006x` sau cú nổ Row 4. |
| **10.5–15.5s** *(Escalation — Phối hợp chuyền tay)* | **Nhịp 1 (`10.5–12.8s`):** Bạn chộp cục **`O2`** (vừa bị kẹt lúc nãy!) thả vào hố `(1, 4)` → **nổ Col 2 (`Combo x2!`, `1,453`)**.<br>**Nhịp 2 (`12.8–15.5s`):** `O3` vẫn chưa vừa → bóng tím `MochiKuma` lập tức ngắm `L3_4` tại `(2, 4)` (`0.85s`) → thả xuống **nổ Col 3 (`Combo x3!`, `1,476`)**, mở toang **hố `3×3` giữa bàn**! | 1) Kéo mượt `O2` vào `(1, 4)` → thả.<br>2) `MochiKuma` tự đặt `L3_4` tại `(2, 4)`. | *(Giữ sạch chữ hoặc 1 dòng cực ngắn `10.8–12.3s`: **`My turn.`** để mắt tập trung 100% vào chuỗi nổ liên hoàn)* | `03 pick`, `04 place`, `07 clear` + `08 combo` (`x2`), rồi `16 partnerPlace`, `07 clear` + `08 combo` (`x3`). | Punch-in `1.07x` (`0.25s`) ở `Combo x2` và `1.09x` ở `Combo x3`. **1-take liền mạch, 0 vết cắt.** |
| **15.5–21.5s** *(Payoff — Cú chốt sống sót)* | **Cao trào (`15.5–18.5s`):** Bàn tay kéo cục **`3×3` (`O3`)** cắm thẳng vào giữa bàn `(2, 2)` → **3-LINE CROSS MEGA CLEAR (Row 2 + Row 3 + Col 4, `+159`, `Combo x4!`, `1,635` vượt `Best 1,500`)** → `deal` ra bộ 4 khối mới trên bàn rộng thoáng (`22/64` ô)!<br>**Hậu vị (`18.5–21.5s`):** Giữ bàn cờ sạch vừa cứu sống. | Kéo mượt `O3` vào `(2, 2)` → thả → chờ chia bộ mới + giữ `2.8s`. | `18.8–21.3s`: **`Two players. One board. Still alive.`** *(tô `"Two players."` hồng `#d9668c`, căn giữa phía trên bàn trống giống `short_rotation`)* | `03 pick`, `04 place`, chồng lớp `07 clear` + `09 boardClear` + `08 combo` (`x4`), `12 newBest`, `10 deal`. | Punch-in `1.12x` đúng cú nổ `Combo x4`, sau đó zoom nhẹ `1.006x → 1.08x` ở đoạn giữ bàn trống. |
| **21.5–24.0s** *(CTA / Ending — 2.5s)* | Endcard `card_10_endcard_clean.png` + lớp `Outro Dreamy` (`opacity 0.2`). | Không có thao tác. | **`Two players. One puzzle. Can you make it?`** *(font `Arial Rounded MT Bold`, tô `"make it?"` hồng `#d9668c`)* | `14 levelUp` (`21.55s`), `main_bgm` fade-out `0.6s`. | `blur-dissolve` `0.25s` vào endcard; giữ đúng **2.5s (~10.4% tổng video)**. |

---

## 5. Quy trình quay 1-take & hoàn tác code tạm

1. **Áp code quay tạm** (không bao giờ commit):
   - Chạy `D:\python\python.exe D:\TikTok\ChikaBlock_Promo\short_coop_survive\tools\apply_promo_temp.py`
   - Bật `rojo serve` (hoặc đồng bộ vào Studio) để 5 file tạm vào place trong Studio.
2. **Bật bộ quay 60 FPS desktop:**
   - Đảm bảo `D:\TikTok\ChikaBlock_Promo\capture_ipc\cmd.json` đã là `{}`.
   - Người dùng chạy `D:\TikTok\ChikaBlock_Promo\start_60fps_recorder.bat`.
   - Trong Roblox Studio: chọn Device Emulator **`Promo_540x960`**, `Fit to Window`, ẩn Simulation bar, đưa cửa sổ Studio lên trên cùng.
3. **Vào Playtest và chạy 1 mạch:**
   - `ServerStorage.ChikaServerDebug:Invoke("setbest", nil, 1500)` (nếu cần đồng bộ Best Co-op).
   - `ServerStorage.ChikaServerDebug:Invoke("coopbot", nil, 1.6)` → `ServerStorage.ChikaServerDebug:Invoke("coopbot", nil, nil, "afk")` → `ServerStorage.ChikaServerDebug:Invoke("coopbot", nil, nil, "setboard")`.
   - Bắt đầu ghi 60 FPS vào `D:\TikTok\ChikaBlock_Promo\short_coop_survive\take1_60fps.mp4` (`max_sec: 25`), gọi song song:
     - Client: `PlayerScripts.ChikaDebug:Invoke("promosurvive")`
     - Server: `ServerStorage.ChikaServerDebug:Invoke("coopbot", nil, nil, "wake", 7.2)`
   - Quay xong lấy log tọa độ bàn tay: `PlayerScripts.ChikaDebug:Invoke("promolog")` → lưu thành `promo_log.json` để bám bàn tay 1:1 trong Concat.
4. **Hoàn tác sạch code tạm sau khi quay:**
   - Chạy `D:\python\python.exe D:\TikTok\ChikaBlock_Promo\short_coop_survive\tools\restore_promo_temp.py` (trả nguyên trạng 5 file gốc).

---

## 6. Mô tả & Hashtag khi đăng

- **Mô tả:** `both my pieces were dead... good thing i wasn't playing alone. tag your co-op partner. ChikaBlocks on Roblox`
- **Ghim comment:** `would your duo have saved this or ragequit? 😭`
- **Hashtag:** `#roblox #blockpuzzle #coop #indiedev`
