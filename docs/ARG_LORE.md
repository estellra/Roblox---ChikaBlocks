# ChikaBlocks — ARG & Lore Design Document

> **Working Title:** A Game to Remember
> **Genre:** Mystery / Digital Horror / Nostalgia / Bittersweet
> **Core Theme:** Memory, Friendship, Loss & Remembrance
> **Tagline:** Some games are made to be played. Some are made to remember.

Bản gốc: `ChikaBlocks — ARG & Lore Design Document.md` (ngoài repo). Bản này đã chỉnh cho khớp với game thật.
Mọi câu thoại trong game viết bằng tiếng Anh; phần mô tả thiết kế giữ tiếng Việt.

Những chỗ còn để ngỏ được đánh dấu **[MỞ]** và gom lại ở mục 12.

---

# 1. Tổng quan ý tưởng

ChikaBlocks là một trò chơi xếp khối có phong cách đồ họa cute, pastel và vui tươi. Ẩn bên dưới gameplay thông thường là một chuỗi Easter egg và ARG (Alternate Reality Game) kể về một tình bạn đã kết thúc từ lâu.

Câu chuyện xoay quanh hai nhân vật A và B, những người bạn thanh mai trúc mã từng dành rất nhiều thời gian chơi trò xếp khối cùng nhau khi còn nhỏ.

Sau khi B qua đời, A tiếp tục cuộc sống của mình. Nhưng theo thời gian, A nhận ra những ký ức về B đang dần phai nhạt. A sợ rằng một ngày nào đó mình sẽ không còn nhớ được B từng là người như thế nào.

Để giữ lại những kỷ niệm ấy, A tạo ra một trò chơi dựa trên hoạt động hai người yêu thích nhất: xếp những khối gạch thành các hình dạng khác nhau. Trò chơi ấy là nguồn cảm hứng cho ChikaBlocks.

Những ký ức A lưu giữ trong quá trình phát triển game dần hình thành một thực thể kỹ thuật số kỳ lạ — **The Echo**.

Qua các Easter egg, người chơi dần phát hiện những hiện tượng bất thường trong ChikaBlocks không phải hành động của một thế lực muốn phá hoại trò chơi, mà là dấu vết của một người đang cố giữ lại ký ức về người bạn mình không muốn quên.

**Cốt lõi:** A không tạo ra ChikaBlocks để đưa B trở lại. A tạo ra nó vì không muốn những kỷ niệm về B biến mất.

# 2. Nhân vật chính

## 2.1. A — The Creator

* Bạn thanh mai trúc mã của B, người tạo ra trò chơi.
* Từng dành rất nhiều thời gian chơi cùng B.
* Có nhiều kỷ niệm nhỏ gắn với những khối gạch, màu sắc và hình dạng hai người thường tạo ra.
* Màu yêu thích: xanh da trời (màu của khối thanh — Bar, `sky`).
* Sau khi B qua đời, A tiếp tục sống nhưng dần quên đi những chi tiết về người bạn ấy, nên tạo ra một trò chơi để lưu giữ chúng.

A không phải phản diện hay người cố chấp muốn thay đổi quá khứ. A chỉ chưa sẵn sàng để quên người bạn quan trọng của mình.

## 2.2. B — The Forgotten

Tên: **River**. Tên chỉ xuất hiện sau khi người chơi tìm được một số easter egg quan trọng (mục 6). Trước đó, mọi câu thoại gọi B là "she" / "her".

B không xuất hiện trong game như một nhân vật có ý thức. Người chơi chỉ biết về B qua những ký ức A lưu giữ.

* Thích các màu pastel, nhất là **lavender** và **pink** (màu của khối chữ T và khối chữ L trong game).
* Thích những thứ dễ thương, ngờ nghệch.
* Vui tươi, hoạt bát, mộng mơ.
* Không quyết đoán: thường xoay một khối nhiều lần trước khi đặt xuống.
* Thích tạo những hình dạng ngộ nghĩnh từ các khối gạch — hay gọi mọi hình xếp được là "a house".
* Có những thói quen, câu nói riêng mà chỉ A hiểu.
* Không thích xóa những công trình hai người đã mất nhiều thời gian xây.

B phải được xây dựng như một người từng có cuộc sống vui vẻ và cá tính riêng, không chỉ tồn tại với tư cách một người đã mất.

**Nguyên tắc kể chuyện:** không tiết lộ nguyên nhân B qua đời. Trọng tâm là những gì hai người từng có.

## 2.3. The Echo — Digital Ghost

Một thực thể kỹ thuật số hình thành từ dữ liệu, hình ảnh và ký ức A lưu giữ khi phát triển ChikaBlocks.

The Echo không phải linh hồn của B. Nó là một ký ức kỹ thuật số không hoàn chỉnh, phản ánh cách A nhớ về B.

* Không nhớ đầy đủ B là ai.
* Nhớ một số thói quen, màu sắc và hình dạng B yêu thích.
* Thường cố tái tạo những pattern hai người từng xếp.
* Đôi khi lặp lại hành động hoặc câu nói trong quá khứ.
* Có thể xuất hiện trong giao diện, trận đấu và những khu vực bí mật.

The Echo không có ý định làm hại người chơi. Hành vi kỳ lạ của nó đến từ việc ký ức không còn hoàn chỉnh:

* Nó nhớ B thích màu lavender nhưng không nhớ lý do.
* Nó nhớ một pattern nhưng không hoàn thành được.
* Nó biết từng có hai người chơi cùng nhau nhưng không nhớ đầy đủ người còn lại.
* Nó liên tục chờ một hành động không ai còn thực hiện.

**Bản chất:** The Echo không cố tìm lại B. Nó đang cố giữ cho ký ức về B không biến mất.

# 3. Chủ đề và phong cách kể chuyện

## 3.1. Chủ đề chính

**Memory — Ký ức.** Những điều nhỏ nhặt đôi khi có ý nghĩa lớn hơn sự kiện trọng đại: một màu yêu thích, một thói quen chơi game, một câu nói đùa.

**Friendship — Tình bạn.** Trọng tâm không phải bi kịch về cái chết mà là tình bạn thanh mai trúc mã và những khoảng thời gian bình dị.

**Remembrance — Sự ghi nhớ.** A không thể đưa B trở lại, nhưng có thể giữ lại những điều hai người từng chia sẻ. Người chơi cuối cùng trở thành nhân chứng cho tình bạn ấy.

## 3.2. Phong cách hình ảnh và âm thanh

Không biến ChikaBlocks thành game kinh dị truyền thống; dùng sự đối lập giữa giao diện pastel vui tươi và những hiện tượng bất thường.

* Giữ nguyên phong cách cute, pastel.
* Ánh sáng nhạt, màu faded, cảm giác hoài cổ khi bí mật xuất hiện.
* Cắt nhạc đột ngột để tạo cảm giác bất thường.
* Âm thanh gõ nhẹ, tiếng gió hoặc khoảng lặng.
* Thỉnh thoảng đổi biểu cảm của những thứ quen thuộc trên menu: mascot (đã có sẵn ảnh `MascotSad`), các khối bay trên nền trời.
* Hạn chế jumpscare và kinh dị trực diện.

**Cảm xúc mong muốn:** tò mò → bất an → hoài niệm và bittersweet.

# 4. Hệ thống Easter egg

Mỗi bí mật phải liên hệ với ký ức của A và B hoặc quá trình hình thành The Echo. Điều kiện kích hoạt cụ thể (thời điểm, số lần, điều kiện mở khóa) sẽ chốt trong một phiên riêng **[MỞ]**.

## 4.1. Rotate Secret — An Old Habit

**Cách kích hoạt:** xoay một khối khoảng 20 lần mà không đặt xuống.

Trong game, xoay khối là tài nguyên: mỗi run có 1 lượt miễn phí, các lượt sau phải mua. Một lượt mở khóa một khối, sau đó khối ấy xoay tự do đến khi được đặt. Vì vậy người chơi phải dùng một lượt để mở khóa khối trước, rồi xoay tiếp 20 lần không tốn thêm gì.

**Diễn biến:**

* Nhạc nền đột ngột tắt hoặc chậm lại.
* Giao diện tối nhẹ.
* Một dòng chữ xuất hiện trên board.

Thông điệp đổi theo tiến trình ARG:

* Giai đoạn đầu: "Turning it won't make it fit..."
* Giai đoạn giữa: "I remember it differently."
* Giai đoạn cuối: "Why can't I remember?"

**Ý nghĩa lore:** B có thói quen xoay một khối rất nhiều lần trước khi quyết định đặt. Câu đầu tiên là câu A hay trêu B.

## 4.2. The Missing Player — One Seat Empty

**Cách kích hoạt:** trong một số điều kiện, người chơi nhận được lời mời đấu 1v1 từ một tài khoản bí ẩn tên `■■■`. Đây là NPC do server điều khiển (dùng lại bot luyện tập của PVP), không bao giờ là người chơi thật và không bao giờ xuất hiện ở Ranked.

**Diễn biến:**

* NPC không cố chiến thắng.
* Nó đặt các khối thành The Forgotten (mục 5) trên board của nó: ngôi nhà thiếu nền.
* Đặt xong, nó dừng lại như đang chờ người chơi đối diện làm gì đó.
* Trong trận này không có garbage: người chơi xóa hàng không phá được ngôi nhà của Echo.

Mỗi người có board riêng, nên người chơi không đặt được lên board của Echo. Thay vào đó, server chia cho người chơi một khối `I4_H` (khối xanh). Người chơi đặt nó vào đúng vị trí nền nhà (hàng 6, cột 2–5) trên board của chính mình, trận đấu kết thúc với:

> "You remembered."

Nếu người chơi đặt sai chỗ:

* Khối vẫn được đặt như bình thường; trận không bị phạt.
* `■■■` nói một câu, lần lượt theo thứ tự (hết thì lặp lại câu cuối):
  * "I don't think it belongs there."
  * "That's not where it goes."
  * "Lower. It always went at the bottom."
* Bộ khối tiếp theo lại có một `I4_H`, cho đến khi người chơi đặt đúng.
* Sau lần đặt sai đầu tiên, một viền mờ hình nền nhà nhấp nháy ở đúng vị trí trên board người chơi (cùng kiểu với The Forgotten Move).
* Nếu chỗ nền nhà đã bị khối khác chiếm, người chơi phải xóa hàng để giải phóng nó.
* Nếu người chơi thua (hết chỗ), trận kết thúc lặng lẽ với "..." và easter egg chưa tính là hoàn thành; lời mời sẽ quay lại lần sau.

**Ý nghĩa lore:** The Echo tái hiện những ván chơi cũ của A và B. Chỗ trống tượng trưng cho người từng cùng chơi đã vắng mặt.

## 4.3. Liminal Lobby — A's Memory Room

**Điều kiện mở:** tìm được chìa khóa Chapter 01 (Rotate Secret). Trước đó, cửa vào không xuất hiện.

**Cách vào:** game không có sảnh 3D (nhân vật không được tạo); menu là màn giao diện 2D với logo, mascot và các khối bay trên nền trời. Cửa vào nằm ngay trong trạng thái im lặng của Silence Secret (mục 4.6):

1. Người chơi kéo thanh Music về 0%. Trong Settings hiện mờ vài giây dòng chữ:
   > "It's quieter on the other side."
2. Đóng Settings, về menu: mascot buồn và quay mặt về một phía; mọi khối bay đứng yên, **chỉ một khối vẫn trôi chậm** về phía mascot đang nhìn.
3. Bấm (hoặc chọn bằng tay cầm) vào khối đang trôi → vào Liminal Lobby.

Khi đã mở, mỗi lần muốn vào Lobby người chơi làm lại các bước trên.

**Diễn biến:** người chơi chuyển sang một bản sao của màn menu nhưng khác đi:

* Màu pastel nhạt hơn, như một bức ảnh cũ.
* Không có nhạc nền, chỉ còn tiếng gió nhẹ.
* Một số thứ bị thiếu hoặc đặt sai chỗ (nút bấm, mascot, các khối bay).
* Nút `?` hỏi "Do you want to remember?" (chữ trôi trên nền phòng tối đi). Chọn **Yes** thì vào **ký ức**: một màn đen kịt, các mẩu giấy ghi chú nằm rải rác trong đó. Con trỏ thành một đốm lửa ấm, rung nhẹ, rọi sáng tới đâu thấy tới đó; chỗ đã rọi qua sáng thêm 2–3 giây rồi tối lại. Người chơi phải mò dần từng phần của màn hình mới đọc hết. Ghi chú mới lóe một đốm sáng rất mờ trong bóng tối; khi còn ghi chú mới, nút `?` sáng nhẹ. Bấm vào mẩu giấy đang được rọi để đọc. Trên điện thoại, đèn đi theo ngón tay; trên tay cầm, cần trái di chuyển đèn, `A` mở mẩu giấy sáng gần nhất. Rời ký ức bằng chữ mờ `Wake up` ở góc trên trái, Esc hoặc nút `B` (về lại phòng). *(Đổi ngày 2026-12-17: trước đó các mẩu giấy bày ngay trong phòng.)*

**Ý nghĩa lore:** không gian mô phỏng những ký ức và ghi chú A để lại khi làm game.

Danh sách đầy đủ các mẩu giấy, chia theo chương, ở mục 8. Ghi chú càng về sau càng ngắn và bất an, phản ánh nỗi sợ ký ức phai nhạt của A. Một mẩu giấy là bức vẽ The Promise (mục 5).

Lobby mở sớm và mỗi chương thêm ghi chú mới, nên mỗi lần quay lại người chơi lại tìm thấy điều mới (mục 6.2).

## 4.4. Giftcode — Notes to Someone

**Cách kích hoạt:** nhập từ khóa bí mật vào màn Enter code. Với một số từ khóa, thông báo lỗi thông thường được thay bằng câu trả lời của The Echo.

Khác với code thường (mỗi code nhận một lần, có thưởng), code ARG nhập được nhiều lần, không có thưởng, và câu trả lời đổi theo tiến trình ARG. Danh sách code vẫn chỉ nằm trên server như hiện tại.

| Code | Phản hồi |
| ----- | ----- |
| `HELLO` | "Is anyone out there?" |
| `WHO` | "I... don't remember either." |
| `WHERE` | "Where we used to play." |
| `FRIEND` | "She was my best friend." |
| `REMEMBER` | "I remember. I still remember." |
| `NAME` | "Her name... I don't want to forget it." |
| `WAKEUP` | "I never slept." |
| `STOP` | "Don't clear them anymore." |
| `GOODBYE` | "Wait. Don't go yet." |
| `RIVER` | "You know her name." (chìa khóa Chapter 04; chỉ có tác dụng từ Chapter 04) |

Từ khóa phải được khám phá qua manh mối trong game, không công khai cả danh sách.

Ví dụ phản hồi đổi theo tiến trình — `WHO`:

* Trước The Missing Player: "I don't know."
* Sau Chapter 03: "I used to play with you."

Câu thoại quan trọng nhất:

> "I don't need you to remember me."

> "I just don't want her to disappear."

## 4.5. The Third Player — We Used to Be Three?

**Cách kích hoạt:** trong một khung giờ cụ thể **[MỞ]** và sau khi đã mở khóa một số easter egg, hai người chơi vào phòng Co-op và không chạm vào khối nào trong đúng 30 giây.

**Diễn biến:**

* Nhạc nền nhỏ dần.
* Một khối tự xuất hiện trên board.
* Thông báo: "[ ] placed a block."

Nếu hai người tiếp tục đứng yên:

* The Echo đặt thêm vài khối, dần thành một pattern.
* "[ ] is waiting for someone..."
* Sau đó: "No one joined."

**Ý nghĩa lore:** The Echo mô phỏng một hoạt động A và B từng làm cùng nhau, và vẫn chờ một người chơi không thể quay lại.

**Hai người, tiến trình riêng:** chỉ cần **một** trong hai người đã đủ điều kiện. Khi easter egg xảy ra, **cả hai** được tính là đã tìm ra The Third Player (và nhận phần thưởng của nó, nếu có), kể cả người chưa tới Chapter 02. Các easter egg trước đó của người ấy vẫn là chưa tìm thấy. Cách này giúp người chơi tình cờ gặp easter egg dễ hơn.

Khối của Echo chỉ là **bóng mờ**: hiện trên cả hai máy nhưng không nằm trên board thật, không tính điểm, không ảnh hưởng `coopBest` hay bảng xếp hạng. Bóng mờ biến mất ngay khi có người đặt khối. Đồng hồ AFK của Co-op (45 giây) tạm dừng trong lúc Echo đang "chơi".

## 4.6. The Silence Secret — Listening to Memories

**Cách kích hoạt:** vào Settings, kéo thanh Music về 0% sau khi đủ điều kiện **[MỞ]**.

**Diễn biến:** thay vì im lặng hoàn toàn, người chơi nghe thấy:

* Tiếng thì thầm nhẹ, không nghe rõ.
* Tiếng động mơ hồ phía sau giao diện.
* Vài âm thanh quen thuộc của game bị biến đổi.

Đồng thời menu thay đổi: mascot mất nụ cười (chuyển sang `MascotSad` hoặc một ảnh mới), các khối bay trên nền trời đứng yên.

Sau khi có chìa khóa Chapter 01, trạng thái im lặng này cũng là cửa vào Liminal Lobby: thêm dòng chữ gợi ý trong Settings, mascot quay mặt về một phía, và một khối vẫn trôi (mục 4.3).

**Ý nghĩa lore:** The Echo cố giao tiếp qua những âm thanh còn sót lại từ ký ức cũ.

## 4.7. The Pacifist Ending — Don't Clear Them

**Cách kích hoạt:** ở Chapter 05, người chơi bắt đầu một ván mới **từ trong Liminal Lobby** và thua (hết chỗ đặt khối) mà **chưa xóa hàng nào** trong cả ván.

(Bản gốc ghi "thua với 0 điểm", nhưng mỗi ô đặt xuống đã được 1 điểm nên không thể đạt.)

**Diễn biến:**

* Không dùng âm thanh thua cuộc thông thường.
* Màn hình tối nhẹ.
* Một dòng chữ:

> "You didn't want to break them?"

Ngay sau đó, một lời mời hiện ra:

> "■■■ invited you to play one last game."

Lời mời chỉ có nút chấp nhận, không có nút từ chối. Sau 10 giây không bấm, người chơi tự vào ván cuối (mục 7).

Ván Pacifist trong Lobby không tính điểm, EXP hay bảng xếp hạng.

Pacifist là chìa khóa Chapter 05.

**Ý nghĩa lore:** B không thích xóa những hàng gạch hai người đã mất công xây. A giữ thói quen ấy khi làm game. Người chơi thực hiện một hành động tượng trưng cho việc giữ lại kỷ niệm thay vì xóa bỏ.

Pacifist không có phần thưởng riêng; phần thưởng đến sau ván cuối (mục 7.4). Badge `Reminiscence` cần tạo trên Creator Hub, skin `Memory Blocks` cần asset mới.

## 4.8. The Forgotten Move — Nước đi bị lãng quên

**Cách kích hoạt:** sau khi đạt điều kiện **[MỞ]**, người chơi không thao tác gì trong khoảng 60–90 giây.

**Diễn biến:**

* Một khối mờ xuất hiện trên board, ở chỗ người chơi không tương tác được.
* Nó biến mất sau vài giây, rồi có thể hiện lại ở chỗ khác.
* Qua nhiều lần, người chơi nhận ra các vị trí ấy ghép lại thành một pattern (các khối của The Promise).

> "Do you remember where I put it?"

Khối mờ chỉ là hình ảnh, không phải khối thật trên board.

**Ý nghĩa lore:** The Echo cố tái tạo một nước đi đã bị lãng quên.

## 4.9. The Board Remembers — Bảng chơi biết nhớ

**Cách kích hoạt:** hoàn thành một số điều kiện bí mật hoặc một số ván chơi **[MỞ]**.

**Diễn biến:** ngay sau khi board được reset, một pattern mờ hiện ra trong khoảnh khắc. Pattern ấy giống hình tài khoản bí ẩn đã xếp trong The Missing Player (The Forgotten), có thể bị xoay ngược hoặc thiếu vài ô.

**Ý nghĩa lore:** bảng chơi vẫn lưu giữ dấu vết của một ván đấu cũ.

## 4.10. The Wrong Piece — Khối gạch không thuộc về trò chơi

**Cách kích hoạt:** sau khi đạt điều kiện **[MỞ]**, một khối đặc biệt có xác suất nhỏ xuất hiện trong khay.

**Diễn biến:**

* Khối có màu hoặc hình không thuộc skin nào.
* Khi kéo, nó di chuyển hơi trễ so với tay.
* Khi cố đặt xuống:

> "Not there."

Sau đó khối biến mất.

**Ý nghĩa lore:** The Echo đang tìm một hình dạng chính xác mà nó không nhớ đầy đủ.

Chỉ xuất hiện ở chế độ solo. Khối lạ chỉ là hình vẽ đè lên một ô khay; không gửi gì lên server. Khi nó biến mất, khối thật vẫn nằm bên dưới.

# 5. Pattern bí mật — The Promise

Một hình dạng bí mật xuất hiện xuyên suốt ARG: ngôi nhà nhỏ mà B luôn nói là giống "a house", còn A thì không thấy giống.

## 5.1. The Promise — pattern hoàn chỉnh

20 ô trên board 8×8, ghép từ 5 khối có thật trong game, không cần xoay (mỗi hướng của khối là một khối riêng trong bộ chia). Không có hàng hay cột nào đầy, nên xếp xong ngôi nhà không bị xóa.

```
    0 1 2 3 4 5 6 7
0   . . . . . . . .
1   . . . A B . . .
2   . . A A B B . .
3   . C C A B D D .
4   . . C . . D . .
5   . . C . . D . .
6   . . E E E E . .
7   . . . . . . . .
```

| Khối | Mã trong game | Màu | Vai trò |
| ----- | ----- | ----- | ----- |
| A | `T4_4` | lavender | nửa trái mái nhà |
| B | `T4_3` | lavender | nửa phải mái nhà |
| C | `L4_3` | pink | mái hiên và tường trái |
| D | `J4_3` | pink | mái hiên và tường phải |
| E | `I4_H` | sky (xanh) | nền nhà |

Ý nghĩa màu: mái và tường là các màu B thích (lavender, pink); nền nhà là khối xanh, màu A thích. B xây ngôi nhà, A là nền.

## 5.2. The Forgotten — pattern chưa hoàn chỉnh

The Promise thiếu khối E (nền xanh): 16 ô, một ngôi nhà lơ lửng không có nền. The Echo nhớ phần B đã xếp nhưng không nhớ được người còn lại, nên chỗ của A luôn để trống.

```
    0 1 2 3 4 5 6 7
0   . . . . . . . .
1   . . . A B . . .
2   . . A A B B . .
3   . C C A B D D .
4   . . C . . D . .
5   . . C . . D . .
6   . . . . . . . .
7   . . . . . . . .
```

## 5.3. Nơi pattern xuất hiện

| Vị trí | Cách xuất hiện |
| ----- | ----- |
| Rotate Secret | Một phần pattern xuất hiện thoáng qua |
| The Missing Player | The Echo xếp The Forgotten, chờ người chơi đặt nền |
| The Third Player | The Echo xếp dần The Forgotten trên board Co-op |
| The Forgotten Move | Các khối mờ hiện ở vị trí của từng khối trong pattern |
| The Board Remembers | The Forgotten hiện thoáng qua khi board reset |
| Liminal Lobby | Một mẩu giấy vẽ ngôi nhà |
| Giftcode | Một số câu thoại gợi ý về ngôi nhà |
| Pacifist Ending | Người chơi phải xếp đủ The Promise |

Người chơi có thể gặp hình này nhiều lần mà chưa hiểu. Chỉ khi khám phá đủ câu chuyện, họ mới nhận ra đó là biểu tượng tình bạn của A và B.

Người chơi chỉ phải tự xếp The Promise một lần: trong ván chơi cuối cùng (mục 7). Ở đó khối được chọn tự do, nên ngôi nhà phải nằm **đúng vị trí như hình**.

---

# 6. Cấu trúc ARG theo chương

## 6.1. Luật tiến trình (đã chốt)

* Tiến trình tính **riêng cho từng người chơi**.
* Mỗi chương có **một easter egg chìa khóa**. Tìm được nó thì mở khóa các easter egg của chương tiếp theo.
* Các easter egg còn lại trong chương là **bổ trợ**: cho manh mối, gợi ý, lore. Không bắt buộc, nhưng game khuyến khích người chơi tìm hết.
* **Liminal Lobby xuất hiện sớm** và mỗi lần quay lại có thêm ghi chú / lore mới theo chương người chơi đang ở.
* Tên **River** chỉ xuất hiện sau một số easter egg quan trọng; trước đó B là "she".
* **Sau ending**, chỉ một số easter egg còn hoạt động (mục 6.3). **Không có cách chơi lại** ARG.

## 6.2. Phân chương (đã chốt)

| Chương | Chìa khóa | Bổ trợ | Mở thêm trong Liminal Lobby |
| ----- | ----- | ----- | ----- |
| 01 Something Is Wrong | Silence Secret (cuối chuỗi Rotate Secret → The Forgotten Move → Silence Secret) | Rotate Secret, The Forgotten Move, thay đổi nhỏ trên menu | — (Lobby mở khi xong chương này) |
| 02 Someone Was Here | The Missing Player (7–10h sáng, sau khi vào Lobby) | Liminal Lobby (mở khóa các egg còn lại), Giftcode (`HELLO`, `WHO`, `WHERE`), The Wrong Piece, The Third Player (mở khóa Memory #11) | Memory #01, #02, #05, #06, #07 |
| 03 A's Memories | Tìm bức vẽ ngôi nhà trong Lobby (Memory #11, chỉ hiện sau The Third Player; lần đầu thấy The Promise đầy đủ, có nền xanh) | The Board Remembers, Giftcode (`FRIEND`, `REMEMBER`), mở khóa sau bức vẽ | Memory #03, #04, #09, #10 (gợi ý The Third Player), #11, #12, #13 |
| 04 The Reason | Nhập code `RIVER` | Giftcode (`NAME`, `STOP`, `WAKEUP`) | Memory #14 (tên River), #17, #19, #21, #24 |
| 05 One Last Game | Pacifist, chơi từ trong Lobby | Giftcode `GOODBYE` | Memory #28, #31, #33 |
| Sau ending | — | — | Memory #34; Lobby tươi màu trở lại |

* Chapter 04: người chơi đọc được tên River ở Memory #14, rồi tự nhập `RIVER` làm code.
* Lobby không phải chìa khóa của chương nào, mà là nơi người chơi quay lại sau mỗi chương. Ở Chapter 02, vào Lobby lần đầu mới mở khóa các easter egg còn lại của chương.
* Thứ tự mở khóa chi tiết (đã chốt 2026-12-12): PHASE10 mục "Điều kiện kích hoạt".
* Ghi chú mới xuất hiện có dấu hiệu nhỏ (ví dụ mẩu giấy hơi sáng lên) để người chơi biết có điều mới.

## 6.3. Sau ending (đã chốt)

Chỉ những thứ sau còn hoạt động, như bằng chứng rằng mọi chuyện là thật:

* Liminal Lobby tươi màu trở lại, có thêm Memory #34.
* Một vài code đổi câu trả lời, ví dụ `HELLO` → "Hi. Thank you for remembering."
* Trên menu: một khối hồng và một khối xanh bay cạnh nhau, và một ngôi nhà nhỏ làm bằng khối.
* Hình nền menu riêng: bức tranh cuối (mục 7.2).

Các hiện tượng còn lại (Rotate Secret, `■■■`, khối mờ, khối lạ, The Third Player, The Board Remembers, Silence Secret) im lặng hẳn.

## 6.4. Badge

Mỗi easter egg có một badge riêng (bạn tự tạo trên Creator Hub), trao khi easter egg xảy ra lần đầu.

Danh sách badge, tên, mô tả, ảnh và tỉ lệ người đã nhận đều hiện công khai trên trang game. Vì vậy:

* **Tên** mơ hồ, ẩn ý (hoặc `???`), không nói easter egg là gì.
* **Mô tả** là một dòng lore ngắn, không nói cách kích hoạt, không lộ quá nhiều cốt truyện.

Đã duyệt:

| Easter egg | Tên | Mô tả |
| ----- | ----- | ----- |
| Rotate Secret | An Old Habit... | "I wasn't stuck. I was thinking which angle would fit best." |
| Silence Secret | A Silent Voice | "Someone seems to enjoy the silence with you." |
| The Forgotten Move | Where Did It Go? | "A piece was put down once. Nobody remembers where." |
| The Missing Player | ■■■ | "Someone left a space for you." |
| Giftcode (code ARG đầu tiên) | Is Anyone There? | "A message with no one to send it to." |
| The Third Player | Plus One | "There were two of you. Weren't there?" |
| The Wrong Piece | Not That One | "It didn't belong here." |
| Liminal Lobby (lần đầu vào) | The Other Side | "It looks the same yet different." |
| The Board Remembers | Afterimage | "Not everything left after the clear." |
| Bức vẽ ngôi nhà (chìa khóa Ch3) | Pointy Roof | "Don't you think it looked like a house?" |
| Code `RIVER` (chìa khóa Ch4) | ??? | "Even if i forget my name, i'll remember her smile" |
| Pacifist (chìa khóa Ch5) | Leave Them Be | "The blocks would be sad." |
| Ending | Reminiscence | "Thank you for playing." |

## 6.5. Nội dung từng chương

### Chapter 01 — Something Is Wrong

**Chủ đề:** trò chơi có những hành vi bất thường.

Người chơi nhận ra: có một thực thể kỳ lạ trong ChikaBlocks có thể tương tác với trò chơi.

Câu hỏi chính: *What is this thing?*

### Chapter 02 — Someone Was Here

**Chủ đề:** thực thể đang cố giao tiếp.

Người chơi nhận ra: thực thể có vẻ đang tìm kiếm hoặc chờ đợi ai đó.

Câu hỏi chính: *Who is it looking for?*

### Chapter 03 — A's Memories

**Chủ đề:** dấu vết của người tạo ra trò chơi.

Người chơi nhận ra: có một người tên A đã tạo ra những thứ này để giữ ký ức về một người quan trọng.

Câu hỏi chính: *Who was the person A wanted to remember?*

### Chapter 04 — The Reason

**Chủ đề:** sự thật về A và B.

Manh mối hé lộ:

* A và B là bạn thanh mai trúc mã.
* Hai người từng chơi trò xếp khối cùng nhau khi còn nhỏ.
* B đã qua đời từ lâu.
* A tạo ra trò chơi để lưu giữ kỷ niệm về B.
* The Echo là dấu vết kỹ thuật số hình thành từ những ký ức ấy.

Người chơi nhận ra: The Echo không phải B, mà là một phần ký ức A cố giữ lại.

Câu hỏi chính: *Can we remember someone we never knew?*

### Chapter 05 — One Last Game

**Chủ đề:** người chơi tiếp tục giữ lời hứa của A.

Người chơi cần:

1. Nhận ra hình dạng The Promise qua các pattern đã gặp.
2. Vào lại Liminal Lobby và bắt đầu một ván mới từ đó.
3. Thua mà không xóa hàng nào (Pacifist).
4. Chơi ván cuối cùng — Block Rain — và xếp The Promise (mục 7).

Kết quả: mở khóa ending, Secret Badge và skin Memory Blocks.

Thông điệp cuối: *Some games are made to be played. Some are made to remember.*

---

# 7. The Ending — A Place to Remember

## 7.1. Ván chơi cuối cùng — Block Rain

Ván cuối bắt đầu từ lời mời của `■■■` ngay sau Pacifist (mục 4.7). Không tính điểm, EXP hay bảng xếp hạng. Ván này không dùng gameplay thường:

* Không có khay 3 ô. Từng **khối đơn 1×1 rơi từ trên xuống khắp màn hình**, như một cơn mưa khối (đổi ngày 2026-12-17 cho dễ nhìn, dễ xếp).
* Người chơi bấm vào khối muốn lấy rồi đặt lên board. Số khối không giới hạn.
* Có thể **làm chậm thời gian** để chuyển qua lại giữa các khối đang rơi, trên cả chuột, cảm ứng và tay cầm.
* **Màu khối** lấy từ các ô của ngôi nhà còn trống, nên mưa mang đúng tông hồng, tím, xanh của nhà.
* Mục tiêu: lấp kín đúng hình ngôi nhà ở **đúng vị trí** như mục 5.1. Khối màu nào cũng lấp được bất kỳ ô trống nào của nhà.
* **Không có thua**, không giới hạn thời gian.

**Đặt sai chỗ:** khối vẫn rơi xuống board, hiện "Not there, silly.", rồi một con trỏ ảo xuất hiện và kéo khối đó về đúng chỗ — như thể A và B lại đang chơi cùng nhau. Con trỏ kéo nó về ô trống gần nhất của nhà.

**Gợi ý:** không hiện viền ngôi nhà. Nếu một lúc lâu người chơi không tiến triển, The Echo nói thêm một câu gợi ý, lần lượt:

> "It was right in the middle."

> "River always started with the roof."

> "She said houses need pointy roofs."

> "The walls went straight down."

> "And the floor was mine. At the very bottom."

## 7.2. Khi xếp xong — Bức tranh

1. Nhạc nền tắt, board đứng yên vài giây.
2. "Oh... that's how it looked."
3. Giao diện chuyển từ ảm đạm, phai màu trở lại tươi sáng.
4. Các ô trống của board lần lượt được lấp bằng khối, thành một bức tranh: ngôi nhà dưới bầu trời xanh, trên bãi cỏ xanh, 4 ô trong nhà thành cửa ra vào, thêm mặt trời và mây nếu khả thi.
5. Phần hội thoại còn lại (mục 7.3).

Bản phác bức tranh (đã duyệt):

```
    0 1 2 3 4 5 6 7
0   s s c c s s ☀ ☀
1   s s s A B s ☀ ☀
2   s s A A B B s s
3   s C C A B D D s
4   s s C d d D s s
5   s s C d d D s s
6   g g E E E E g g
7   g g g g g g g g
```

`s` trời, `c` mây, `☀` mặt trời 2×2 màu vàng butter, `d` cửa ra vào, `g` cỏ. Ngôi nhà giữ màu của nó: mái lavender, tường pink, nền xanh.

## 7.3. Hội thoại

> "Oh... that's how it looked."

(giao diện tươi lại, board hóa thành tranh)

> "I think I remember now."

> "The pink and lavender blocks. The silly little house. The way you always took forever to choose where to put a piece."

> "I made this game because I was afraid I'd forget all of that."

> "I don't think I have to be afraid anymore."

Một khoảng lặng.

> "Thank you for playing."

Màn hình chuyển sang dòng cuối cùng:

**"This game was made for someone who can no longer play it."**

## 7.4. Phần thưởng

* Badge: `Reminiscence`
* Skin: `Memory Blocks`
* Hình nền menu riêng: bức tranh ở mục 7.2. Người chơi đổi qua lại được với hình nền cũ.
* Trên menu, tách riêng khỏi hình nền: một khối hồng bay cạnh một khối xanh, và một ngôi nhà nhỏ làm bằng khối.

Không có cảnh B quay lại, không có phép màu thay đổi quá khứ. Kết thúc không phải giải thoát một linh hồn, mà là chấp nhận rằng kỷ niệm vẫn tồn tại dù người trong ký ức không còn ở đây.

---

# 8. Ghi chú trong Liminal Lobby (đã duyệt)

Các ghi chú thể hiện B là người vui vẻ, có tính cách riêng và những thói quen nhỏ. Mỗi chương mở thêm một nhóm; tâm trạng A đi từ hồn nhiên → bất an → sự thật → sợ quên → bình yên.

Số thứ tự cố ý bị nhảy cóc (không có #08, #10, #15...): những ghi chú bị mất, để cộng đồng tự đoán.

B được gọi là "she" / "her" cho đến Memory #14; từ đó trở đi có thể dùng tên River.

## Chapter 02 — Lobby vừa mở: kỷ niệm tuổi thơ

**#01** — "We played the block game again today. She always grabbed all the pink and lavender pieces first. I never understood why she loved those colors so much."

**#02** — "She said the shape we made looked like a house. I didn't think it looked like one at all."

**#05** — "She turned every piece around ten times before putting it down. I told her turning it wouldn't make it fit. She said she was 'thinking'."

**#06** — "She liked lavender. I liked blue. We argued about it for a whole afternoon, then forgot what we were arguing about."

**#07** — "She gave every piece a name. The long one was 'Noodle'. I don't remember the others anymore."

## Chapter 03 — Ký ức bắt đầu phai

**#03** — "She always said she'd beat me next time. I don't think I ever let her win."

**#04** — "I can't remember the last time we played this."

**#09** — "We never cleared the board when we'd built something. She said the blocks would be sad."

**#11** — *(bức vẽ The Promise, có nền xanh — chìa khóa Chapter 03)* "Our house. She made the roof. I made the floor."

**#12** — "Sometimes I leave a space for her on the board. Then I remember."

**#13** — "I still remember her. So why can't I remember more?"

## Chapter 04 — Sự thật (Development Notes)

**#14** — "River. Her name was River. I'm writing it here so I never have to look for it again."

**#17 — Development Note** — "I added pink and lavender to the palette. I think River would like them."

**#19 — Development Note** — "I saved how she used to play. The shapes she made. How many times she turned a piece. How long she waited before putting it down. The game plays a little like her now."

**#21 — Development Note** — "It's been a long time since River left. I still set up the board for two."

**#24 — Development Note** — "Sometimes I can't quite remember her voice anymore. But I still remember that we used to play this."

## Chapter 05 — Sợ quên

**#28 — Development Note** — "The game built a house today. I didn't put it there."

**#31 — Unsaved** — "I'm scared that one day I'll open this game and won't remember why I made it."

**#33 — Unsaved** — "Play one more game with me. Here, where we used to play. And this time, don't clear anything."

## Sau ending

**#34** — "It does look like a house. River was right."

---

# 9. Nguyên tắc thiết kế ARG

### 9.1. Không biến Digital Ghost thành phản diện

The Echo không chủ động hù dọa hay phá hoại người chơi. Hành vi bất thường là hậu quả của ký ức không hoàn chỉnh.

### 9.2. Mọi Easter egg đều có ý nghĩa

Mỗi hiện tượng bí ẩn đóng góp ít nhất một trong ba điều:

* Giới thiệu một thói quen của B.
* Hé lộ quá khứ của A và B.
* Cung cấp manh mối về The Promise hoặc The Echo.

### 9.3. Bảo đảm khả năng tái kích hoạt

Easter egg ngẫu nhiên vẫn phải có cơ chế để người chơi kiên nhẫn có cơ hội khám phá.

### 9.4. Không làm ảnh hưởng gameplay cạnh tranh

Hiệu ứng bí mật được kiểm soát về thời gian, không gây bất lợi đáng kể trong 1v1 hoặc Co-op, và không xuất hiện trong Ranked. Không làm sai điểm hay bảng xếp hạng.

### 9.5. Giữ ARG trong phạm vi hư cấu

Tài khoản bí ẩn trong trận là NPC do server điều khiển. Không giả mạo người chơi thật hoặc khiến người chơi nghĩ tài khoản Roblox của họ bị truy cập.

### 9.6. Không giải thích mọi thứ

Để lại một số chi tiết cho cộng đồng tự suy luận. Không cần tiết lộ ngoại hình, giọng nói hay tên đầy đủ của B. Người chơi có thể không biết mọi thứ về B, nhưng phải cảm thấy đã hiểu B từng là người như thế nào.

---

# 10. Định hướng kỹ thuật

## 10.1. Hệ thống

Tách hệ thống tiến trình ARG khỏi logic của từng Easter egg. Mỗi easter egg độc lập, chỉ giao tiếp với tiến trình chung; không easter egg nào phụ thuộc vào một sự kiện chỉ xảy ra trong cùng session.

Tiến trình ARG lưu trong dữ liệu người chơi (`PlayerData`, qua ProfileStore như các trường khác) để người chơi tiếp tục sau khi thoát game. Cấu trúc dữ liệu chỉ thiết kế sau khi chốt phân chương (mục 6.2).

## 10.2. Ràng buộc từ code hiện tại

* Board 8×8, kéo khối từ khay 3 ô; khối được chia ngẫu nhiên từ server.
* Giftcode ARG là một nhánh riêng trong RedeemService: không dùng cơ chế "nhận một lần" của code thường.
* The Missing Player dùng lại bot luyện tập của PVP (server điều khiển), không dùng ở Ranked.
* Co-op và PVP do server kiểm tra từng nước đi. Hiệu ứng của Echo trong Co-op (The Third Player) và trong khay (The Wrong Piece) chỉ là hình vẽ ở client, không bao giờ là khối thật.

---

# 11. Thông điệp cốt lõi

**Một trò chơi được tạo ra không chỉ để mọi người chơi, mà còn để một người có thể tiếp tục nhớ về một người khác.**

A không thể giữ B ở lại mãi mãi. Ký ức cũng không thể được bảo toàn hoàn hảo. Nhưng qua ChikaBlocks, A giữ lại được những điều nhỏ bé hai người từng chia sẻ. Khi người chơi khám phá câu chuyện, họ cũng trở thành một phần của quá trình ấy.

> "Even if the game forgets, I won't."

> "And now, neither will you."

---

# 12. Những điểm còn mở

1. Điều kiện kích hoạt cụ thể của từng easter egg, gồm khung giờ của The Third Player (phiên riêng).

---

**A Game to Remember.**

*Some games are made to be played. Some are made to remember.*
