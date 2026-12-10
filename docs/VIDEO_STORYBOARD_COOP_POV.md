# Storyboard video 4: Co-op POV "rủ bae chơi chung và cái kết..." (~14.6s)

Tệp nhắm tới: cặp đôi / bạn thân. Dạng meme POV: hai người đang phối hợp ngọt ngào, combo tăng dần, rồi "mình" cố tình thả một khối chặn đúng khe partner đang ngắm, combo lớn tan biến, partner bỏ phòng.
Đọc kèm [VIDEO_PROMO_LESSONS.md](VIDEO_PROMO_LESSONS.md) và mục 2 của [VIDEO_STORYBOARDS.md](VIDEO_STORYBOARDS.md) (hook 2s, vùng an toàn, font, âm thanh, endcard). Mọi quy tắc ở đó vẫn áp dụng, trừ các điểm khác ghi ở mục 1.

## 1. Điểm khác so với 3 video trước

| Chủ đề | Video 4 | Lý do |
|---|---|---|
| Số lần chữ | 4 lần: hook, `bae: watch this`, `oops`, endcard | Meme POV sống nhờ 2 câu thoại ngắn giữa video. Vẫn không có chữ giải thích |
| Nhịp im lặng | BGM cắt cụt 2s ngay lúc thả khối phá | Khoảng lặng là cú gây cười, không cần thêm SFX ngoài bộ âm thanh gốc |
| Cao trào (~70%) | Không phải cú nổ lớn mà là dòng chữ thật của game **`MochiKuma left`** | Punchline lấy từ UI thật, không bịa giao diện |
| Partner | Bot Co-op tên **MochiKuma** (như video 2), caption gọi là "bae" | `bae` không phân biệt giới tính, hợp cả người yêu lẫn bạn thân |

## 2. Cơ chế game dùng trong clip (đã kiểm tra trong code)

- **Bóng ngắm của partner là thật:** bot giữ khối trên ô định thả rồi mới thả, client mình thấy bóng tím của nó (`CoopService.luau` `playBot`, `Net.CoopPartnerHover`). Bot **ngắm lại sau khi bàn thay đổi**, nên nếu mình chặn khe trong lúc nó đang ngắm thì nó tự đổi sang nước khác.
- **Combo là của chung cả đội**, reset sau 3 lần đặt không xóa hàng (`Config.COMBO_GRACE_MOVES = 3`).
- **Khi partner rời phòng**, khay partner đổi thành `MochiKuma left` (`TrayView.luau:310`) và HUD hiện `Partner left · score no longer counts for Co-op` (`CoopRunController.luau:138`). Ký tự `·` ở đây là chữ của Roblox, không vỡ glyph (lỗi `·` chỉ xảy ra với font của Concat).

## 3. Storyboard

**BGM:** `main_bgm.mp3`. **Dài:** ~14.6s. Khung `1080×1920`, quay dọc như video 2.

> **Bản 2 (2026-12-10, `full_take7_60fps.mp4`, 12.4s, bản cũ giữ ở `project.take5.concat`):** bàn cờ bừa hơn, điểm bắt đầu 1,360. Bẫy giờ là hố 2×3: khối `R2x3` của MochiKuma sẽ xóa 5 line một lúc (3 hàng + 2 cột). Mình chặn bằng `I2_V`, MochiKuma đứng hình 1.1s (bot `afk`, bóng vẫn treo trên hố) rồi rời phòng, overlay `MochiKuma left` / Continue solo hiện lên. Mốc: hook 0–4.3s, bẫy 4.3–5.4s, chặn + đứng hình 5.4–7.1s (nhạc tắt ở 6.0s), overlay 7.1–9.4s, endcard 9.4–12.4s. Code quay tạm: `tools\apply_promo_temp.py`, gỡ bằng `git apply -R tools\promo_temp.patch`.
>
> **Bản 1 (2026-12-10) tại `D:\TikTok\ChikaBlock_Promo\short_coop_pov\`** (clip `full_take5_60fps.mp4`), dài **12.7s**. Khác bảng dưới: đoạn phối hợp quay mới trên bàn dựng sẵn (2 lần chừa khe, MochiKuma lấp, `+11` rồi `+16 Combo x2!`) thay vì cắt từ video 2, vì UI của video 2 đã cũ ("Partner", "With Partner"). Mốc dựng: hook 0–4.4s, bẫy 4.4–5.7s, chặn hố 5.7–6.4s, khựng hình + `oops` 6.4–6.9s, nước lạc rồi `MochiKuma left` ở 8.1s, endcard 9.7–12.7s. Chữ thoại đặt ở `offset_y -0.271` (hàng trống trên bàn cờ) để không đè số điểm.

| Thời gian | Hình | Caption | Âm thanh | Ghi chú dựng |
|---|---|---|---|---|
| 0.0–2.0 | **Hook:** ván Co-op đang chạy, bàn tay đang kéo khối giữa chừng (khung 0 có chuyển động), thả xuống chừa khe, MochiKuma lấp khe, hàng nổ | **pov: you invite bae to co-op** (tô `"bae"` hồng `#d9668c`) | `pick` 0.0, `place` 0.6, `partnerPlace` 1.2, `clear` 1.3 | Thấy rõ khay 2 khối của mình + ô `MochiKuma` |
| 2.0–5.0 | **Phối hợp ngọt ngào:** 2 lượt xen kẽ mình chừa khe, MochiKuma lấp, popup linh vật `Combo x2` rồi `Combo x3`, `TEAM SCORE` tăng | — | `pick`, `place`, `partnerPlace`, `clear`, `combo` | Nhịp cắt bám beat, tối đa 1.5s một cú |
| 5.0–7.0 | **Bẫy:** bàn còn hố 2×2 ngay giữa 2 hàng gần đầy. Bóng tím khối vuông 2×2 của MochiKuma hiện đúng trên hố (sắp xóa 2 hàng = `Combo x4`) | **bae: watch this** (chữ nhỏ, đặt sát bóng tím, ngoài bàn cờ nếu được) | `main_bgm` vẫn chạy | Punch-in chậm `100% → 115%` vào hố và bóng tím |
| 7.0–7.4 | **Phá:** bàn tay kéo nhanh khối thanh dọc của mình cắm vào **nửa trái** hố trước khi MochiKuma thả. Không hàng nào nổ, bóng tím biến mất | — | `pick` 7.0, `place` 7.35 | Bàn tay bám 1:1 khối đang bay (kéo thật, không `place` tức thì) |
| 7.4–9.4 | **Khoảng lặng:** freeze-frame 0.5s trên bàn vừa bị chặn, rồi chạy tiếp: MochiKuma đặt đại một khối chỗ khác, không nổ gì | **oops** (hồng, cạnh khối vừa thả, hiện 7.5–8.8) | BGM **cắt cụt** ở 7.4 (không fade). Chỉ còn `partnerPlace` lạc lõng ~8.6 | Không punch, không hiệu ứng, để khoảng lặng tự gây cười |
| 9.4–11.6 | **Cao trào:** khay partner đổi thành **`MochiKuma left`**, HUD hiện `Partner left · score no longer counts for Co-op` | — | Vẫn im lặng tới 10.4, BGM vào lại đột ngột ở 10.4 | Punch-in `112%` vào khay `MochiKuma left` trong 0.3s |
| 11.6–14.6 | **Endcard cũ (`card_10_endcard_clean.png`)** + lớp `Outro Dreamy` (`opacity 0.2`) | **Try it out on Roblox :D** | `main_bgm` fade-out `0.75s` | Giống hệt cuối video 2 và 3 |

**Hook dự phòng (A/B):** `pov: co-op with your bestie` (tô `"bestie"`), `me vs bae's combo` (tô `"combo"`). Chỉ đổi thẻ hook, phần còn lại giữ nguyên.

## 4. Hướng dẫn quay cho agent

Quay giống video 2: mẫu `Promo_540x960`, Fit to Window, ẩn Simulation bar, bộ quay `dxcam` 60 FPS điều khiển bằng file IPC. Mỗi nước của mình là **kéo thật** (`DragController.pick` → `movePointer` theo `RenderStepped` → `drop`) để bàn tay bám 1:1. Thư mục mới: `D:\TikTok\ChikaBlock_Promo\short_coop_pov\`.

### Đổi code tạm (chỉ trong lúc quay, không commit, `git checkout -- <file>` sau khi quay)

| File | Đổi | Mục đích |
|---|---|---|
| `src/server/Services/CoopService.luau:703` | `newBot("CoopBot", "MochiKuma")` | Tên bot (như video 2) |
| `src/server/Services/CoopService.luau:597` | `task.wait(math.min(0.5, 0.4 / state.rate))` → `task.wait(1.4)` | Bóng tím đứng đủ lâu (1.4s) để người xem đọc kịp và mình kịp cắm khối vào trước |
| `src/client/Controllers/DebugController.luau` | Thêm lệnh tạm `coop setboard` gọi `CoopSession.resetBoard(board, pieces)` (hàm tutorial đang dùng) qua một lệnh server tạm | Dựng sẵn bàn cho cảnh bẫy, không phải chờ may rủi |

### Bàn dựng sẵn cho đoạn 2.0–9.4s
`resetBoard` đưa combo về 0, nên dựng bàn **trước** đoạn phối hợp (2.0s) và chơi luôn trên bàn đó tới cảnh phá. Yêu cầu:
- Có sẵn 3 khe "mình chừa, MochiKuma lấp" để lên `Combo x3` trong đoạn 2.0–5.0.
- Sau đó còn **hố 2×2 ở giữa hai hàng chỉ thiếu đúng hố đó**, và trong khay MochiKuma có khối vuông 2×2.
- Khay mình có **thanh dọc 3 ô** đặt được vào cột trái của hố (cần ô phía trên hố còn trống) mà **không làm đầy hàng nào**.
- Sau khi bị chặn, các khối còn lại của MochiKuma **không còn chỗ nào xóa được hàng**, để nước đặt lại của bot là nước "đặt đại".
- Bot dùng `CoopTutorial.freePlayMove` (chọn nước tốt nhất): chạy thử bàn một lần không quay để chắc bot ngắm đúng hố.

### Trình tự quay cảnh phá và cao trào
1. `ChikaServerDebug "coopbot" nil 0.9` để ghép bot, vào ván, `coop setboard`.
2. Chơi đoạn phối hợp. Khi bóng tím hiện trên hố, chờ ~0.6s (cho cảnh 5.0–7.0) rồi mới kéo thanh dọc vào hố.
3. Chờ bot đặt nước lạc, sau ~1s gọi `ChikaServerDebug "coopbot" nil nil leave`.
4. Kiểm tra trên bản quay: ván **vẫn tiếp tục** (không văng về menu), khay hiện `MochiKuma left`, HUD hiện dòng `Partner left`. Nếu ván bị kết thúc hay về menu thì dừng lại báo người dùng, không tự sửa luồng game.
5. Quay đoạn hook (0.0–2.0) ở một ván khác hoặc take khác nếu cần, miễn là cùng skin và có `MochiKuma` trong khay.

### Kiểm tra trước khi dựng
- `actual_fps` ~60, contact sheet không có tên test, không hint tutorial, không khung thua `No moves left`.
- Chữ `bae: watch this` và `oops` không đè bóng tím hay khối vừa thả (người xem phải thấy rõ hai thứ đó).
- Chỉ lưu project Concat, **chỉ xuất MP4 khi người dùng yêu cầu**.

## 5. Mô tả khi đăng (gợi ý)

| Mô tả | Hashtag |
|---|---|
| they were one block away from combo x4. tag your co-op partner (sorry in advance). ChikaBlocks on Roblox | `#roblox #coop #blockpuzzle #besties` |
