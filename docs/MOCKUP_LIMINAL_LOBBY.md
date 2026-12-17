# Đặc tả mockup: Liminal Lobby (làm lại giao diện)

> Tài liệu này để giao cho agent vẽ mockup mới cho **Liminal Lobby** ở từng phase của ARG. Nó chỉ thay phần **hình
> ảnh** của [MOCKUP_CH05.md](MOCKUP_CH05.md) mục B1 (Lobby) và A1 (tờ ghi chú). **Cơ chế, câu chữ và các mục CẤM ở
> MOCKUP_CH05 mục 0 vẫn giữ nguyên.** Khi mockup được duyệt, ghi lại bản chốt vào MOCKUP_CH05 rồi dựng lại
> `src/client/Views/LiminalView.luau` theo nó (giữ cơ chế).
>
> **Cập nhật 2026-12-17:** Lobby **không cần khớp layout của Main Menu mới**. Nó giữ bố cục menu cũ (`src/client/Views/LobbyMenuView.luau`, bản sao MenuView ở commit 27f5a3a): `Wake up` góc trên trái, `?` góc trên phải, logo + mascot bên trái, pill + cụm nút ở giữa, ghi chú hai bên. Các mục 0, 1, 3 bên dưới (dựa trên art menu mới) chỉ còn là gợi ý về chất liệu "làm cũ"; bố cục lấy theo menu cũ.
>
> **Cập nhật 2026-12-17 (lần 2): ghi chú không còn nằm trong phòng.** Bấm `?` thì hiện câu "Do you want to remember?"
> (chữ trôi trên nền tối, hai chữ `Yes` / `No`, không khung). `Yes` → màn **ký ức** đen kịt, ghi chú nằm rải trên một
> màn hình, con trỏ là đốm lửa ấm rọi sáng quanh nó (vệt sáng tối lại sau khoảng 2,5 giây). Xem mục 5.4. Bố cục phòng ở
> mục 3 bỏ "ghi chú hai bên"; mục 5.2 giờ là thẻ trong bóng tối.
>
> Ảnh hiện trạng (chụp trong Studio ngày 2026-12-17, khung 1480×833) nằm ở `docs/mockups/liminal/current/`. Ảnh nào có
> đuôi `-old` là chụp ngày 2026-12-15, trước đợt sửa lỗi hiển thị.

---

## 0. Vì sao làm lại

Lobby hiện tại là một **bản sao trơn** của Main Menu (`MenuView:hideArt()` bỏ hết icon, dải cờ và avatar), rồi phủ lên
một lớp màu xám và vài vệt ố hình bầu dục. Trong khi đó Main Menu thật đã có bộ art vẽ tay (`assets/menu/`): logo
`menu_logo.png`, mascot ngồi trên mây `menu_mascot.png`, các nút có icon, dải ruy băng `menu_ribbon.png` dưới tagline,
dải cờ, nền trời vẽ `menu_background.png` (xem `current/00-main-menu-today.jpg`). Đặt cạnh nhau thì Lobby trông như một
bản phác thảo chưa xong chứ không phải "menu cũ bị bỏ quên". Các chỗ xấu cụ thể:

- **Logo** đang vẽ bằng chữ (font Fredoka) chứ không phải ảnh logo thật. Lệch chữ và khuyết pixel là các ô vuông
  màu dán lên chữ, nên trông như lỗi render.
- **Lớp phai** là một màu xám-hồng phẳng phủ lên mọi thứ. Không có cảm giác ảnh cũ: không có hạt, không ngả màu, không
  loang.
- **Vết ố** trên nút là các hình elip một màu, cạnh sắc.
- **Ghi chú** là các thẻ `#NN` vàng giống nhau, dồn thành một cột lộn xộn bên phải, che lẫn nhau, không có chỗ đứng
  rõ ràng trong căn phòng.
- **Nút `Play` thức tỉnh (Ch.05)** chỉ là nút hồng bình thường, không nổi bật là "thứ duy nhất còn sống".
- **Hộp thoại** khi bấm nút mất chức năng là một hộp kem trơn với nút `...`.

---

## 1. Định hướng chung

- **Là Main Menu thật, nhưng bị thời gian bào mòn.** Giữ nguyên bố cục và bộ art của Main Menu hiện tại (logo trái,
  mascot trên mây dưới logo, cụm nút giữa, thẻ người chơi phía trên nút, ruy băng tagline phía dưới), rồi làm cũ nó
  như **một tấm ảnh chụp màn hình in ra để lâu**: phai nắng, ngả vàng nhẹ, hạt giấy, vài vết ố trà, góc bạc màu.
- **Bị bỏ quên, không kinh dị.** Buồn, yên, hoài niệm. Không máu, không bóng tối dày, không mặt méo, không chữ đỏ.
- **Càng về sau càng sai.** Mỗi phase lệch khỏi menu thật thêm một chút. Ch.06 (sau Ending) gần như trở lại menu thật,
  chỉ còn dấu vết nhỏ.
- **Căn phòng ký ức của A.** Các mẩu giấy ghi chú là "đồ vật" trong phòng: dán băng dính, kẹp, rải quanh mép màn
  hình, có chỗ đứng rõ ràng và không che nút.
- **Tông màu:** pastel của menu thật, hạ bão hòa và ngả về kem `#ede6da`, xám-xanh `#c6d3dd`, hồng tro `#e8dad9`.
  Viền nâu đậm `#4e3d4a` phai dần về `#8a7f86` ở phase sau.

---

## 2. Khung hình và ràng buộc kỹ thuật (Roblox)

### 2.1. Ba khung bắt buộc

| Khung | Kích thước vẽ | Ghi chú |
|---|---|---|
| **PC ngang** | `1920×1080` | Chừa `58 px` phía trên cho thanh Roblox (chỉ nền trời được tràn lên vùng này). |
| **Mobile dọc** | `390×844` | Không làm mobile ngang. Mọi nút chạm cao tối thiểu `44 px`. Không cuộn. |
| **Console / TV** | `1920×1080` | Chữ nhỏ nhất `24 px`. Ô đang chọn bằng tay cầm có viền vàng `#ffd36e` dày 3–4 px. Hiện badge phím (`[A]`, `[B]`). |

### 2.2. Những gì Roblox làm được và không làm được

- **Chữ luôn do code vẽ.** Không vẽ chữ của nút, pill, tagline, hộp thoại hay ghi chú vào ảnh (chữ đến từ server, xem
  mục 9). Riêng **logo** là art, được phép có chữ trong ảnh.
- **Font có sẵn:** Fredoka (tiêu đề, nút), Nunito Bold / ExtraBold (chữ thường), Roboto Mono Bold (Development Note,
  `Waiting for ████`). Không dùng được glyph `✦` (dùng `★`).
- **Gradient chỉ là gradient thẳng** (`UIGradient`). Không có gradient tròn, không có blur nền, không có
  `mask-image`. Vết ố mềm, quầng sáng, hạt giấy, mép rách phải là **ảnh PNG nền trong suốt** do mockup cung cấp.
- **Ảnh tối đa `1024×1024`.** Ảnh lớn hơn bị Roblox thu nhỏ. Ảnh phủ cả màn (nền, lớp hạt) vẽ ở `1024×576` (PC) và
  `576×1024` (mobile) rồi kéo giãn.
- **Nút là nút Clay của game:** mặt tròn góc, viền liền `#4e3d4a`, một "môi" dày phía dưới. Có thể đổi màu, đổi độ phai,
  thêm ảnh vết ố nằm trong mặt nút. **Không dùng viền nét đứt.**
- **Nghiêng được** từng phần tử (vài độ). Phần tử nghiêng vẫn cắt nội dung bên trong được (dùng `CanvasGroup`).
- **Ảnh 9-slice** dùng được cho khung kéo giãn (ruy băng, tờ giấy, thẻ ghi chú, hộp thoại): cần ghi rõ lề slice.

---

## 3. Bố cục chung (mọi phase)

Lấy bố cục của Main Menu hiện tại làm khung, rồi thay các phần sau:

| Phần tử Main Menu | Trong Lobby | Ghi chú |
|---|---|---|
| Nền trời vẽ | Cùng nền, làm cũ theo phase | Có thể thêm lớp hạt giấy / ngả vàng phủ cả màn. |
| Logo `Chika Blocks` (ảnh) | Logo cũ dần theo phase | Một vài chữ lệch cao độ, nghiêng, khuyết vài pixel. Cần **một ảnh logo cho mỗi mức** (mục 8). |
| Mascot ngồi trên mây | Giữ, mờ dần theo phase | Bên cạnh mascot chừa **một chỗ trống** cho "khối hồng" thỉnh thoảng hiện (mục 6.4). |
| Thẻ người chơi (avatar, `Lv`, thanh EXP, `Best`) | Giữ khung, **không hiện avatar** | Ô avatar trống hoặc mờ hẳn. Chữ trong pill quên dần (mục 4). |
| Nút `PLAY` (icon tam giác) | `Play` / `Play...` mờ cũ, Ch.05 thức tỉnh | Mất icon hoặc icon phai. |
| 4 ô `Ranked`, `Co-op`, `Leaderboard`, `Cosmetic` | Giữ vị trí, phai màu, vết ố, hơi nghiêng | Icon trên ô có thể phai hoặc bạc màu, không bắt buộc bỏ. Chữ do code vẽ. |
| Ruy băng tagline | Ruy băng cũ, bạc màu, có thể sờn mép | Chữ tagline theo phase (mục 9). |
| `Tutorial` (góc trên phải) | Đổi thành nút tròn **`?`** | |
| `Settings` (bánh răng) | **Ẩn** | |
| `Codes` | **Ẩn** | |
| `Support us` (góc dưới phải) | Đổi thành nút **`Wake up`** | Về Main Menu. Tay cầm: `[B]  Wake up`. |
| Dải cờ dưới `Support us` / `Tutorial` | Ẩn, hoặc chỉ còn một sợi dây đứt | Mockup tự chọn. |
| Khối pastel trôi trên nền | Thay bằng khối nhạt **rơi chậm** từ trên xuống (mục 6.4) | |
| (mới) Ghi chú | **5 đến 21 mẩu giấy** rải trong phòng | Không che nút, logo hay mascot. Mục 5.2. |

**Vùng cấm đặt ghi chú:** logo, mascot (kể cả chỗ trống bên cạnh), thẻ người chơi, nút `Play`, 4 ô nút, ruy băng,
nút `?`, nút `Wake up`. Ghi chú nằm ở khoảng trống còn lại (mép trái/phải, góc trên, dải dưới), và **phải đủ chỗ cho
21 mẩu** ở cả 3 khung.

---

## 4. Từng màn theo phase

Lobby **chỉ vào được từ Chapter 02** (cửa mở sau Chapter 01). Có 5 mức nhìn. Bảng tóm tắt, chi tiết ở dưới:

| | L2 · Ch.02 | L3 · Ch.03 | L4 · Ch.04 | L5 · Ch.05 | L6 · Sau Ending (Ch.06) |
|---|---|---|---|---|---|
| Độ phai | nhẹ | rõ | nặng nhất | nặng nhất | gần như hết |
| Nút | màu còn tươi, chưa ố | bạc màu, ố nhạt | bạc hơn, ố đậm hơn, môi nút mỏng | như L4, riêng `Play` thức tỉnh | tươi lại, chưa ố |
| Chữ nút `Play` | `Play` (mờ) | `Play...` (mờ) | `Play...` (mờ) | **`Play`** (sáng, sống) | `Play` (mờ, không làm gì) |
| Pill `Best` | `Best 1,2██` | `Best 1,2██` | `Best ----` | `Best ----` | `Best 1,2██` |
| Pill `Lv` | `Lv 9 · ...` | `Lv 9 · ...` | `Lv ? · Forgotten` | `Lv ? · Forgotten` | `Lv 9 · ...` |
| Tagline | `Drag blocks. ... Stay cozy.` | như L2, mờ hơn | `Stay... cozy.` | `Stay... cozy.` | `Drag blocks. ... Stay cozy.` |
| Số ghi chú | 5 | 11 (12 nếu có #11) | 16–17 | 19–20 | 20–21 |
| Sự kiện nền | mascot chớp | + khối hồng cạnh mascot, con trỏ ma | như L3, dày hơn | như L3, dày hơn | như L2 |

Số `9`, `1,200` trong pill là ví dụ: code dùng level và điểm cao nhất thật của người chơi, che 2 chữ số cuối bằng `██`.

### L2 · Chapter 02 — "Có gì đó hơi lạ"
- Trông gần như menu thật, chỉ như ảnh hơi phai: trời nhạt hơn một tông, hạt giấy rất nhẹ.
- Logo: 2–3 chữ lệch rất ít, khuyết pixel ở `h` và `k` (dòng `Chika`) và `o` (dòng `Blocks`).
- Mascot mờ khoảng 10 %.
- Nút còn màu tươi, nghiêng không đáng kể, chưa có vết ố.
- 5 ghi chú mới (#01, #02, #05, #06, #07), đều đang **phát sáng** (chưa đọc, mục 5.2).

### L3 · Chapter 03 — "Ký ức của A"
- Phai rõ: trời ngả kem xám, góc màn hình bạc màu hơn.
- Nút bạc màu (hồng tro, vàng cát, xanh xám, tím xám), mỗi nút có **một vết ố trà mềm** ở một góc khác nhau, nghiêng
  khoảng ±0,5–1°.
- Chữ `Play` thành `Play...`. Tagline mờ hơn.
- Logo lệch thêm, khuyết thêm pixel ở chữ `s` cuối.
- Thêm ghi chú #03, #04, #09, #10, #12, #13, và **#11** (bức vẽ ngôi nhà) nếu người chơi đã gặp The Third Player.
- Từ phase này mới có khối hồng cạnh mascot và con trỏ ma (mục 6.4).

### L4 · Chapter 04 — "Lý do"
- Phai nặng nhất: màu gần như kem xám, viền nút nhạt về `#8a7f86`, chữ nút xám `#6e636a`, **môi nút mỏng đi**, vết ố
  đậm hơn, nút nghiêng nhiều hơn (±1–1,5°).
- Pill quên hẳn: `Best ----`, `Lv ? · Forgotten`. Tagline còn `Stay... cozy.`.
- Logo lệch rõ nhất, khuyết thêm pixel ở chữ `B`.
- Mascot mờ khoảng 25–30 %.
- Thêm ghi chú #14 (giấy xé) và 4 **Development Note** #17, #19, #21, #24 (thẻ có thể có dấu hiệu riêng, ví dụ góc
  kẻ ô tím, để người chơi nhận ra "loại khác").

### L5 · Chapter 05 — "Ván cuối"
- Giống L4, trừ **nút `Play` thức tỉnh**: đây là thứ **duy nhất còn sống** trong phòng.
  - Màu đầy đủ như nút PLAY của menu thật, đứng thẳng (không nghiêng), không vết ố.
  - Một **quầng sáng vàng ấm `#ffd36e`** quanh nút, thở chậm (khoảng 1,1 s một nhịp).
  - Bấm vào là vào ván cuối ngay, không hộp xác nhận.
- Thêm ghi chú #28 (Development Note), #31 và #33 (**Unsaved**).

### L6 · Sau Ending (Chapter 06) — "Đã nhớ lại"
- **Lớp phai biến mất**, trời ấm và sáng lại như menu thật.
- Nút tươi màu lại, chưa ố. Chữ `Play` (không có `...`) nhưng **vẫn mờ** và bấm không có phản hồi.
- Logo gần như lành, chỉ còn 1–2 pixel khuyết. Ô khuyết phải mang màu trời sáng, không phải xám.
- Pill như L2.
- Thêm ghi chú #34 (giấy ấm `#fffbf0`).
- Cảm giác: yên bình, như căn phòng được mở cửa sổ.

---

## 5. Ghi chú: thẻ trong phòng và tờ đọc

### 5.1. Danh sách ghi chú theo chương

| Chương mở | Ghi chú | Kiểu tờ đọc |
|---|---|---|
| 02 | #01, #02, #05, #06, #07 | Giấy xé |
| 03 | #03, #04, #09, #10, #12, #13; #11 (chỉ sau The Third Player) | Giấy xé; #11 là bức vẽ |
| 04 | #14; #17, #19, #21, #24 | #14 giấy xé; còn lại Development Note |
| 05 | #28; #31, #33 | #28 Development Note; #31, #33 Unsaved |
| Sau Ending | #34 | Giấy xé, giấy ấm |

Số trên giấy có khoảng trống (không có #08, #15, #16...) là **cố ý**.

### 5.2. Thẻ ghi chú trong phòng
- Hiện tại: thẻ giấy vàng `#fff4d6`, chữ `#NN` font Fredoka 18 px, viền mảnh, mỗi thẻ nghiêng một góc khác nhau.
  Cao `52–76 px` tùy màn, rộng bằng 0,85 chiều cao.
- Mockup cần vẽ **4 trạng thái thẻ**:
  1. **Bình thường** (đã đọc).
  2. **Mới** (chưa đọc): viền vàng `#ffd36e` dày, sáng nhịp nhàng cho đến khi đọc.
  3. **Đang chọn bằng tay cầm**: viền chọn vàng 3–4 px của game.
  4. **Theo loại**: giấy xé / Development Note / Unsaved / bức vẽ nên khác nhau một chút (giấy, băng dính, góc kẻ ô)
     để người chơi đoán được trước khi mở.
- Thẻ là vật trong phòng: có thể dán băng dính, kẹp, ghim, chồng mép lên nhau một chút, nhưng **chữ số phải luôn đọc
  được** và không thẻ nào che hẳn thẻ khác.

### 5.3. Tờ đọc (mở khi bấm thẻ)
Nền phía sau tối nhẹ, tờ giấy ở giữa, rộng tối đa `440 px` (PC), nút `X` tròn ở góc trên phải (tay cầm: `B` để
đóng). Giữ nguyên 4 kiểu của MOCKUP_CH05 mục A1, chỉ cần làm đẹp hơn:

1. **Giấy xé** (#01–#14, #34): dùng 3 ảnh `docs/mockups/ch05/assets/note-scrap-{a,b,c}-512.png`. Hiện tại tờ giấy dẹt
   ngang (chữ dài, tờ rộng) nên ảnh vuông bị giãn, băng dính hơi dẹt (`current/07-note-scrap-01.jpg`). Nên vẽ lại
   thành **ảnh 9-slice**: mép xé và băng dính tách khỏi phần giữa (hoặc băng dính là một ảnh riêng), để giãn theo
   chiều ngang không méo. Ghi chú sau Ending (#34) giấy ấm `#fffbf0`.
2. **Development Note** (#17–#28): giấy kẻ ô tím nhạt `#f3f0f8`, viền `#695d80`, lề dọc hồng nhạt bên trái, nhãn
   monospace `#NN · DEVELOPMENT NOTE` trong khung `#e4ddf2`, chữ monospace `#453c54` (`current/08-note-dev-17.jpg`).
3. **Unsaved** (#31, #33): giấy `#f6efec`, không băng dính, góc dưới phải mờ dần như tệp chưa lưu, nhãn `#NN · Unsaved_`
   với `_` nhấp nháy, chữ nghiêng `#52434f` (`current/09-note-unsaved-33-old.jpg`).
4. **Bức vẽ #11**: tranh sáp màu `picture-keepsake-crayon-1024.png` trọn vẹn trong khung giấy kem `#fffdf8`, băng dính
   lavender, **không có chữ nào** (`current/10-note-drawing-11-old.jpg`).

Chữ ghi chú dài nhất khoảng 160 ký tự (#01). Tờ đọc phải chứa được 3–4 dòng ở PC và 6–7 dòng ở mobile.

### 5.4. Câu hỏi và màn ký ức (thêm 2026-12-17)
- **Câu hỏi** (`current/13-memory-ask-old.jpg`; ảnh này có lớp tối 65 %, bản hiện tại tối 85 %): chữ
  `Do you want to remember?` Fredoka 34 px `#f3ebf0` giữa màn, `Yes` / `No` 24 px bên dưới, không khung, hiện dần trên
  phòng đang tối đi. `No`, Esc, `B` hoặc bấm ra ngoài thì tắt; `Yes` thì tối hẳn rồi vào ký ức.
- **Ký ức** (`current/14-memory-dark.jpg`): nền đen `#000`, chỉ có các thẻ ghi chú, đốm lửa và chữ `Wake up` mờ góc
  trên trái. Đốm lửa: quầng cam `#ff8a33` → vàng nhạt `#ffd99a` đường kính ≈ 30 % chiều cao màn, rung nhẹ như nến, lõi
  trắng ấm 7 px, vài tia lửa bay lên. Hiện dựng bằng 10 vòng tròn chồng nhau nên còn thấy vân; mockup nên cho **một ảnh
  quầng sáng radial** (PNG 512 px nền trong suốt) để thay. Thẻ được rọi sáng dần từ phía gần đèn; thẻ ngoài vùng sáng
  tối hẳn. Ghi chú mới: một đốm vàng `#ffd27a` 6 px chớp chậm, khi được rọi thì có viền vàng.
- **Tờ đọc trong ký ức** (`current/15-memory-read-old.jpg`): dùng lại tờ đọc mục 5.3. Lớp tối phía sau hiện màu tím
  `Overlay` làm màn đen hóa xám tím; mockup nên quyết định lớp này trong ký ức (đề xuất: đen mờ).

---

## 6. Lớp phủ và sự kiện

### 6.1. Hộp thoại "nút đã mất chức năng"
Bấm một nút không còn tác dụng thì hiện một hộp nhỏ ở giữa (`current/06-lost-button-dialog.jpg`):
- Tiêu đề viết hoa là tên nút (`RANKED`, `CO-OP`, `LEADERBOARD`, `?`), câu thoại bên dưới, một nút đóng `...`.
- Hiện tại: nền `#faf3e6`, viền `#5b4d5a`. Mockup nên làm nó giống **một mẩu giấy / thông báo cũ** hơn là hộp hệ thống.
- `Cosmetic` và `Play` (khi mờ) bấm **không có phản hồi gì**.
- Câu thoại: mục 9.

### 6.2. Nút `Play` thức tỉnh (L5)
Xem L5. Cần một khung hình riêng cho trạng thái sáng nhất và tối nhất của nhịp thở, và trạng thái tay cầm
(`Play  [A]` + viền chọn vàng).

### 6.3. Tay cầm / Console
- Mặc định chọn `Play`. Các thẻ ghi chú chọn được bằng tay cầm.
- `[B]  Wake up` (về Main Menu), `Play  [A]`.
- Cần một mockup Console riêng cho **L4** (phase nhiều chữ mờ nhất), để kiểm tra chữ ≥ 24 px vẫn đọc được.

### 6.4. Sự kiện nền (tắt hết khi bật Reduce Motion)

| Sự kiện | Từ phase | Mô tả |
|---|---|---|
| **Mascot chớp** | L2 | Mascot biến mất 1 frame (~75 ms) rồi hiện lại. |
| **Khối hồng bên cạnh** | L3 | Một khối vuông hồng hiện dần ở chỗ trống cạnh mascot, khoảng 2,4 s rồi tan. Trong lúc đó chữ monospace `Waiting for ████` chớp vài frame ngay bên dưới. |
| **Con trỏ ma** | L3 | Một con trỏ mờ dáng Cursor `3A-2` (`cursor-3a2-idle-128.png`) trôi chậm về phía mascot hoặc một nút, rồi tan. |
| **Khối rơi** | L2 | Khối pastel nhạt rơi chậm từ trên xuống; khoảng một nửa vỡ vụn giữa chừng (mảnh xám tím `#857f93`) rồi biến mất. |

Mockup cần một khung hình có **khối hồng + `Waiting for ████`** và một khung có **con trỏ ma**, để người dựng biết vị
trí và độ mờ.

---

## 7. CẤM làm sai

Giữ toàn bộ mục 0.3 của MOCKUP_CH05, nhất là:
- ❌ Viền nét đứt cho nút trong Lobby.
- ❌ Phong cách kinh dị / ma ám (phải là bị bỏ quên, bào mòn bởi thời gian).

Thêm cho bản làm lại này:
- ❌ Vẽ chữ của nút, pill, tagline, hộp thoại, ghi chú vào ảnh.
- ❌ Đổi vị trí lớn của các nút so với Main Menu (người chơi phải nhận ra "đây là menu của mình").
- ❌ Hiện avatar người chơi.
- ❌ Hiện `Settings`, `Codes`, dải cờ còn nguyên, huy hiệu `+♥` hay badge "mới" của Main Menu.
- ❌ Ghi chú che nút, logo, mascot, thẻ người chơi hay ruy băng.
- ❌ Màu đỏ, chữ máu, mặt mascot méo hay buồn đáng sợ.
- ❌ Ở L6, làm Lobby tối hay buồn hơn L2.

---

## 8. Đầu ra mong muốn từ agent mockup

### 8.1. Ảnh mockup màn hình (PNG)
- `lobby-L2-pc.png`, `lobby-L3-pc.png`, `lobby-L4-pc.png`, `lobby-L5-pc.png`, `lobby-L6-pc.png` (1920×1080).
- `lobby-L2-mobile.png` … `lobby-L6-mobile.png` (390×844).
- `lobby-L4-console.png`, `lobby-L5-console.png` (1920×1080, có viền chọn và badge phím).
- `lobby-dialog-pc.png`, `lobby-dialog-mobile.png` (hộp thoại nút mất chức năng).
- `lobby-note-{scrap,dev,unsaved,drawing}-pc.png` và bản `-mobile` (4 kiểu tờ đọc).
- `lobby-note-cards.png` (4 trạng thái thẻ ghi chú × 4 loại).
- `lobby-moments.png` (khối hồng + `Waiting for ████`, con trỏ ma, khối rơi vỡ).
- `lobby-play-awake.png` (nhịp sáng nhất / tối nhất của nút `Play` L5).

Ảnh mockup đặt trong `docs/mockups/liminal/`. Chữ trong ảnh mockup dùng đúng câu ở mục 9 (đây là ảnh minh họa; khi
cắt asset thì bỏ chữ).

### 8.2. Asset cắt sẵn để đưa lên Roblox (PNG nền trong suốt, ≤ 1024 px)
Cắt các lớp **không có chữ** để code ghép lại:
- Logo cũ theo mức: `lobby-logo-L2.png`, `-L3`, `-L4` (L5 dùng chung L4), `-L6`.
- Lớp làm cũ phủ cả màn (hạt giấy, ngả vàng, góc bạc): một ảnh cho PC, một cho mobile; ghi độ trong suốt cho từng phase.
- Vết ố trà cho mặt nút (2–3 kiểu).
- Ruy băng tagline cũ (9-slice, ghi lề slice).
- Thẻ ghi chú theo loại (9-slice nếu cần) và băng dính / kẹp.
- Tờ giấy xé dạng 9-slice (ghi lề slice) và băng dính tách riêng.
- Khung hộp thoại (9-slice).
- Quầng sáng của nút `Play` thức tỉnh.
- (Tùy) mascot mờ / bạc màu nếu không làm được bằng độ trong suốt.

Kèm một bảng ngắn: tên file, kích thước, lề 9-slice (nếu có), dùng ở phase nào, độ trong suốt đề xuất.

---

## 9. Câu chữ nguyên văn (không đổi)

| Chỗ | Câu |
|---|---|
| Nút `?` → hộp thoại | `I don't remember how this works anymore.` |
| `Ranked` → hộp thoại | `No one is waiting in the queue anymore.` |
| `Co-op` → hộp thoại | `Waiting for a second player... (Last seen a long time ago.)` |
| `Leaderboard` → hộp thoại | `Only two names used to be written here.` |
| Nút đóng hộp thoại | `...` |
| Tagline L2, L3, L6 | `Drag blocks. ... Stay cozy.` |
| Tagline L4, L5 | `Stay... cozy.` |
| Pill level (L4, L5) | `Lv ? · Forgotten` |
| Pill level (L2, L3, L6) | `Lv <level> · ...` |
| Pill điểm (L4, L5) | `Best ----` |
| Pill điểm (L2, L3, L6) | `Best <điểm, che 2 số cuối bằng ██>` |
| Chữ cạnh khối hồng | `Waiting for ████` |
| Nút về menu | `Wake up` (tay cầm: `[B]  Wake up`) |
| Nút chơi | `Play` / `Play...` (tay cầm: thêm `  [A]`) |
| Ô `Cosmetic` | `Cosmetic` |
| Nhãn Development Note | `#NN · DEVELOPMENT NOTE` |
| Nhãn Unsaved | `#NN · Unsaved_` |

Một vài câu ghi chú để làm mẫu chữ trong mockup:
- #01: `We played the block game again today. She always grabbed all the pink and lavender pieces first. I never understood why she loved those colors so much.`
- #04: `I can't remember the last time we played this.`
- #34: `It does look like a house. River was right.`

Toàn bộ ghi chú: `src/server/ArgContent.luau` → `NOTES`.
