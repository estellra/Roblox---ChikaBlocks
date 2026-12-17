# Đặc tả UI Chính Thức: Toàn Bộ ARG ChikaBlocks (Chapter 01–05 & Ending)

> **NGUỒN CHUẨN DUY NHẤT (Single Source of Truth — Đã duyệt 100%).**
> Mọi bản nháp cũ gây xung đột đã bị xóa. Khi triển khai Luau hoặc review UI, **bắt buộc đối chiếu trực tiếp** tài liệu này cùng 4 file interactive HTML preview trong `docs/mockups/ch05/previews/` và asset PNG trong `docs/mockups/ch05/assets/`. **Không tự suy diễn, không thêm/bớt phần tử ngoài đặc tả.**

---

## 0. Quy ước chung & Danh sách CẤM làm sai

### 0.1. Thiết bị hỗ trợ (Chỉ 3 khung — KHÔNG làm Mobile ngang)

| Khung | Kích thước | Quy tắc bắt buộc |
|---|---|---|
| **PC ngang** | `1920×1080` | Trừ vùng an toàn thanh Roblox `58 px` phía trên (`IgnoreGuiInset` chỉ dùng cho nền trời/wallpaper) |
| **Mobile dọc** | `390×844` | **Chỉ hỗ trợ bản dọc** (`Gui.luau`). Board `8×8` khóa theo cạnh ngắn để không tràn ngang. Nút chạm cao tối thiểu `44 px` (`Theme.MinTouchTarget`) |
| **Console / TV** | `1920×1080` | Chữ nhỏ nhất `24 px`, viền chọn tay cầm **vàng `#ffd36e` dày 3–4 px**, hiện badge phím `A` / `B` / `Y` / `L1` / `R1` / `Menu` và thanh gợi ý điều khiển |

### 0.2. Luật kỹ thuật & Bảo mật
- **Chữ do server gửi (`ArgContent.luau`):** không vẽ chữ vào ảnh PNG. Mọi chuỗi tiếng Anh phải khớp **nguyên văn** bảng thoại bên dưới.
- **Chống spoil:** các ảnh tiết lộ cốt truyện (`picture-ending-tiles-1024.png`, `picture-keepsake-crayon-1024.png`, nhạc hộp) upload dưới Group/tài khoản ẩn inventory và chỉ gửi ID từ server qua `ArgEvent` (không đặt cứng trong `Theme.luau`).
- **Thứ tự lớp (`ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling`):**
  - `DisplayOrder = 11`: Liminal Lobby
  - `DisplayOrder = 15`: Final Game / Block Rain
  - `DisplayOrder = 20`: Invite 1A Overlay (phải luôn nằm **TRÊN** board và lớp block rơi — không bao giờ bị che!)
  - `DisplayOrder = 25`: `EchoLine` (chữ Echo & 7 câu thoại Ending)
- **Reduce Motion (`GuiService.ReducedMotionEnabled`):** tắt rung, tắt chớp/flicker mascot, tắt trôi đom đóm/gió/khối bay, tắt chuyển cảnh chậm (bức tranh 64 ô & lớp phai hiện ngay; mọi fade rút còn `0s`).
- **Tông chung cho mọi câu `EchoLine`: giống hệt kiểu 7 câu thoại Ending (B6)** để đọc được cả trên board kem. Không dùng nền đen đặc 55 %, không đặt hộp nền sau chữ.
  - Lớp phủ `#1d1720` **28 %** cả màn (`BackgroundTransparency = 0.72`).
  - Chữ trắng kem **`#f4eef2`**, đậm, căn giữa màn hình, rộng tối đa `672 px`, giãn dòng thoáng.
  - Cỡ chữ: PC `24 px`, Mobile dọc `18 px`, Console/TV `30 px` (extra bold).
  - Bóng đổ mềm `0 2px 12px rgba(18, 12, 24, 0.92)` (trong Roblox: một lớp chữ `#120c18` lệch `2 px` xuống dưới, trong suốt ~`0.3`, đặt sau chữ chính).

### 0.3. Danh sách CẤM làm sai (Strict Anti-Requirements)
- ❌ **CẤM** thêm nút `Slow` vào Final Game / Block Rain (đã bỏ).
- ❌ **CẤM** cắt sang 2 màn đen đề tặng hoặc ghi credit ở Ending (đã bỏ hoàn toàn).
- ❌ **CẤM** dùng chữ `"Back"` cho nút kết Ending (bắt buộc là **`One more game?`**).
- ❌ **CẤM** dùng bàn tay tutorial hoặc mũi tên OS cứng cho con trỏ ảo (bắt buộc dùng **Cursor `3A-2`**).
- ❌ **CẤM** dùng viền nét đứt (`dashed`) cho các nút bấm trong Liminal Lobby (dùng nút Clay liền nét phai nắng).
- ❌ **CẤM** làm Liminal Lobby theo phong cách kinh dị/ma ám (phải là cảm giác **bị bỏ quên, bào mòn bởi thời gian**).
- ❌ **CẤM** tạo ô glitch trên mặt board 8×8 của Final Game (tránh người chơi hiểu nhầm cần đặt khối vào ô glitch).
- ❌ **CẤM** dùng khối 3D hoặc thêm khối màu vàng ở Menu Kỷ Vật (chỉ có **ngôi nhà pixel 2D phẳng** + **đúng 2 khối pixel 2D phẳng màu hồng & xanh**).
- ❌ **CẤM** vẽ hiệu ứng tia sáng/hào quang ánh trăng trên Menu Kỷ Vật (chỉ giữ gió đêm + đom đóm).
- ❌ **CẤM** hiện mascot hoặc dòng `"Drag blocks. Clear lines. Stay cozy."` ở Menu Kỷ Vật (chỉ giữ nguyên ở Menu Thường).
- ❌ **CẤM** dùng icon cái áo cho nút Wardrobe (đổi thành nút chữ **`Cosmetic`**).
- ❌ **CẤM** dùng icon/emoji mặt trăng khuyết, chu kỳ mặt trăng hay chòm sao giả trên thẻ tri ân Cosmetic.
- ❌ **CẤM** thay đổi Mascot (`MascotAside`) hay tô viền/highlight khối cửa ở Silence Secret Menu (giữ **100% Menu & Mascot gốc**).
- ❌ **CẤM** hiện toàn bộ outline ngôi nhà trong Khối mờ hoặc The Third Player (Khối mờ chỉ hiện **1 mảnh ~4 ô** mỗi lần; Third Player chỉ đặt từng khối mờ rời với tên **`■■■`**).

---

## Phần A · Chapter 01–04 (`previews/ch01_04_arg_preview.html`)

### A1. Tờ Ghi chú trong Lobby & Bức tranh #11
- **3 kiểu tờ giấy đọc ghi chú phân biệt theo loại note:**
  1. **Ký ức thường (`#01`–`#14`, `#34`):** dùng 3 file PNG nền trong `512×512` dáng xé rách phi chữ nhật (`assets/note-scrap-a-512.png`, `note-scrap-b-512.png`, `note-scrap-c-512.png`), có vân sợi giấy, đường kẻ mờ, nếp gấp chéo, vết ố trà nhẹ và miếng washi tape pastel. Text màu `#4e3d4a` viết trực tiếp bằng code lên trên. Sau Ending (`#34`), nền giấy ấm sáng trở lại (`#fffbf0`).
  2. **`Development Note` (`#17`–`#28`):** giấy kẻ ô ly tím nhạt `#f3f0f8`, viền `#695d80`, đường lề dọc hồng nhạt bên trái, nhãn monospace `DEVELOPMENT NOTE` trong khung `#e4ddf2`, nội dung font monospace `#453c54`.
  3. **`Unsaved` (`#31`, `#33`):** nền giấy nhạt `#f6efec`, không dán băng dính, góc dưới phải mờ dần như tệp chưa kịp lưu (`alpha` giảm dần ở góc), tiêu đề `Unsaved_` có dấu gạch dưới `_` nhấp nháy chậm (`1.1s`), chữ nghiêng `#52434f`.
- **Bức tranh #11:** hiển thị **trọn vẹn bức tranh sáp màu Hướng B hoàn chỉnh** (`assets/picture-keepsake-crayon-1024.png`) trong khung giấy kem `#fffdf8` dán băng dính lavender — **KHÔNG có chữ** (không caption, không nhãn text đè lên hay phía dưới).

### A2. Silence Secret — Settings (`Music = 0%`) & Menu Im Lặng
- **Settings (`SettingsView.luau`):** khi kéo thanh `Music` về `0%`, hiện dòng chữ tiếng Anh `"It's quieter on the other side."` ngay dưới hai thanh trượt, chữ nghiêng cỡ nhỏ, màu xám tím `#756773`, **rất mờ (`opacity ≈ 0.34`, tức `TextTransparency ≈ 0.66`)**.
- **Menu Im Lặng (`MenuView.luau`):**
  - Giữ nguyên **100% bố cục, màu sắc và Mascot vui gốc** của Main Menu (`docs/mockups/phase6/06-menu-ranked-button.webp`). **Không đổi sang mascot buồn/nhìn nghiêng.**
  - Toàn bộ khối nền bay đều **đóng băng hoàn toàn**, chỉ còn đúng **1 khối tím lavender duy nhất vẫn trôi nhẹ** (biên độ chậm, dịu).
  - Khối trôi này **KHÔNG có viền đặc biệt, KHÔNG có halo, KHÔNG sáng lên khi hover chuột** — chỉ bấm trực tiếp vào (hoặc chọn trên Console) để nghe tiếng gió và mở Liminal Lobby.
  - **Ngoại lệ Console:** khi dùng tay cầm và khối này đang được chọn, hiện viền chọn vàng `#ffd36e` chuẩn của mục 0.1 (chỉ lúc được chọn bằng tay cầm; chuột và chạm vẫn không có viền).

### A3. Enter Code Echo (`RedeemView.luau`)
- Giữ **100% bộ art gốc trong `assets/redeem/`** (`bar.png`, `title.png`, `mascot.png`, `submit.png`, `deco_left.png`, `deco_right.png`) theo đúng tọa độ `ART = { x = 358, y = 346, w = 1290, h = 405 }`.
- Khi nhập code thường/code sai: giữ hành vi gốc (viền xanh quà thưởng / viền đỏ + rung).
- Khi nhập **code ẩn ARG (`status = "echo"` — `HELLO`, `WHO`, `WHERE`, `FRIEND`, `REMEMBER`, `NAME`, `STOP`, `WAKEUP`, `RIVER`, `GOODBYE`)**:
  - Không rung, không viền đỏ.
  - Phủ lớp tối tím dịu nhẹ toàn màn (`rgba(34, 24, 48, 0.22)`), hạ nhẹ độ bão hòa art sang tông tím sương mát.
  - Viền ô nhập chuyển màu tím khói `#a795d4` phát sáng dịu + vài hạt bụi sáng pastel trôi chậm lên trên.
  - Phát tiếng gõ khẽ (`knock`), hiện câu trả lời Echo trong hộp mềm `#f4effa` viền `#c9b6f2`, chữ `#52436b` bên dưới thanh nhập.

### A4. Trận với Echo — `■■■` (Chapter 02 · The Missing Player)
- **Bước 1 · Lời mời Duel `■■■`:** giữ nguyên bố cục thẻ lời mời Duel thật (`docs/mockups/phase6/03-duel-invite-card.webp`, nổi góc phải trên khi đang chơi solo, có 2 nút `Decline` trái + `Accept` phải và thanh đếm 30s) nhưng **chỉnh cũ kỹ, ngả màu giấy `#f5ede0` loang ố góc, hơi mờ ảo ở góc dưới phải và thỉnh thoảng glitch nhẹ** (lệch sắc hồng/xanh mảnh trên chữ `■■■`, kèm 1 đường cắt ngang mảnh).
- **Bước 2 · Trong trận VS `■■■`:** dùng đúng **giao diện PVP thật** (`docs/mockups/phase6/07-match-playing.webp` cho PC/Console, bố cục dọc chuẩn cho Mobile):
  - Trái: Board 8×8 lớn của người chơi + cột `IN` mờ. Khi đến lượt đặt sàn (`I4_H` ở Slot 1), vị trí đúng `(cột 2..5, hàng 6)` chỉ hiện **khung nét đứt màu xanh trời `#4c96cc`** trên nền xanh nhạt `22%`.
  - Phải: HUD `❚❚ · SCORE · TIME` → Thẻ đối thủ **`■■■`** (chấm tròn pastel mờ nhòe thay avatar, ẩn khiên rank bằng `---`, mini-board 8×8 tô dần ngôi nhà thiếu nền, nền thẻ hơi ngả cũ `#faf4ea`) → 3 khay ngang phía dưới có nút xoay `↻`.
- **Bước 3 · Kết trận:** khi đặt đúng `I4_H`, **KHÔNG hiện bảng `"You win! +Rank"` ồn ào**. Phủ lớp tối lặng `rgba(29, 23, 32, 0.44)`, hiện duy nhất dòng **`"You remembered."`** ở giữa màn hình và nút Clay xám dịu **`Continue`** (`[A]` trên Console).

### A5. Hiệu ứng trên Board (Chapter 01–03)
Tất cả chạy trên đúng **giao diện Solo / Co-op gốc** (`docs/mockups/skins/sketch-board-pc.webp` & `gem-board-mobile.webp`):
- **Rotate Secret (Ch.01):** bấm nút xoay `↻` thực tế trên khay khối (ngưỡng server 20 lần); khi đạt mốc, nhạc lặng và hiện dòng Echo (kiểu chung mục 0.2) theo `rotateStage` (`"Turning it won't make it fit..."` → `"I remember it differently."` → `"Why can't I remember?"`).
- **Khối mờ (`The Forgotten Move` / `The Board Remembers`):** mỗi lần xuất hiện **CHỈ thoáng hiện 1 mảnh nhỏ (~4 ô)** của pattern (ví dụ góc mái / sườn tường / khúc nền — **không bao giờ hiện toàn bộ outline cùng lúc**). Phong cách ô mờ: nền màu pastel trong suốt `~35%` + viền nét đứt cùng tông.
- **Khối lạ 6 ô (`The Wrong Piece` · `StrayPiece.luau`):** hình 6 ô rời `{0,0},{1,0},{2,0},{0,1},{2,2},{3,2}` màu tím tro **`#8b8196`** viền `#5f556b` (không thuộc bất kỳ skin nào) kèm bóng lệch kênh màu hồng/xanh nhẹ. Đè lên khay khối thật; khi kéo sẽ trôi đuổi chậm theo tay/chuột; lúc thả ra khối tan dần về trong suốt, khối thật lộ lại bên dưới, và dòng Echo **`"Not there."`** phải hiện rõ trên lớp trên cùng (`DisplayOrder = 25`).
- **The Third Player (Co-op AFK):** **KHÔNG vẽ outline ngôi nhà.** Chỉ thả **từng khối đơn bán trong suốt (`55%`)** lần lượt lên các ô trống của board Co-op, kèm **toast góc trên bên trái** (giống thông báo Co-op thật, nền `#f7f1f8`, viền `#9f8fb0`, chấm lavender nhấp nháy) với tên **`■■■`**:
  - `"■■■ placed a block."`
  - `"■■■ is waiting for someone..."`
  - Kết thúc bằng Echo giữa màn: `"No one joined."`

---

## Phần B · Chapter 05 & Ending

### B1. Liminal Lobby (`previews/ch05_revised_preview.html` · Tab 2)
- **Bản chất thiết kế:** chỉnh trực tiếp từ **Main Menu gốc** theo hướng **bị bỏ quên & bào mòn bởi thời gian** (trời phai nắng `#c6d3dd → #dedad4 → #ede6da`, lớp ố nhẹ patina — **không kinh dị**).
- **Biến đổi theo 5 giai đoạn tiến độ ARG (`chapter 1 → 5`):**
  - Càng mở nhiều chapter/easter egg, lobby càng sai lệch rõ hơn so với menu gốc (số ghi chú tăng, độ phai tăng, logo lệch/khuyết pixel rõ hơn, tần suất flicker mascot & sự kiện nền tăng).
  - Sau Ending (`chapter 6`): lớp phai biến mất, bầu trời ấm trở lại. Nút `Play` **vẫn còn nhưng mờ** như ở Ch.01–04, bấm không có phản hồi gì (không câu thoại, không vào ván); vẫn chọn được bằng tay cầm.
- **Toàn bộ nút bấm & tương tác:**
  - Dùng kiểu **nút Clay viền liền phai nắng** (**không dùng viền nét đứt**).
  - Góc trái trên (vị trí `Support us` cũ) đổi thành nút **`Wake up`** (quay về Menu chính; Console hiện `[B] Wake up`).
  - Mọi nút khác đều **bấm được nhưng mất chức năng gốc** (hiện hộp thoại lặng `#faf3e6` viền `#5b4d5a`):
    - `?` → `"I don't remember how this works anymore."`
    - `Ranked` / `Co-op` / `Leaderboard` → các câu tiếc nuối/mất trí nhớ ngắn (hoặc không thể kết nối).
    - `Cosmetic` → không phản hồi khi nhấn.
  - **Nút `Play`:** ở Ch.01–04 mờ cũ/chưa sẵn sàng; sang **Chapter 05** (khi mở đủ điều kiện) nút **`Play` thức tỉnh phát sáng vàng ấm** (`[A]` + viền vàng `#ffd36e` trên Console) → bấm vào vào ngay ván `"memory"` (không hộp xác nhận; chơi hết nước mà không xóa hàng nào — pacifist — kích hoạt Ending).
- **Chi tiết sống động đặc trưng (tắt khi bật Reduce Motion):**
  - **Logo `Chika Blocks`:** một vài chữ hơi lệch cao độ và khuyết vài pixel nhỏ.
  - **Mascot:** thỉnh thoảng nhấp nháy/biến mất trong **1 frame (~75 ms)** rồi hiện lại.
  - **Khoảng trống nhỏ bên cạnh mascot:** đôi khi hiện một **khối vuông màu hồng** nằm cạnh mascot + dòng chữ monospace chỉ chớp trong vài frame **`Waiting for ████`**.
  - **Con trỏ chuột thứ hai (phantom cursor):** dùng dáng mờ của Cursor `3A-2`, trôi chậm hơn con trỏ thật về phía mascot hoặc một nút bấm, rồi tan biến.
  - **Block nền rơi động:** các khối pastel nhạt rơi ngẫu nhiên từ trên xuống — một số rơi hết màn, một số rơi giữa chừng bị glitch tách mảnh rồi biến mất.

### B2. Lời mời ván cuối — Hướng 1A (`previews/ch05_gameplay_ending_preview.html` · Tab 1)
- **Bố cục:** thẻ kem `#fbf5ea`, viền `#4e3d4a` dày 3 px, kích thước `~340×150` (TV phóng to `~460 px`, chữ ≥ 24 px), nằm **tuyệt đối trên cùng (`DisplayOrder = 20`)** trên nền Final Game phai màu.
- **Nội dung:**
  - Avatar vuông nhỏ bên trái chứa khối màu lavender–hồng mờ nhẹ.
  - Dòng chữ từ server: `"■■■ invited you to play one last game."`
  - **Thanh đếm ngược 10 giây mỏng màu vàng bơ `#ffd36e`** co dần mượt mà từ 100% → 0%.
  - **Duy nhất 1 nút `Play`** (Clay hồng, Console có viền chọn vàng + badge `A`; không có nút Decline hay X). Hết 10 giây tự động nhận.

### B3. Final Game / Block Rain (`previews/ch05_revised_preview.html` · Tab 3)
- **Bố cục:** chỉnh trực tiếp từ **màn Solo In-Game gốc** (`Gui.luau`) theo phong cách cũ kỹ, mòn theo thời gian (PC ngang: board trái + cột phải HUD/tray; Mobile dọc: HUD trên → board 8×8 khóa cạnh ngắn ở giữa → hàng tray ngang dưới; Console: thêm viền chọn `#ffd36e` trên khối đang rơi + thanh gợi ý `R1/L1 Chọn khối · A Cầm/Thả · D-Pad Di chuyển · B Bỏ · Menu Pause`).
- **KHÔNG có nút `Slow`.**
- **Board 8×8:**
  - Tất cả 64 ô lưới giữ nguyên dạng ô sạch (**KHÔNG có ô glitch trên board**).
  - Phủ **vết ố vàng loang lổ bất đối xứng** (chế độ hòa trộn `multiply` nhẹ, mật độ vừa phải — đã giảm 40% so với bản nháp, loang tự nhiên tràn qua ranh giới ô chứ không tô vuông từng ô).
  - **Bóng ngôi nhà trên board:** ẩn hoàn toàn lúc đầu, chỉ hiện nét đứt rất mờ sau câu gợi ý #2.
- **HUD điểm số & nút Pause:**
  - Chữ nhãn `SCORE` bị khiếm khuyết thành **`SCOR_`** (thi thoảng glitch nhẹ).
  - Giá trị điểm **cố định luôn là `1314`** (không tăng dù đặt khối); lâu lâu glitch mất 1 ký tự trong `~200 ms` (`13█4`, `1 14`, `131░`, `░314`) rồi trở lại `1314` — người chơi luôn đọc rõ con số `1314`.
  - **Nhấn nút Pause `❚❚`** (hoặc nút `Menu` trên Console): không mở menu tạm dừng mà hiện câu Echo giữa màn tối nhẹ **`"Won't you finish this last game with me?"`** (giống hệt kiểu thông báo thả sai khối).
- **Khay khối (Tray):** không xóa trắng toàn bộ; giữ lại **2 thẻ tray cũ kỹ** + 1 dấu vết mờ ở vị trí #3:
  - Thẻ #1: nghiêng nhẹ `-1.3°`, giấy kem loang ố vàng nhẹ `#f2e8d5`, viền liền `#82767d`.
  - Thẻ #2: nghiêng nhẹ `+1.1°`, **mờ ảo tan biến một phần ở nửa góc dưới phải** kèm vài hạt bụi sáng trôi nhẹ ra ngoài.
  - Thẻ #3: chỉ còn khung dấu vết rất nhạt (`opacity 0.18`).
  - **Khay chỉ để trang trí:** không nhặt được, không nhận focus của tay cầm. Khối chỉ đến từ mưa.
- **Không có đường rời ván cuối:** không menu tạm dừng; `Esc` / `B` / `Menu` không thoát (Pause chỉ hiện câu Echo ở trên). Người chơi phải xếp xong nhà, hoặc tắt game; vào lại thì chơi lại từ Liminal Lobby.
- **Trạng thái & Gợi ý:**
  - Thả sai: Echo `"Not there, silly."` → 0,5s sau **Cursor 3A-2** kéo khối về vị trí gần nhất trong 0,9s (Sine in-out), khóa input trong lúc kéo.
  - 5 câu gợi ý (mỗi 20s không tiến triển): `"It was right in the middle."` → `"River always started with the roof."` → `"She said houses need pointy roofs."` → `"The walls went straight down."` → `"And the floor was mine. At the very bottom."`

### B4. Con trỏ ảo — Cursor `3A-2 Ethereal Fading Pointer` (`previews/ch05_tribute_preview.html` · Tab 3)
- **Assets sẵn sàng upload:** `assets/cursor-3a2-idle-128.png` (chỉ) & `assets/cursor-3a2-hold-128.png` (đang cầm).
- **Quy cách:** `128×128` PNG nền trong, **đồng bộ hotspot tại `(35, 28)`** ở cả 2 ảnh, đặt lệch `0,4` ô về phía dưới phải khối để không che ô đích.
- **Thẩm mỹ:** dáng con trỏ bo tròn mập pastel (chuyển sắc từ kem `#fffef9` → hồng `#fbe0ec` → lavender mờ `#c9b6f2`), có ngôi sao 4 cánh nhỏ ở giữa, viền mảnh hơi đứt quãng dần về phía đuôi và rải vài hạt bụi sáng pastel như sắp tan biến. Trạng thái cầm thu gọn nhẹ kèm quầng vàng ấm ở đầu trỏ.

### B5. Bức tranh Ending — Hướng A (`previews/ch05_gameplay_ending_preview.html` · Tab 2)
- **Asset:** `assets/picture-ending-tiles-1024.png` (`1024×1024` — 64 ô bo góc vân sáp màu giữ đúng ma trận 8×8 `ArgPatterns.luau`, ngôi nhà nằm đúng hàng 2–7, cột 2–7).
- **Nhịp chuyển cảnh:**
  1. Xếp xong nhà → mưa dừng, nhạc tắt, đứng yên `2,5s`.
  2. Echo nói `"Oh... that's how it looked."`.
  3. Lớp phai `#efe4d2` tan từ `45% → 0%` trong `1,5s`.
  4. 64 ô tô dần từ trái sang phải, trên xuống dưới (`0,035s/ô`, fade `0,4s/ô`, tổng `~2,6s`) hòa vào bức tranh hoàn chỉnh (với Reduce Motion: hiện ngay lập tức).

### B6. Hội thoại Ending & Nút Kết (`previews/ch05_gameplay_ending_preview.html` · Tab 3)
- **KHÔNG cắt sang 2 màn đen. KHÔNG thêm credit.** Toàn bộ hội thoại diễn ra trực tiếp trên bức tranh Hướng A đã hoàn thành với lớp tối nhẹ `rgba(29, 23, 32, 0.24–0.28)`.
- **7 câu thoại chính thức (cập nhật nguyên văn vào `ArgContent.ENDING.lines`):**
  1. `"I remember now."`
  2. `"The little house."`
  3. `"How you always put the pink one by the window."`
  4. `"How we would argue over the blocks."`
  5. `"I was afraid I'd forget all of that."`
  6. `"Maybe that doesn't matter anymore."`
  7. `"Thank you [player_name], for helping me remember."` *(chú ý dấu phẩy sau `[player_name]` — thay `[player_name]` bằng DisplayName người chơi)*
- **Đoạn kết:** sau câu thứ 7, lớp tối nhẹ dịu dần xuống gần `0%` để bức tranh sáng rõ hoàn toàn, và nút Clay xám nhạt **`One more game?`** mờ dần hiện lên ở cạnh dưới (không che ngôi nhà; Console tự focus nút này với viền vàng `#ffd36e` + badge `A`, chấp nhận `Enter` / `A` / `Esc` / `B`).
- **Bấm `One more game?`:** về **Main Menu** của game. Lúc ghi `ending`, server đã cấp và **tự mặc** toàn bộ gói tri ân (B7: `Memory Blocks v2`, `Moonlit Keepsake`, `River's Sketchbook`, `Paper Stars & Moonlight`, `Music Box`, danh hiệu `✦ Remembered`), nên Main Menu hiện ngay Menu Kỷ Vật (B8), và những lần vào game sau vẫn vậy cho tới khi người chơi tự đổi trong Cosmetic.

### B7. Cosmetic Tri Ân — `✦ A gift from River?` (`previews/ch05_tribute_preview.html` · Tab 1 & 4)
- **Nút mở từ Menu:** nút chữ **`Cosmetic`** (bỏ icon áo).
- **Thẻ Tri Ân:**
  - Nhãn **`✦ A gift from River?`**.
  - Tông **ánh trăng trắng dịu & sương lavender thanh thoát** (không chói). Trang trí bằng nét vẽ mảnh trong suốt (đám mây sương, ngôi sao mảnh, tờ giấy note trôi và đom đóm chuyển động — **không dùng icon/emoji mặt trăng**).
  - Khi nhấn `Use`: hiệu ứng phát sáng dịu + toast ngắn **`✦ Equipped`** (không lặp tên thẻ để tránh dài).
  - Trên Console: chuyển tab bằng `L1` / `R1`, nút `A` Equip, nút `B` Đóng, thẻ tri ân có viền chọn vàng.
- **Trọn bộ phần thưởng tri ân (đủ các slot `Cosmetics.luau`, `source = "secret"` — không có giá, chỉ hiện sau khi sở hữu):**
  1. **BlockSkin — `Memory Blocks v2`:** phong cách Polaroid pastel phai nắng, vân giấy + 9 biểu tượng kỷ niệm (Mặt trời, Mây, Giấy note, Mầm cây, Ngôi nhà hồng, Sao 4 cánh, Nốt nhạc hộp, Trái tim, Khung Polaroid) + hiệu ứng Flash / Afterimage / Ribbon / Stardust. Atlas chuẩn `BlockSkins.luau` (`992×992`, 3×3 `tile=320`, `gap=16`): `assets/memory-blocks-v2-atlas.png` + `assets/memory-blocks-v2-manifest.json`.
  2. **Wallpaper — `Moonlit Keepsake`:** ảnh preview trên thẻ dùng bầu trời sao `assets/wallpaper-starlit-preview.png` crop dọc `54%` (thấy trọn đầu & thân 2 nhân vật); nền thực tế trên Menu là đêm trăng tròn (`assets/wallpaper-moonlit-keepsake-pc.png` & `wallpaper-moonlit-keepsake-mobile.png`).
  3. **BoardTheme — `River's Sketchbook`**, **ComboFx — `Paper Stars & Moonlight`**, **Sfx — `Music Box`**, và danh hiệu **`✦ Remembered`**.
- **Chữ trên thẻ: toàn bộ tiếng Anh.** Mỗi món có thêm **dòng mô tả** (thuộc tính mới `description` trong `Cosmetics.luau`), chữ nhỏ `#736582` ngay dưới tên thẻ. Món miễn phí mặc định không có mô tả riêng thì hiện `Default`.

  | Món | Slot | Mô tả (nguyên văn) |
  |---|---|---|
  | Sky | Wallpaper | `Default` |
  | Moonlit Keepsake | Wallpaper | `A full moon, drifting fireflies, and two friends who stayed.` |
  | Memory Blocks | BlockSkin | `Faded pastel blocks, each keeping a little memory.` |
  | River's Sketchbook | BoardTheme | `Pages from River's sketchbook, held down with washi tape.` |
  | Paper Stars & Moonlight | ComboFx | `Paper stars and moondust, falling slowly.` |
  | Music Box | Sfx | `Soft music box notes for every move.` |

- **Hình nền "Picture" cũ (64 ô, id `promise`) không còn trong Wardrobe:** slot Wallpaper chỉ có `Sky` và `Moonlit Keepsake`. Bức tranh sáp màu chỉ hiện qua Mini Easter Egg (B8).

### B8. Menu Kỷ Vật sau Ending vs Menu Thường (`previews/ch05_revised_preview.html` · Tab 1 & `ch05_tribute_preview.html` · Tab 2)
- **Menu Thường (khi mặc `Sky` mặc định):** giữ nguyên **Mascot** và bố cục các nút ở giữa màn hình như cũ; **KHÔNG** hiện ngôi nhà hay cặp khối ở góc dưới khi chưa ở chế độ Kỷ vật.
- **Menu Kỷ Vật (khi mặc `Moonlit Keepsake`):**
  - **Bỏ Mascot** và **xóa dòng tagline** `"Drag blocks. Clear lines. Stay cozy."`.
  - **Hình nền:** PC dùng `wallpaper-moonlit-keepsake-pc.png` (giữ được cả mặt trăng phía trên và thảm cỏ phía dưới, chia bố cục Logo trái / Nút phải để không che 2 nhân vật ngồi giữa); Mobile dọc dùng `wallpaper-moonlit-keepsake-mobile.png` giữ nguyên tỉ lệ vuông gốc (Logo trên, nút dưới).
  - **Bảng màu tiêu đề & nút:** hài hòa đêm trăng (`Chika` màu `#fffbe6`, `Blocks` màu `#ffbe78`, viền `#0b1e4d`, huy hiệu `Lv 5 · ✦ Remembered`, nút `Cosmetic` text).
  - **VFX Live2D:** chỉ giữ **làn gió đêm lướt nhẹ** và **đom đóm bay sáng nổi rõ trên cả PC lẫn Mobile dọc** (không để nút che mất đom đóm trên Mobile; **đã bỏ hoàn toàn tia sáng/hào quang ánh trăng**).
  - **Kỷ vật góc dưới trái:** **ngôi nhà pixel 2D phẳng đúng hình The Promise** (20 ô = 5 khối người chơi đã xếp ở ván cuối, `ArgPatterns.PROMISE_ROWS`: mái lavender `#c9b6f2` / tường hồng `#f7b6cf` / nền xanh `#8ccfff`, **không có cửa** — khác ngôi nhà 16 ô có cửa trong preview) + **đúng 2 khối pixel 2D phẳng màu hồng & xanh** trôi nhẹ cạnh nhau (chạm vào cặp khối thì nảy nhẹ + vang tiếng music box; **không dùng 3D, không thêm khối vàng**).
  - **Mini Easter Egg:** nhấn vào ngôi nhà pixel góc dưới trái (hoặc nút `Y` trên Console) bật khung Polaroid nghiêng nhẹ `-1.2°` hiện **bức tranh sáp màu Hướng B** (`assets/picture-keepsake-crayon-1024.png`).

---

## Phần C · Danh mục File Nguồn Chuẩn (`docs/mockups/ch05/`)

### 1. Interactive HTML Previews (`docs/mockups/ch05/previews/`)
| File | Phạm vi chuẩn |
|---|---|
| `ch01_04_arg_preview.html` | Toàn bộ Chapter 01–04 (Notes + #11, Silence Settings/Menu, Enter Code Echo, Duel `■■■`, Board FX) |
| `ch05_revised_preview.html` | Menu Kỷ Vật (Live2D gió/đom đóm), Liminal Lobby (5 giai đoạn ARG), Final Game (`1314`, Pause Echo, board ố nhẹ) |
| `ch05_gameplay_ending_preview.html` | Lời mời 1A, Chuyển cảnh Bức tranh 64 ô (Hướng A), 7 câu thoại Ending + nút `One more game?` |
| `ch05_tribute_preview.html` | Cosmetic Tri Ân (`✦ A gift from River?`), Cursor `3A-2`, Memory Blocks v2, so sánh Menu Kỷ Vật vs Menu Thường |
| `ch05_revised_preview_v1_backup.html` | *(Chỉ là bản sao lưu cũ giữ theo yêu cầu để phòng revert — KHÔNG dùng làm spec triển khai)* |

### 2. Production PNG Assets sẵn sàng upload Roblox (`docs/mockups/ch05/assets/`)
- **Con trỏ 3A-2 (`128×128`, hotspot `(35, 28)`):** `cursor-3a2-idle-128.png`, `cursor-3a2-hold-128.png`
- **Memory Blocks v2 Atlas (`992×992`, 3×3 `tile=320`, `gap=16`):** `memory-blocks-v2-atlas.png`, `memory-blocks-v2-manifest.json`
- **3 Nền giấy Note xé rách (`512×512`, nền trong, 0 chữ):** `note-scrap-a-512.png`, `note-scrap-b-512.png`, `note-scrap-c-512.png`
- **Bức tranh Ending & Easter Egg / Note #11 (`1024×1024`):** `picture-ending-tiles-1024.png` (Hướng A), `picture-keepsake-crayon-1024.png` (Hướng B)
- **Board `River's Sketchbook` (`frameScale = 1.16`, khớp lưới `8×8` từng pixel):** `board-river-sketchbook-frame-1024.png` (gộp sẵn băng dính), `board-river-sketchbook-page-clean-1024.png` (nền giấy tách riêng), `board-river-sketchbook-preview-512.png` (`512×320`), `washi-tape-pink-256.png`, `washi-tape-lavender-256.png`, `board-river-sketchbook-manifest.json`
- **Wallpaper Kỷ Vật:** `wallpaper-moonlit-keepsake-pc.png` (`1024×576`), `wallpaper-moonlit-keepsake-mobile.png` (`736×736`), `wallpaper-starlit-preview.png` (`1000×562`)

### 3. Ảnh tham chiếu tĩnh đã duyệt (`docs/mockups/ch05/`)
`01-invite-option-a-bar.jpg`, `03-cursor-3a2-ethereal.jpg`, `04-picture-option-a-tiles.jpg`, `04-picture-option-b-crayon.jpg`, `06-wardrobe-tribute-moonlight.jpg`, `06-board-river-sketchbook.jpg`
