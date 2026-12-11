# Đặc tả mockup: Chapter 05 và ending

Gồm 7 màn của M46 (bảng "Cần mockup UI" trong [PHASE10](PHASE10.md#cần-mockup-ui)) và nút Play của Lobby ở Chapter 05. Mỗi mục ghi:

- màn đó để làm gì và người chơi phải cảm thấy gì;
- khi nào nó hiện;
- những phần tử bắt buộc phải có, và các trạng thái của chúng;
- chuyển động và nhịp;
- điều khiển trên từng thiết bị;
- việc bạn được tự quyết, và việc bị code hoặc luật chặn.

Code hiện tại là giao diện tạm. Các con số "hiện tại" chỉ để bạn biết đang có gì, không phải yêu cầu.

## Quy ước chung

**Khung cần vẽ cho mỗi màn**

| Khung | Kích thước | Ghi chú |
|---|---|---|
| Máy tính ngang | 1920×1080 (vùng an toàn: trừ 58 px thanh Roblox phía trên) | Khung chính |
| Điện thoại ngang | 844×390 | Có tai thỏ ở hai bên: giữ nút cách mép ít nhất 48 px |
| Điện thoại dọc | 390×844 | Game có bố cục dọc (`Gui.luau`). Block Rain hiện **tràn ngang** ở khung này, xem mục 2 |
| Tay cầm / TV | 1920×1080, nhìn từ xa | Chữ nhỏ nhất 24 px, có viền chọn (selection) rõ |

**Luật không đổi được**

- **Chữ do server gửi.** Mockup không vẽ chữ vào ảnh. Mọi câu (lời mời, gợi ý, thoại, dòng cuối) là chuỗi trong `ArgContent` (server) và có thể sửa sau. Khung chữ phải chịu được câu dài nhất (câu thoại thứ 2 dài 117 ký tự).
- **Không spoil trước ending.** Ảnh dùng ở Block Rain và ending phải upload dưới Group hoặc tài khoản có inventory ẩn. Id ảnh chỉ nằm trên server và gửi kèm `ArgEvent` (Quyết định 13), không nằm trong `Theme.luau`.
- **Không có màn thua, không giới hạn thời gian, không có điểm.** Đừng thêm đồng hồ, điểm hay thanh tiến độ trông như của game thường.
- **Reduce Motion** (`GuiService.ReducedMotionEnabled`): mọi màn phải có phiên bản không trôi, không rung và không chớp. Fade được phép rút còn 0 giây.
- **Nút chạm** cao ít nhất 44 px (`Theme.MinTouchTarget`), cộng thêm phần đáy nổi của nút Clay.
- **Bộ màu** của bức tranh là màu của ngôi nhà, đã chốt ở `ArgPatterns.luau`:

  | Phần | Màu |
  |---|---|
  | Mái lavender | `#c9b6f2` |
  | Tường hồng | `#f7b6cf` |
  | Nền nhà xanh | `#8ccfff` |
  | Trời | `#bfe3ff` |
  | Mây | `#ffffff` |
  | Mặt trời | `#ffe9a8` |
  | Cửa | `#b98a6a` |
  | Cỏ | `#a9dc9a` |

  Lớp phai màu (giống ảnh cũ) là `#efe4d2`, trong suốt 45 %.

**Thứ tự lớp** (DisplayOrder):

| DisplayOrder | Lớp |
|---|---|
| 11 | Lobby |
| 15 | Block Rain |
| Cao hơn 15 | Dòng chữ của Echo (`EchoLine`) |

Vì `EchoLine` nằm trên cùng, mọi câu Echo nói trong Block Rain (câu sai chỗ, gợi ý, thoại ending) đều **làm tối cả màn** xuống 55 % màu `#1d1720` trong 2,2–7 giây. Mockup cần chốt điều này có chấp nhận được không, xem câu hỏi ở mục 2.

---

## 0. Nút Play trong Liminal Lobby (Chapter 05)

**Để làm gì:** lối vào ván "memory", ván không tính điểm. Người chơi không được báo trước rằng ván này khác.

**Khi nào hiện:** chỉ ở Chapter 05, trước ending. Sau ending nút biến mất.

**Hiện tại:** nút Clay "Play" ở góc phải trên (cách mép 12 px), cùng kiểu với nút Play ngoài menu.

**Cần mockup:**
- Nút này trông như một phần của căn phòng (ví dụ một khối, một tờ giấy ghi "one more?") hay là một nút UI thường.
- Có dấu hiệu "mới" khi Chapter 05 mở không, ví dụ viền sáng như ghi chú mới.
- Trạng thái thường, hover, nhấn, và được chọn bằng tay cầm.

**Ràng buộc:** bấm là vào ván ngay, không có hộp xác nhận. Nút phải tới được bằng tay cầm và nằm ngoài lưới ghi chú.

---

## 1. Lời mời ván cuối

**Để làm gì:** khoảnh khắc `■■■` gọi lần cuối. Thẻ này lặp lại lời mời Duel ở Chapter 02, nhưng lần này không có nút từ chối. Cảm giác cần có: êm, không hù dọa.

**Khi nào hiện:** ván memory hết nước mà chưa xóa hàng nào. Trình tự:
1. Câu "You didn't want to break them?" (qua `EchoLine`).
2. Thẻ lời mời hiện giữa màn, trên nền Block Rain đã phai màu.
3. Sau 10 giây thẻ tự nhận.

**Phần tử bắt buộc:**

| Phần tử | Nội dung | Ghi chú |
|---|---|---|
| Thẻ | Nền cho lời mời | Hiện tại 340×150, kem `#fffbf3`, viền `#4e3d4a` |
| Dòng chữ | "■■■ invited you to play one last game." | Từ server. `■■■` có thể tách riêng thành chỗ tên |
| Nút chấp nhận | "Play" | Chỉ một nút, không có Decline hay X |
| Chỗ ảnh đại diện | Ảnh của `■■■` | Không bắt buộc. Lời mời Duel thật có ảnh; ở đây để trống, nhòe hay bỏ hẳn? |
| Thanh đếm 10 giây | Thời gian còn lại | **Chưa có trong code.** Cần mockup chốt có hiện không, và trông thế nào (thanh co dần, vòng tròn) |

**Trạng thái:** đang chờ → đang đếm → tự nhận hoặc bấm Play (thẻ biến mất, mưa bắt đầu).

**Âm thanh:** tiếng `invite` có sẵn. Muốn tiếng khác thì ghi vào bảng Asset.

**Điều khiển:** Enter hoặc A nhận. Tay cầm không cần di chuyển lựa chọn vì chỉ có một nút. Chạm hoặc chuột bấm nút.

**Câu hỏi cho mockup:**
- Thẻ giống y lời mời Duel ở Chapter 02 (`CoopInviteView`) để người chơi nhận ra, hay khác đi để báo "lần cuối"?
- Nền sau thẻ: Block Rain đang phai màu (như hiện tại) hay tối hẳn?

---

## 2. Block Rain

**Để làm gì:** ván cuối. Không thua, không điểm. Khối rơi khắp màn và người chơi nhặt từng khối xếp vào ngôi nhà. Cảm giác cần có: chậm rãi, dịu dàng, như chơi cùng ai đó. Đây là màn quan trọng nhất của ending.

**Khi nào hiện:** sau khi nhận lời mời, kéo dài tới khi ngôi nhà xong.

**Phần tử bắt buộc:**

| Phần tử | Hiện tại | Cần mockup |
|---|---|---|
| Nền | Bầu trời menu và lớp phai `#efe4d2` 45 % | Giữ bầu trời phai hay khác (giấy, phòng tối). Lớp phai sẽ tan ở ending (mục 4), nên nền phải đẹp ở cả hai trạng thái |
| Board 8×8 | Ở giữa, vuông, cao 62 % màn, nền kem, ô trống như board thường | Kiểu board: giống board game thường hay khác (giấy kẻ ô, khung tranh). Ô trống trông ra sao |
| Bóng ngôi nhà | **Không có.** Người chơi chỉ biết hình nhà qua gợi ý và ghi chú #11 | Có hiện bóng mờ của nhà trên board không. Nếu có: hiện từ đầu, hay chỉ sau vài câu gợi ý |
| Khối đang rơi | Cỡ bằng ô board, đúng màu skin đang mặc, rơi 70–130 px/giây, tối đa 14 khối, mỗi 0,8 giây một khối | Cỡ và tốc độ (trên điện thoại khối có đủ to để chạm không). Có xoay, lắc hay bóng đổ không |
| Khối đang cầm | Nổi lên trên các khối khác | Phóng to, đổ bóng hay phát sáng khi cầm |
| Chỗ sẽ đặt | **Không có** | Có hiện bóng chỗ khối sẽ rơi xuống board khi kéo không (game thường có, xem `BoardView`) |
| Khối được chọn bằng phím | Viền vàng `#ffd36e` dày 3 px | Kiểu viền chọn cho tay cầm và bàn phím |
| Ô đã lấp | Tô màu như board thường | Có hiệu ứng nhỏ khi khối vào đúng chỗ không |
| Nút Slow | Nút Clay "Slow" 120 px, góc phải dưới. Bật thì đổi sang kiểu nút chính | Biểu tượng (rùa, đồng hồ cát) hay chữ. Vị trí trên điện thoại (trong tầm ngón cái) |
| Trạng thái Slow | Chỉ nút đổi màu; mưa chậm còn 20 % | Màn trông khác thế nào khi Slow: lớp màu, mờ viền, nhạc chậm, tiếng |
| Gợi ý điều khiển | **Không có** | Dòng nhỏ hoặc biểu tượng nút cho tay cầm (R1 chọn, A cầm/thả, X chậm, B bỏ) và bàn phím (Tab, Enter, mũi tên, Shift, Esc). Ẩn khi dùng chuột hoặc chạm? |

**Trạng thái của màn:**
1. **Mưa:** khối rơi, người chơi nhặt.
2. **Đang cầm:** một khối theo chuột hoặc ngón tay. Trên điện thoại khối nằm cao hơn ngón tay 1,2 ô để không bị che.
3. **Thả sai:** câu "Not there, silly.", rồi con trỏ ảo kéo khối đi (mục 3). Trong lúc này mọi điều khiển bị khóa.
4. **Gợi ý:** sau 20 giây không tiến triển thì Echo nói câu kế tiếp (5 câu, không lặp).
5. **Xong nhà:** mưa dừng, các khối đang rơi biến mất, nút Slow ẩn, nhạc tắt, board đứng yên 2,5 giây.

Các câu gợi ý, theo thứ tự:
1. "It was right in the middle."
2. "River always started with the roof."
3. "She said houses need pointy roofs."
4. "The walls went straight down."
5. "And the floor was mine. At the very bottom."

**Điều khiển:**

| Thiết bị | Cách chơi |
|---|---|
| Chuột | Nhấn vào khối đang rơi, kéo lên board, thả. Thả ngoài board thì khối rơi tiếp |
| Chạm | Như chuột; khối nằm trên ngón tay |
| Bàn phím | Tab chọn khối (trái sang phải). Enter cầm, khối hiện ở giữa board. Mũi tên di chuyển, Enter thả, Esc bỏ. Shift làm chậm |
| Tay cầm | R1/L1 chọn, A cầm/thả, D-pad hoặc cần trái di chuyển, B bỏ, X làm chậm |

**Ràng buộc:**
- Board phải vuông 8×8. Khối rơi phải cùng cỡ ô board, để thả xuống là khớp.
- Khối nào cũng có thể đúng chỗ nếu đúng hình, kể cả khối nhiễu. Đừng tô khối "đúng" và khối "sai" khác màu.
- **Điện thoại dọc:** board hiện cao 62 % màn và **tràn ngang** (390 px rộng nhưng board khoảng 520 px). Mockup cần chốt cỡ board theo cạnh ngắn, và chỗ khối rơi (trên và dưới board).

**Câu hỏi cho mockup:**
- Câu gợi ý làm tối cả màn trong lúc mưa vẫn rơi. Giữ kiểu này, hay đổi sang chữ nhỏ không làm tối (ví dụ dưới board)?
- Khối rơi dùng skin người chơi đang mặc hay luôn là màu pastel của ngôi nhà?

---

## 3. Con trỏ ảo

**Để làm gì:** "người kia" vẫn còn đó và chỉ chỗ đúng, như ngày xưa. Nó chỉ hiện khi người chơi thả sai. Cảm giác cần có: ấm áp, không trách móc.

**Khi nào hiện:**
1. Thả sai.
2. 0,5 giây sau con trỏ hiện ở góc khối.
3. Con trỏ kéo khối tới chỗ gần nhất mà khối vừa trong 0,9 giây (Sine in-out), hoặc kéo ra ngoài board nếu khối không vừa chỗ nào.
4. Con trỏ biến mất.

**Hiện tại:** bàn tay gợi ý của tutorial (`Theme.Images.Hand`), nhuộm trắng, trong suốt 25 %, 56×56 px.

**Cần mockup:**
- Bàn tay khác (nhỏ hơn, tay trẻ con, nét sáp màu), một con trỏ chuột, hay giữ bàn tay tutorial.
- Lúc xuất hiện và biến mất: hiện ngay, mờ dần, hay có vệt.
- Có để lại dấu vết trên đường kéo không.
- Trạng thái "đang nắm" khác "đang chỉ" không (hai ảnh).

**Giao nộp:** PNG nền trong khoảng 128×128, mỗi trạng thái một ảnh. Điểm đầu ngón tay (hotspot) phải nằm ở cùng một chỗ trong mọi ảnh.

**Ràng buộc:** con trỏ không được che ô đích; hiện tại nó lệch 0,4 ô về phía dưới phải. Không được giống con trỏ chuột thật của hệ điều hành, để người chơi không tưởng mình mất điều khiển.

---

## 4. Bức tranh

**Để làm gì:** ngôi nhà vừa xếp xong hóa thành bức tranh River vẽ. Đây là đỉnh cảm xúc của ARG.

**Khi nào hiện:**
1. Nhà xong, server mở chương 6.
2. Echo nói "Oh... that's how it looked."
3. Lớp phai màu tan đi trong 1,5 giây.
4. 64 ô lần lượt được tô từ trái sang phải, từ trên xuống, mỗi ô cách nhau 0,035 giây, mỗi ô hiện dần trong 0,4 giây. Tổng khoảng 2,6 giây.

**Hiện tại:** mỗi ô là một khung màu phẳng bo góc, đè lên ô board. Bản vẽ 8×8:

```
ssccssuu    s trời   c mây   u mặt trời
sssABsuu    A B mái lavender
ssAABBss    C D tường hồng
sCCABDDs    d cửa
ssCddDss    E nền nhà xanh
ssCddDss    g cỏ
ggEEEEgg
gggggggg
```

**Cần mockup, một trong hai hướng:**
- **A. Giữ ô vuông:** chốt kiểu ô (phẳng, có vân sáp màu, có viền), thứ tự hiện (từ trên xuống, từ ngôi nhà lan ra, theo đường xoắn ốc) và nhịp.
- **B. Ảnh vẽ tay:** một bức tranh sáp màu trẻ con cùng bố cục, hiện dần đè lên board (lộ dần theo ô, hoặc mờ dần). Cần PNG vuông 1024×1024; có thể là bản đẹp hơn của bức vẽ ngôi nhà ở ghi chú #11.

Cả hai hướng đều phải chốt:
- Board còn khung và viền không, hay khung biến mất để chỉ còn bức tranh.
- Có nhạc hộp không (bảng Asset, tùy chọn).
- Phiên bản Reduce Motion: bức tranh hiện ngay.

**Ràng buộc:** ngôi nhà trong tranh phải nằm đúng chỗ người chơi vừa xếp (hàng 2–7, cột 2–7, đếm từ 1), để thấy rõ khối của mình đã thành tranh.

---

## 5. Hội thoại và dòng cuối

**Để làm gì:** lời Echo nói sau khi nhớ ra, rồi một màn đen với lời đề tặng. Cảm giác cần có: lặng, không kịch tính.

**Khi nào hiện:**
1. Bức tranh hiện xong.
2. 5 câu thoại, mỗi câu trên `EchoLine` (hiện 0,8 giây, đứng 2,2–7 giây tùy độ dài, tắt 0,8 giây), cách nhau 0,6 giây.
3. Lặng 2 giây.
4. Màn đen hiện dần trong 2 giây, kèm dòng cuối.
5. 4 giây sau nút Back hiện.

Các câu thoại:
1. "I think I remember now."
2. "The pink and lavender blocks. The silly little house. The way you always took forever to choose where to put a piece."
3. "I made this game because I was afraid I'd forget all of that."
4. "I don't think I have to be afraid anymore."
5. "Thank you for playing."

Dòng cuối: "This game was made for someone who can no longer play it."

**Phần tử bắt buộc:**

| Phần tử | Hiện tại | Cần mockup |
|---|---|---|
| Dòng thoại | `EchoLine`: chữ `#f4eef2` 14–34 px giữa màn, nền tối 55 % | Thoại ending có khác dòng Echo thường không: chữ hiện từng ký tự, có tên người nói, có hộp thoại. Có che bức tranh không (hiện tại thoại làm tối cả bức tranh) |
| Màn cuối | Nền đen phủ hết | Đen tuyền, hay bức tranh mờ dần phía sau |
| Dòng cuối | Chữ tiêu đề trắng, 75 % cỡ tiêu đề, ở 45 % chiều cao | Kiểu chữ, cỡ, có chữ ký hay ngày tháng không |
| Nút Back | Nút Clay xám "Back", ở 70 % chiều cao | Chữ trên nút ("Back", "Home", một biểu tượng). Hiện ngay hay mờ dần |
| Credit | **Không có** | Có thêm credit, tên nhóm, hay một ảnh nhỏ (ví dụ cặp khối hồng–xanh) không |

**Điều khiển:** Enter, A, Esc hoặc B bấm Back (chỉ khi nút đã hiện). Tay cầm tự chọn nút Back.

**Ràng buộc:** thoại không bỏ qua được (cố ý). Nếu muốn có nút "skip" cho lần xem lại thì ghi vào câu hỏi. Hiện tại ending chỉ xảy ra một lần.

---

## 6. Wardrobe: tab Menu

**Để làm gì:** chỗ đổi hình nền menu giữa bầu trời thường và bức tranh. Tab này chỉ xuất hiện sau ending.

**Khi nào hiện:** Wardrobe chỉ hiện tab khi tab đó có từ hai món người chơi sở hữu. Trước ending tab Menu không tồn tại. Món "secret" chưa sở hữu cũng không hiện ở tab nào.

**Hiện tại:**
- Tab "Menu" cạnh tab skin.
- Hai thẻ: "Sky" (mặc định) và "Picture".
- Thẻ chỉ có tên và nút Use / In use, **không có ảnh xem trước**.

**Cần mockup:**
- **Ảnh xem trước của hình nền.** Cùng tỉ lệ khung xem trước với thẻ skin (hiện cao 3 ô khối và 12 px lề). Sky dùng gradient trời thu nhỏ, Picture dùng bức tranh thu nhỏ. Có thể vẽ bằng code từ dữ liệu sẵn có, không cần ảnh, trừ khi chọn hướng B ở mục 4.
- **Thẻ Memory Blocks ở tab skin.** Atlas chưa vẽ nên đang trông như classic. Cần atlas 9 mặt, mỗi mặt 320 px (bảng Asset). Phong cách: pastel phai màu kiểu polaroid cũ.
- Có dấu hiệu gì cho món secret không (viền, biểu tượng ngôi sao, chữ "From River") để phân biệt với món mua.
- Tên tab: "Menu", "Wallpaper" hay "Home".

**Ràng buộc:** thẻ dùng chung lưới, chung kích thước và chung kiểu nút với thẻ skin. Không có giá, không có nút mua.

---

## 7. Menu sau ending

**Để làm gì:** menu nhớ lại. Ngôi nhà nhỏ và cặp khối hồng–xanh ở lại mãi, như một kỷ vật. Cảm giác cần có: ấm, không buồn.

**Khi nào hiện:** mọi lần mở menu sau ending. Hình nền bức tranh chỉ hiện khi người chơi mặc "Picture".

**Hiện tại:**

| Phần tử | Hiện tại |
|---|---|
| Ngôi nhà nhỏ | 5 khối của The Promise, 12 px mỗi ô (khoảng 72×72 px), neo đáy giữa ở (20 %, 97 %) màn |
| Cặp khối | Hai khối 26 px, hồng (màu 5) và xanh (màu 2) sát nhau, ở (29 %, 95 %). Trôi lên xuống 18 px trong 3,4 giây, lặp lại. Đứng yên khi bật Reduce Motion |
| Hình nền Picture | 64 ô màu phẳng phóng to thành hình vuông bằng cạnh dài của màn, thay bầu trời. Mây và khối trôi của menu vẫn ở trên. **Rất rối sau các nút** |

**Cần mockup:**
- Vị trí ngôi nhà và cặp khối ở cả 4 khung (máy tính, điện thoại ngang, điện thoại dọc, TV). Chúng không được đè lên nút menu, mascot hay vùng tai thỏ.
- Ngôi nhà vẽ bằng khối như hiện tại hay là một hình nhỏ (bức vẽ sáp màu thu nhỏ).
- Cặp khối có tương tác không (chạm thì nảy, phát tiếng), hay chỉ trang trí.
- **Hình nền Picture**, chọn một:
  - ảnh vẽ tay thay 64 ô (hướng B ở mục 4);
  - giữ ô nhưng làm mờ hoặc làm nhạt (ví dụ trong suốt 40 % trên bầu trời);
  - thu nhỏ thành một khung ảnh treo trên bầu trời thay vì phủ kín.
- Khi mặc Picture, mây và các khối trôi của menu có còn không.
- Màu chữ và nút có đủ tương phản trên bức tranh không. Trời `#bfe3ff` và cỏ `#a9dc9a` đều nhạt; chữ trắng sẽ khó đọc.

**Ràng buộc:** hình nền phải phủ kín ở mọi tỉ lệ màn hình, kể cả khi xoay điện thoại. Không được che nút menu. Ngôi nhà và cặp khối luôn hiện sau ending, kể cả khi mặc Sky.

---

## Giao nộp tổng hợp

| # | Màn | Khung cần vẽ | Asset mới (nếu có) |
|---|---|---|---|
| 0 | Nút Play trong Lobby | Gộp vào mockup Lobby | Không |
| 1 | Lời mời ván cuối | 4 khung, 3 trạng thái (chờ, đếm, tắt) | Ảnh đại diện `■■■` (tùy chọn) |
| 2 | Block Rain | 4 khung × 5 trạng thái (mưa, cầm, thả sai, gợi ý, xong nhà), cùng trạng thái Slow | Biểu tượng Slow; biểu tượng nút tay cầm (nếu chưa có) |
| 3 | Con trỏ ảo | 1 khung, các bước của lần kéo | PNG 128×128 cho mỗi trạng thái |
| 4 | Bức tranh | Đầu, giữa và cuối lúc tranh hiện | Hướng B: PNG 1024×1024 |
| 5 | Hội thoại và dòng cuối | Một câu thoại; màn cuối trước và sau khi có Back | Không (trừ khi thêm credit hay ảnh) |
| 6 | Wardrobe: tab Menu | Tab Menu, thẻ Memory Blocks | Atlas Memory Blocks 9×320 px |
| 7 | Menu sau ending | 4 khung, mặc Sky và mặc Picture | Hướng B dùng chung ảnh với mục 4 |

## Câu hỏi cần bạn chốt

1. Câu Echo trong Block Rain có nên làm tối cả màn không (mục 2)? Thoại ending có che bức tranh không (mục 5)?
2. Bức tranh: giữ ô vuông hay ảnh vẽ tay (mục 4)? Câu này quyết luôn hình nền ở mục 7.
3. Có hiện bóng ngôi nhà trên board Block Rain không (mục 2)?
4. Lời mời có thanh đếm 10 giây không (mục 1)?
5. Màn cuối có credit không (mục 5)?
6. Món secret trong Wardrobe có dấu hiệu riêng không (mục 6)?
