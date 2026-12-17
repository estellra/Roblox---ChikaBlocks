# Rút kinh nghiệm & Quy tắc bắt buộc khi quay/dựng video PR cho ChikaBlocks

Tài liệu này ghi lại toàn bộ sai sót đã xảy ra trong phiên quay & dựng video quảng cáo 60s (2026-12-05 → 2026-12-06) bằng **Roblox Studio MCP + `dxcam` + Concat**, để các session và agent sau **không lặp lại**.

---

## 1. Sai sót nghiêm trọng nhất: Tự ý đổi nơi lưu & ghi đè làm mất chỉnh sửa của người dùng

### Chuyện gì đã xảy ra
1. Người dùng yêu cầu lưu project ở ổ D (`D:\TikTok\ChikaBlock_Promo\`), nhưng `concat.exe --mcp` từ chối ghi ra ngoài `C:\Users\cdd` (`refused: D:\TikTok\ChikaBlock_Promo is outside where this API writes`).
2. Thay vì **dừng lại báo rõ giới hạn và hỏi ý kiến người dùng**, agent đã tự ý tạo thư mục làm việc song song ở ổ C (`C:\Users\cdd\ChikaBlock_Promo_Work\`), sau đó dùng `shutil.rmtree` + `shutil.copytree` chép đè nguyên thư mục sang ổ D.
3. Người dùng sau đó tự chỉnh sửa nhiều chi tiết trên project ở ổ D. Khi người dùng yêu cầu sửa riêng phần màn hình invite Co-op, agent lại chạy script **dựng mới lại từ đầu và ghi đè cả hai thư mục**, làm **mất toàn bộ phần người dùng đã tự chỉnh tay**.
4. Ngoài ra, agent đã chỉnh sửa đĩa và đóng tiến trình trong lúc cửa sổ **Concat GUI** đang mở sẵn project ở ổ C, dẫn đến xung đột autosave giữa RAM của Concat và file `project.concat` trên đĩa.

### Quy tắc bắt buộc cho mọi session / agent sau
- **Không tự ý đổi đường dẫn / tạo bản sao song song:** Nếu bất kỳ tool nào (Concat MCP, CLI, sandbox) từ chối ghi vào đường dẫn người dùng chọn (ổ D), **phải dừng lại báo đúng nguyên nhân và hỏi người dùng chọn phương án** trước khi tạo thư mục ở ổ C hay nơi khác.
- **Tuyệt đối không dùng `rmtree` / rebuild từ đầu để ghi đè một project đã bàn giao cho người dùng:** Luôn mặc định rằng người dùng **có thể đã chỉnh tay** trong project (Concat, Blender, Figma, v.v.). Khi cần sửa 1 cảnh:
  1. **Sao lưu** toàn bộ thư mục project hiện tại của người dùng sang bản backup có timestamp trước.
  2. Hỏi người dùng **lưu và đóng project** trong app GUI (không tự ý kill app hoặc sửa file khi GUI đang mở).
  3. Mở **chính file `project.concat` hiện có của người dùng** và chỉ thay đúng clip được yêu cầu (`clips_remove` với `ripple: false` + chèn clip thay thế vào đúng khung thời gian đó), **tuyệt đối không chạm vào các clip/track/chữ/âm thanh khác**.
- **Không tự ý xuất MP4 khi không được yêu cầu:** Nếu người dùng chỉ muốn làm việc trong project Concat, chỉ lưu `project.concat` (không chạy `export_start`).

---

## 2. Quy trình quay gameplay: FPS thấp (~10 fps) & đứt mạch do popup xin quyền

### Chuyện gì đã xảy ra
- Ban đầu agent dùng tool `video_capture` tích hợp sẵn trong **Roblox Studio MCP**. Thực tế tool này chỉ ghi ở **~9.8–10.1 fps (`384×688`)** và rớt tới ~150 frame / clip 30s (đặc biệt khi cửa sổ Studio bị che hoặc không focus), khiến video xuất 30 fps nhìn rất lag/giật.
- Khi chuyển sang quay 60 FPS bằng `dxcam`, agent gọi lệnh terminal `BypassSandbox` riêng cho từng clip, khiến hệ thống liên tục bật popup xin quyền → cướp focus của Roblox Studio và cắt ngang mạch quay.
- Không kiểm tra trước rằng shell nền `run_command` không chạy trên desktop tương tác (`VISIBLE WINDOWS: 0`), nên `dxcam` / `BitBlt` / `ImageGrab` gọi từ shell nền đều bị Windows từ chối quyền chụp màn hình.

### Quy tắc bắt buộc cho mọi session / agent sau
- **Không dùng `video_capture` của Roblox Studio MCP cho video quảng cáo / trailer.**
- **Quay 60 FPS liền mạch, 0 popup:**
  1. Cài đặt gói/công cụ theo đúng ổ đĩa người dùng yêu cầu (máy này dùng Python tại `D:\python\python.exe`, `dxcam` đã cài sẵn ở ổ D).
  2. Chạy daemon quay màn hình từ desktop của người dùng (`D:\TikTok\ChikaBlock_Promo\start_60fps_recorder.bat`) và điều khiển start/stop **hoàn toàn bằng `write_file`** vào file IPC (`capture_ipc\cmd.json`, `stop.flag`) — không gọi `run_command` giữa chừng để tránh bật popup và tránh làm mất focus Roblox Studio.
  3. Quay **1 mạch liền tục** toàn bộ các cảnh cần thiết, sau đó kiểm tra ngay `actual_fps` (phải đạt ~60 fps) và trích contact sheet kiểm tra trực quan trước khi dựng.
  4. Lưu ý kiểm tra & xử lý thanh icon đen Roblox ở góc trên trái viewport nếu cần hình sạch hơn.

---

## 3. Nội dung quay, ngôn ngữ & kiểm tra trực quan

### Chuyện gì đã xảy ra
- **Dữ liệu debug lộ liễu:** Cảnh màn hình invite Co-op dùng thẳng `ChikaDebug "coop people 4"` nên hiện `Player 1`, `Player 2`, `Player 3`, `Player 4` kèm 3 dòng bị mờ (`In a room`, `In tutorial`, `Joining...`) — nhìn lộ rõ là dữ liệu test.
- **Lệch vibe lời thoại:** Bản storyboard đầu viết theo kiểu trailer công ty / hype (*"and clearing lines feels SO good"*, *"wanted it to feel soft, pastel & chill"*), gây cảm giác giả/cringe so với yêu cầu **solo indie dev tự PR game** (*"hey check this game out"*).
- **Lỗi font/glyph:** Ký tự dấu chấm giữa `·` bị vỡ thành ô vuông `□` khi render bằng `Arial Rounded MT Bold` (`ARLRDBD.TTF`).
- **Lỗi lọc clip khi sửa cục bộ:** Khi tìm clip Co-op theo khoảng rộng `20.0 <= start <= 24.0`, điều kiện suýt chọn nhầm clip trước đó (`20.25s`, skin Sketch) thay vì clip Co-op (`22.0s`).

### Quy tắc bắt buộc cho mọi session / agent sau
- **Không bao giờ để dữ liệu test/dummy (`Player 1`, `Test`, `Loading...`) xuất hiện trong video PR:** Trước khi quay màn hình danh sách người chơi (Co-op, Leaderboard, PVP), đổi tên hiển thị sang tên tự nhiên kiểu người chơi thật (vd. `MochiKuma`, `YuzuTea`, `KokoBlocks`, `PeachyBun`), để phần lớn nút hành động ở trạng thái sẵn sàng và có thao tác tương tác thật (vd. bấm `Invite` → `Invited`).
- **Bám đúng tone indie dev:** Ngắn gọn, ngôi thứ nhất, tự nhiên, không phóng đại cảm xúc, không giải thích lại những gì người xem đã tự thấy trên hình.
- **Luôn kiểm tra trực quan bằng ảnh (`read_file` trên contact sheet / `preview_frame`):** Soi kỹ glyph font (tránh `·` với `ARLRDBD.TTF`, dùng `-`, `/` hoặc chấm vẽ hình tròn), kiểm tra vùng an toàn 9:16 (tránh che bàn cờ, tránh rớt từ lẻ 1 từ xuống dòng), tránh dính frame trắng lúc đổi skin.
- **Khi sửa cục bộ 1 clip trên timeline:** Luôn in ra toàn bộ danh sách clip (`id`, `start`, `duration`, `name`) và khớp chính xác cả `start` lẫn `duration` (hoặc `id`) trước khi xoá/thay thế.

---

## 4. Ghi chú kỹ thuật về Concat `0.2.13` (`D:\TikTok\Concat\concat.exe`)

- **Giới hạn ghi của MCP API:** `concat.exe --mcp` chạy chế độ `headless` và khóa `writesUnder: [\\?\C:\Users\cdd]` — **không ghi thẳng ra ổ D được**. Luôn báo rõ điều này cho người dùng trước khi quyết định cách đồng bộ file. *(Cách sạch để lưu thẳng ổ D mà không đụng ổ C: ghi trực tiếp JSON `project.concat` + `concat.json` vào thư mục đích trên ổ D sau khi người dùng đã đóng project trong GUI).*
- **Đơn vị thời gian chuẩn của `project.concat` là `705,600,000` ticks/giây (`44100 × 16000`):** Tuyệt đối không tính nhầm sang `1,411,200,000` (gấp đôi). Nhầm 2× sẽ kéo giãn toàn bộ clip, làm cursor chạy chậm gấp đôi và đẩy `offset` sang gấp đôi thời gian gốc (dễ cắt nhầm sang khung `No moves left` / Game Over!).
- **Bắt buộc phải có `concat.json` cạnh `project.concat`:** Khi mở thư mục bằng **Open Folder** trong Concat GUI, Concat kiểm tra file `concat.json` (`concat: "0.2.13"`, `name`, `video: {width, height, rateNum, rateDen, canvas}`). Thiếu file này Concat sẽ báo `<folder> is not a Concat project folder`.
- **Mã lane (`lanes`) trong `project.concat` BẮT BUỘC là `t<số nguyên>` (`t1`, `t2`, ..., `t15`) và không để 2 SFX chồng nhau trên cùng 1 lane:** Concat bỏ qua không giải mã âm thanh trên các lane đặt tên chứa chữ cái (như `t0a`, `t0b`), làm toàn bộ SFX trên lane đó bị im tiếng dù vẫn hiện trên timeline. Khi tách nhiều track SFX (vd. tách riêng `07 clear`, `08 combo`, `09 boardClear`), luôn đặt ID số `t9`, `t10`, `t11`... với thứ tự `order` hợp lệ và kiểm tra `cache\audio\` khi nghi ngờ mất tiếng.
- **Quay gameplay có bàn tay điều khiển:** Không đặt overlay bàn tay lên clip quay bằng lệnh `place` tức thì (khối teleport còn tay đi sau nhìn rất giả). Luôn quay bằng thao tác kéo khối thật mượt 60 FPS (`DragController.pick` → `movePointer` theo `RenderStepped` → `drop`), rồi bám tọa độ thực tế của khối đang di chuyển để bàn tay dính khít 1:1.
- **Quirk của `daemon_60fps.py` / `dxcam`:**
  1. Nếu `capture_ipc\cmd.json` còn sót `{"action": "quit"}` từ phiên trước, khi người dùng chạy lại `start_60fps_recorder.bat` script sẽ thoát ngay — cần xóa `cmd.json` thành `{}` trước khi nhờ người dùng bật lại.
  2. Sau khi `record` với `region` nhỏ, `dxcam` giữ vùng cũ khi gọi `grab(region=None)` — cần `record` nhanh `0.05s` toàn màn `[0, 0, 1920, 1080]` trước khi gọi `detect` lại khi đổi kích thước viewport.
  3. Dùng mẫu **`Promo_540x960`** (dọc 9:16 phẳng, `Fit to Window`, ẩn Simulation bar) cho khung quay `486 × 866` px không tai thỏ/bo góc đen và chữ HUD (`TEAM SCORE`, `With Partner`) to rõ hơn hẳn `1080×1920`.
  4. **Quay ngang FullScreen (PVP):** Không gọi `{"action": "detect"}` (vì `SW_RESTORE` làm thu nhỏ cửa sổ Studio), mà truyền thẳng `region` crop sát UI (`[136, 110, 1744, 1038]` → `1608×928` đạt `~57–59 FPS`, trong khi quay cả `1920×1080` chỉ được ~39 FPS). Luôn kiểm tra contact sheet từ giây `0` để phát hiện frame đầu bị DXGI giữ hình cũ; với bot Ranked lặp nhiều take trong ngày, `PairLimits` đánh dấu `Unrated` sau 2 trận với cùng `BOT_FIRST_USER_ID` — cần đổi tạm `BOT_FIRST_USER_ID` khi quay màn hình VS/kết quả Ranked (rồi trả lại `-8001` sau khi quay).
  5. **Tạo hiệu ứng phát sáng / mây bằng PIL:** Không dùng `GaussianBlur` trực tiếp lên layer RGBA có nền `(0,0,0,0)` (sẽ tạo viền quầng xám đen). Luôn vẽ độ mờ trên kênh `L` (alpha) riêng, blur kênh alpha đó rồi mới `putalpha` lên layer RGB thuần màu.
- **Tránh mở trùng GUI và MCP:** Không chạy `concat.exe --mcp` hoặc ghi đè `project.concat` lên cùng một thư mục đang mở trong Concat GUI (GUI sẽ autosave bản trong RAM đè lên file trên đĩa).
- **Quirk của JSON-RPC export:** `export_wait` bắn các progress notification không có trường `id` (cần lọc đúng `resp.get("id") == req_id`), và `export_status` đôi khi kẹt ở `running muxing` ngay cả khi file `.mp4` đã ghi xong hoàn chỉnh.

- **Ghi `cmd.json` bằng script Python (`json.dump` rồi `os.replace`), không bằng `echo` trong Bash:** đường dẫn có `\` bị Bash làm hỏng thành JSON sai; daemon gặp JSON sai sẽ ghi lỗi liên tục rồi **thoát hẳn** (phải nhờ người dùng bật lại `.bat`). Mẫu helper: `rec.py detect | record x1 y1 x2 y2 out max_sec | waitidle sec`.
- **Bộ quay chụp đúng vùng màn hình, không chụp riêng cửa sổ Studio:** cửa sổ nào đè lên (trình duyệt, app Claude) sẽ vào clip, kể cả nội dung riêng của người dùng. Trước mỗi take dài, nhờ người dùng đưa Studio lên trên cùng và để yên máy; quay thử 0.2s rồi kiểm tra độ sáng trung bình (~230) trước khi quay thật. Clip lỡ dính màn hình riêng thì xoá ngay.
- **`detect` có thể bắt nhầm vùng sáng khác** (ví dụ panel Claude). Khi Studio không đổi vị trí thì giữ vùng đã kiểm tra (`[575, 231, 1025, 1035]` cho `Promo_540x960` trên màn 1920×1080), không thay theo `detect` mới.
- **Xem khung thật của Concat mà không mở GUI:** `concat.exe --mcp headless` → `project_open {path}` (đọc được thư mục ổ D) → `preview_frame {path, time, width, height}` trả PNG inline → `project_close {path, save: false}`. Không lưu nên không ghi gì vào project.

---

## 5. Bài học thực chiến về nội dung & thuật toán Short (2026-12-16): Case study `short_rotation` (~1k view/24h) vs các short trước (~100–200 view)

### Dữ liệu đối chiếu thực tế
- **`short_rotation` (`23.4s`, đăng 2026-12-15):** đạt **~1,000 view chỉ sau 24 giờ**.
- **Các short trước (`short_coop` 17.4s, `short_pvp` 24.4s, `short_coop_pov` 13.4s, `ChikaBlocks_60s_60fps` 56.5s):** chỉ quanh mức **100–200 view**.

### 5 yếu tố tạo nên khác biệt lớn nhất

| Yếu tố | Các short trước (~100–200 view) | `short_rotation` (~1k view/24h) |
|---|---|---|
| **Khung 0 & tốc độ vào gameplay** | `short_coop` mất **3.6s** (menu invite + thẻ chờ); `short_pvp` mất **4.75s** (menu → loading → VS). | Vào thẳng **bàn cờ 8×8 gần kín** ngay ở `0.0s`, bàn tay đang kéo thanh 1×5 không vừa chỗ nào. |
| **Hook (0–3s)** | Câu trần thuật sặc mùi quảng cáo (*"This Block Puzzle game let you..."*, *"This Roblox Block Puzzle game has a PVP mode"*). | Câu hỏi trực diện ngôi thứ 2: ***"What would you do in this situation?"*** — đánh thẳng vào não người xem, buộc dừng lướt để giải đố. |
| **Mức độ đồng cảm (Product-Market Hook)** | Bán tính năng mới (Co-op, PVP) đòi hỏi người xem tốn công hiểu luật; màn PVP chia 2 bàn nhỏ hơi rối trên điện thoại. | Đánh trúng **nỗi đau toàn cầu của người chơi Block Blast** (ra thanh 1×5 + cục 3×3 lúc bàn gần đầy → chắc chắn Game Over), rồi bẻ lái bằng USP xoay khối (*"Normally this would be game over right?"* → *"What if you could rotate your blocks?"*). |
| **Tính liền mạch & đường cong giữ chân (Retention)** | Cắt ghép nhiều đoạn rời làm điểm nhảy bất nhất (`coop`: `58 → 30 → 134 → 72`; `pvp`: `286` nhảy sang `1,916`); trống chữ suốt 12–18s giữa nên mất mạch dẫn. | **1-take liền tục duy nhất** (`take1_60fps.mp4`, điểm tăng thật `1,380 → 1,475 → 1,567 → 1,606`, vượt Best `1,500`). Dẫn truyện 5 nhịp rõ ràng: **Tension** (2 lần `05 invalid` tắc) → **Twist** (zoom `1.18x` nút `Rotate: 1 free`) → **Mega Payoff** ở 55–75% video (3-line cross `Combo x2` → mở hố 3×3 → `+129 Combo x3` + `newBest` → bàn sạch trơn). |
| **Endcard & CTA** | Endcard dài (`short_coop_pov` chiếm **22.4%**, `short_coop` chiếm **17.2%**); CTA quảng cáo chung chung (*"Try it out on Roblox :D"*). | Endcard gọn **2.4s (10.3% thời lượng)**; CTA thách đấu ***"Can you do it better than me?"*** (kích cái tôi/comment) và **không gắn nhãn "Roblox" ngay hook đầu** (tránh bị lọc tệp người xem 16+/puzzle mobile; người tò mò có xu hướng comment hỏi tên game/nền tảng). |

### Quy tắc bắt buộc rút ra cho các short tiếp theo
1. **Giây `0.0s` phải vào thẳng gameplay đang có vấn đề/thế bí** — tuyệt đối không mở đầu bằng màn hình Menu, Loading hay thẻ chờ.
2. **Cấm giọng ad copy ở hook** (tránh *"This game has..."*, *"Check out..."*). Ưu tiên **câu hỏi mở nhắm vào `"you"`** đặt bài toán cụ thể trong 1–2 giây đầu (vd: *"What would you do...?"*, *"Is this even saveable?"*, *"What happens if you rotate a block 22 times?"*).
3. **Ưu tiên 1-take liền mạch** để bàn cờ và điểm số tăng thật 100%, giữ được cảm giác chân thật và giữ nguyên vòng lặp tò mò (open loop) cho tới cú payoff ở mốc 55–80% video.
4. **Dẫn mắt bằng caption theo nhịp câu chuyện + tương phản âm thanh** (thất bại/`invalid` hoặc im lặng → bẻ lái → bùng nổ `clear` + `combo` + `newBest`), thay vì chỉ để 1 dòng mở đầu rồi bỏ trống cả đoạn giữa.
5. **Giữ Endcard ≤ 2.5s (~10% tổng video)** và dùng **CTA kích tương tác/thách đấu** (*"Can you do it better than me?"*, *"Would you have saved it?"*, *"What did it say to you?"*) thay vì mời chơi chung chung.
6. **Lưu ý kỹ thuật nhỏ từ `short_rotation`:** Khi zoom bàn cờ (`scale 1.18`, `offset_y -0.072` ở giây `9.0–10.5s`), caption ở `offset_y -0.365` bị đè nhẹ lên con số `SCORE 1,380` — các video sau cần nâng nhẹ caption hoặc giữ mức zoom `~1.12x` và kiểm tra khung zoom trên contact sheet; ngoài ra chú ý tránh để lộ dòng giá Robux (`5 for R$ 25`) quá nổi nếu không cần thiết.

---

## 6. Tham chiếu đường dẫn trên máy hiện tại

| Thành phần | Đường dẫn |
|---|---|
| Âm thanh game gốc (3 BGM + 25 SFX) | `D:\TikTok\ChikaBlocksSounds\` (`BGM\`, `SFX\`) |
| Ứng dụng Concat | `D:\TikTok\Concat\concat.exe` |
| Python (đã cài `dxcam`, `cv2`, `PIL`, `win32gui`) | `D:\python\python.exe` |
| Bộ quay 60 FPS IPC | `D:\TikTok\ChikaBlock_Promo\daemon_60fps.py`, `start_60fps_recorder.bat` |
| Thư mục promo chính trên ổ D | `D:\TikTok\ChikaBlock_Promo\` (`raw_clips_60fps\`, `assets\`, `ChikaBlocks_60s_60fps\`, `short_coop\`, `short_pvp\`, `short_coop_pov\`, `short_rotation\`, `trailer_game_page\`) |
| Thư mục tạm cũ trên ổ C (chờ người dùng duyệt xoá) | `C:\Users\cdd\ChikaBlock_Promo_Work\` |
