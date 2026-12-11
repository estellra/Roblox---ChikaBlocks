# Prompt tạo ảnh badge (Gemini / Nano Banana)

File này có hai bộ prompt:

| Bộ | Gồm | Phong cách |
|---|---|---|
| **Badge ARG** | 13 badge của PHASE10 (`ArgConfig.BADGES`) | Sketch bút chì dở dang, mức hoàn thiện đổi theo chương |
| **Badge thường** | 9 badge mốc (`Config.MILESTONES`, đã có id) và 3 badge hạng (`Config.PVP.TIER_BADGES`, đang hoãn) | Sticker phẳng như icon hạng trong `assets/rank/`: viền nâu tím đậm, màu pastel, một vệt sáng |

Hai phong cách khác nhau là cố ý. Trên trang game, badge ARG sẽ nổi lên như "có gì đó khác" giữa các badge thường.

## Cách dùng

1. Mỗi bộ mở **một cuộc chat Gemini riêng**: một cho ARG, một cho badge thường.
2. Gửi prompt của badge đầu tiên (ARG #1, hoặc Mốc #1). Tạo lại tới khi ưng.
3. Mỗi badge sau, **gửi kèm ảnh badge đầu tiên đã chọn**, rồi dán prompt. Câu "Use the attached badge only as a style reference" đã có sẵn trong prompt. Cách này giữ cả bộ đồng bộ.
4. Hai badge có River (ARG #11 và #13): gửi kèm thêm **sketch avatar** của bạn.
5. Ba badge hạng: gửi kèm icon hạng tương ứng trong `assets/rank/` (`gold.png`, `diamond.png`, `master.png`).
6. Tải ảnh về và cắt vuông 512×512 nếu Gemini trả khung khác. Roblox tự cắt thành hình tròn, nên trước khi upload hãy xem thử ảnh khi bị cắt tròn.
7. Kiểm tra cỡ nhỏ: thu ảnh còn 150×150. Nếu vật chính không còn nhận ra được thì yêu cầu Gemini: "Make the main outlines thicker and simplify the details."

Các lựa chọn mình tự quyết vì chưa hỏi xong. Muốn đổi cái nào thì sửa trực tiếp trong prompt:
- **River** mặc đồ trắng kem như sketch, thêm điểm hồng ở hoa và lavender ở ruy băng.
- River **cười** trong cả hai badge.
- Khối **không có mặt**, giống khối trong game.

---

## Bộ 1: Badge ARG

### Mức hoàn thiện theo chương

Đây là phần thay đổi trong mỗi prompt (dòng `Finish level`), đã điền sẵn đúng chương của từng badge:

| Chương | Dòng `Finish level` |
|---|---|
| 01 | `mostly finished: clean graphite lines and colored pencil fill that slips a little outside the lines` |
| 02 | `half finished: color covers only part of each shape, some lines drawn twice, light eraser smudges` |
| 03 | `fading: sparse color, visible eraser marks, some lines faint and broken, the paper slightly yellowed like an old photo` |
| 04 | `almost erased: mostly bare grey pencil outlines, large parts rubbed out, a single small accent of color` |
| 05 | `shaky and faint: thin trembling lines, washed-out color, a warm dusk-pink tint on the paper` |
| Ending | `finished for the first time: confident lines, complete warm colored pencil fill, nothing erased` |

### #1 An Old Habit... (`rotate`, Chương 01)

```
Draw a square 1:1 game badge icon in a loose, unpolished hand-drawn sketch style: pencil and colored pencil on cream paper, scribbly construction lines left visible, strokes that overshoot their corners, like a quick doodle in a sketchbook. The main outlines are bold and dark enough to read at a small size; only the details are scribbly. A loose hand-drawn pencil circle frames the drawing, and everything important stays inside that circle because the badge is cropped to a circle. Plain cream paper background, no text, letters or numbers.

Finish level: mostly finished: clean graphite lines and colored pencil fill that slips a little outside the lines.

Subject: one lavender T-shaped puzzle piece made of four rounded squares, drawn in the middle, caught mid-turn. Around it, three or four curved pencil arrows loop around it, drawn over one another, as if someone turned it again and again and couldn't decide. A few faint ghost outlines of the same piece at other angles behind it. Colors: lavender (#cfbdff) for the piece, grey pencil for the arrows.
```

### #2 A Silent Voice (`silence`, Chương 01)

```
Draw a square 1:1 game badge icon in a loose, unpolished hand-drawn sketch style: pencil and colored pencil on cream paper, scribbly construction lines left visible, strokes that overshoot their corners, like a quick doodle in a sketchbook. The main outlines are bold and dark enough to read at a small size; only the details are scribbly. A loose hand-drawn pencil circle frames the drawing, and everything important stays inside that circle because the badge is cropped to a circle. Plain cream paper background, no text, letters or numbers.

Finish level: mostly finished: clean graphite lines and colored pencil fill that slips a little outside the lines.

Subject: a small doodled speaker icon with a volume slider under it pushed all the way to zero; the sound waves next to the speaker are drawn and then rubbed out with an eraser. Beside the speaker sits one small pink square block, tilted slightly toward the speaker as if it is listening to the silence. Calm, quiet mood. Colors: soft pink (#ffb3c9) block, pale sky blue (#9fd8ff) on the speaker.
```

### #3 Where Did It Go? (`forgotten_move`, Chương 01)

```
Draw a square 1:1 game badge icon in a loose, unpolished hand-drawn sketch style: pencil and colored pencil on cream paper, scribbly construction lines left visible, strokes that overshoot their corners, like a quick doodle in a sketchbook. The main outlines are bold and dark enough to read at a small size; only the details are scribbly. A loose hand-drawn pencil circle frames the drawing, and everything important stays inside that circle because the badge is cropped to a circle. Plain cream paper background, no text, letters or numbers.

Finish level: mostly finished: clean graphite lines and colored pencil fill that slips a little outside the lines.

Subject: a small square game board drawn as a hand-ruled 8 by 8 grid, seen from the front, with a few colored blocks scattered on it. In one spot there is only a faint, dotted, half-transparent outline of a block that used to be there, with a small pencil question-mark-like squiggle (not a real character) floating above it. Colors: pastel butter yellow (#ffe08a), mint (#b4ebc4) and sky blue (#9fd8ff) blocks; the missing block is only grey dotted lines.
```

### #4 The Other Side (`lobby`, Chương 02)

```
Draw a square 1:1 game badge icon in a loose, unpolished hand-drawn sketch style: pencil and colored pencil on cream paper, scribbly construction lines left visible, strokes that overshoot their corners, like a quick doodle in a sketchbook. The main outlines are bold and dark enough to read at a small size; only the details are scribbly. A loose hand-drawn pencil circle frames the drawing, and everything important stays inside that circle because the badge is cropped to a circle. Plain cream paper background, no text, letters or numbers.

Finish level: half finished: color covers only part of each shape, some lines drawn twice, light eraser smudges.

Subject: one square block floating in the middle with two small cloud doodles, and on its front face a tiny door, slightly open. Soft warm light spills out of the gap of the door. The block looks the same as any other block, yet different. Colors: pastel sky blue (#9fd8ff) block, warm faded cream light from the door; the colors stop halfway across the shapes.
```

### #5 ■■■ (`missing_player`, Chương 02)

```
Draw a square 1:1 game badge icon in a loose, unpolished hand-drawn sketch style: pencil and colored pencil on cream paper, scribbly construction lines left visible, strokes that overshoot their corners, like a quick doodle in a sketchbook. The main outlines are bold and dark enough to read at a small size; only the details are scribbly. A loose hand-drawn pencil circle frames the drawing, and everything important stays inside that circle because the badge is cropped to a circle. Plain cream paper background, no text, letters or numbers.

Finish level: half finished: color covers only part of each shape, some lines drawn twice, light eraser smudges.

Subject: two rounded player cards drawn side by side, like a game invitation for two players. The left card holds a small pastel pink block, colored in. The right card is empty except for three small solid squares in a row, scribbled in hard with dark charcoal pencil, so dense the paper looks almost torn. Cute but slightly wrong. Colors: pink (#ffb3c9) on the left, near-black charcoal on the right.
```

### #6 Is Anyone There? (`giftcode`, Chương 02)

```
Draw a square 1:1 game badge icon in a loose, unpolished hand-drawn sketch style: pencil and colored pencil on cream paper, scribbly construction lines left visible, strokes that overshoot their corners, like a quick doodle in a sketchbook. The main outlines are bold and dark enough to read at a small size; only the details are scribbly. A loose hand-drawn pencil circle frames the drawing, and everything important stays inside that circle because the badge is cropped to a circle. Plain cream paper background, no text, letters or numbers.

Finish level: half finished: color covers only part of each shape, some lines drawn twice, light eraser smudges.

Subject: a small folded paper note, like a little letter, floating alone in the middle with a dotted pencil line trailing behind it as if it drifted a long way. The address area on the note is blank, drawn as a few wavy scribbles that are not readable. A tiny heart sticker half colored in seals it. Colors: pale butter yellow (#fff4d6) paper, pink (#ffb3c9) heart.
```

### #7 Not That One (`wrong_piece`, Chương 02)

```
Draw a square 1:1 game badge icon in a loose, unpolished hand-drawn sketch style: pencil and colored pencil on cream paper, scribbly construction lines left visible, strokes that overshoot their corners, like a quick doodle in a sketchbook. The main outlines are bold and dark enough to read at a small size; only the details are scribbly. A loose hand-drawn pencil circle frames the drawing, and everything important stays inside that circle because the badge is cropped to a circle. Plain cream paper background, no text, letters or numbers.

Finish level: half finished: color covers only part of each shape, some lines drawn twice, light eraser smudges.

Subject: a neat row of four cute pastel square blocks, and squeezed in among them one strange piece made of six squares that don't line up, slightly crooked and off the grid, colored with a dull grey-purple that matches nothing else. It is drawn with a different, harder pencil, as if someone else added it. Cute but slightly wrong. Colors: pastel peach (#ffc4a0), mint (#b4ebc4), sky (#9fd8ff) and lavender (#cfbdff) blocks; the strange piece is grey-purple (#857f93).
```

### #8 Plus One (`third_player`, Chương 02)

```
Draw a square 1:1 game badge icon in a loose, unpolished hand-drawn sketch style: pencil and colored pencil on cream paper, scribbly construction lines left visible, strokes that overshoot their corners, like a quick doodle in a sketchbook. The main outlines are bold and dark enough to read at a small size; only the details are scribbly. A loose hand-drawn pencil circle frames the drawing, and everything important stays inside that circle because the badge is cropped to a circle. Plain cream paper background, no text, letters or numbers.

Finish level: half finished: color covers only part of each shape, some lines drawn twice, light eraser smudges.

Subject: two square blocks sitting side by side on a simple ground line, one pink and one sky blue, lit from above. Under them the pencil shading shows three shadows instead of two: the third shadow sits right next to them, but there is no block above it. Cute but slightly wrong. Colors: pink (#ffb3c9) and sky blue (#9fd8ff) blocks, soft grey shadows.
```

### #9 Pointy Roof (`house_drawing`, Chương 03)

```
Draw a square 1:1 game badge icon in a loose, unpolished hand-drawn sketch style: pencil and colored pencil on cream paper, scribbly construction lines left visible, strokes that overshoot their corners, like a quick doodle in a sketchbook. The main outlines are bold and dark enough to read at a small size; only the details are scribbly. A loose hand-drawn pencil circle frames the drawing, and everything important stays inside that circle because the badge is cropped to a circle. Plain cream paper background, no text, letters or numbers.

Finish level: fading: sparse color, visible eraser marks, some lines faint and broken, the paper slightly yellowed like an old photo.

Subject: a small piece of paper with a child's wax crayon drawing on it, held on with a strip of tape. The crayon drawing is a very simple house built out of square blocks: a pointy lavender roof made of two T-shaped pieces, pink walls, and a sky blue floor along the bottom. The child's crayon strokes are thick and wobbly, unlike the pencil lines around them. Colors: lavender (#c9b6f2) roof, pink (#f7b6cf) walls, sky blue (#8ccfff) floor, slightly faded.
```

### #10 Afterimage (`board_remembers`, Chương 03)

```
Draw a square 1:1 game badge icon in a loose, unpolished hand-drawn sketch style: pencil and colored pencil on cream paper, scribbly construction lines left visible, strokes that overshoot their corners, like a quick doodle in a sketchbook. The main outlines are bold and dark enough to read at a small size; only the details are scribbly. A loose hand-drawn pencil circle frames the drawing, and everything important stays inside that circle because the badge is cropped to a circle. Plain cream paper background, no text, letters or numbers.

Finish level: fading: sparse color, visible eraser marks, some lines faint and broken, the paper slightly yellowed like an old photo.

Subject: a row of square blocks on a small hand-ruled grid that has just been cleared: the blocks have been erased, leaving eraser crumbs and smudges, but the faint ghost of every block is still there, softly glowing through the paper as if the board remembers them. A few sparkle doodles above the row. Colors: very pale lavender (#cfbdff) and pink (#ffb3c9) glow in the erased row.
```

### #11 ??? (`river`, Chương 04) — gửi kèm sketch avatar

```
Using the attached references:
- The sketch of a chibi girl is River: keep her face, hairstyle, outfit and proportions (beret with a looped ribbon and two roses, X-shaped hair clip, long wavy silver hair, small angel wings, cat tail with a ribbon bow, white dress, crossbody bag with a teddy bear charm, knit leg warmers, shoes with bows).
- The badge image, if attached, is only a style reference.

Draw a square 1:1 game badge icon in a loose, unpolished hand-drawn sketch style: pencil and colored pencil on cream paper, scribbly construction lines left visible, strokes that overshoot their corners, like a quick doodle in a sketchbook. The main outlines are bold and dark enough to read at a small size; only the details are scribbly. A loose hand-drawn pencil circle frames the drawing, and everything important stays inside that circle because the badge is cropped to a circle. Plain cream paper background, no text, letters or numbers.

Finish level: almost erased: mostly bare grey pencil outlines, large parts rubbed out, a single small accent of color.

Subject: River, shown from the chest up, smiling softly with gently curved eyes. Her body, outfit and the edges of her hair are half rubbed out with an eraser and fade into the paper, but her face and her smile are drawn clearly and carefully, the most finished part of the picture, as if it is the one thing that is still remembered. The only color is a soft pink blush on her cheeks and a touch of pink on one rose. Tender, bittersweet mood.
```

### #12 Leave Them Be (`pacifist`, Chương 05)

```
Draw a square 1:1 game badge icon in a loose, unpolished hand-drawn sketch style: pencil and colored pencil on cream paper, scribbly construction lines left visible, strokes that overshoot their corners, like a quick doodle in a sketchbook. The main outlines are bold and dark enough to read at a small size; only the details are scribbly. A loose hand-drawn pencil circle frames the drawing, and everything important stays inside that circle because the badge is cropped to a circle. Plain cream paper background, no text, letters or numbers.

Finish level: shaky and faint: thin trembling lines, washed-out color, a warm dusk-pink tint on the paper.

Subject: a small pile of pastel square blocks resting together at the bottom of a hand-ruled grid. One row is completely full, which would normally make it disappear, but it stays, untouched and safe. A tiny hand-drawn heart floats above the full row. Peaceful, protective mood. Colors: washed-out pink (#ffb3c9), lavender (#cfbdff), sky (#9fd8ff) and butter (#ffe08a) blocks.
```

### #13 Reminiscence (`ending`) — gửi kèm sketch avatar

```
Using the attached references:
- The sketch of a chibi girl is River: keep her face, hairstyle, outfit and proportions (beret with a looped ribbon and two roses, X-shaped hair clip, long wavy silver hair, small angel wings, cat tail with a ribbon bow, white dress, crossbody bag with a teddy bear charm, knit leg warmers, shoes with bows).
- The badge image, if attached, is only a style reference.

Draw a square 1:1 game badge icon in a loose, unpolished hand-drawn sketch style: pencil and colored pencil on cream paper, scribbly construction lines left visible, strokes that overshoot their corners, like a quick doodle in a sketchbook. The main outlines are bold and dark enough to read at a small size; only the details are scribbly. A loose hand-drawn pencil circle frames the drawing, and everything important stays inside that circle because the badge is cropped to a circle. Plain cream paper background, no text, letters or numbers.

Finish level: finished for the first time: confident lines, complete warm colored pencil fill, nothing erased.

Subject: River, full body and small, sitting on green grass and smiling happily with her eyes closed, next to a little house built out of square blocks: a pointy lavender roof, pink walls with a small brown door, and a sky blue floor. In front of her, a pink block and a sky blue block sit side by side, touching. Behind them, a soft blue sky with one white cloud and a butter-yellow sun. River wears her white outfit with pink roses and a lavender ribbon. Warm, peaceful, bittersweet mood, like a drawing finally completed. Colors: sky (#bfe3ff), cloud white, sun (#ffe9a8), grass (#a9dc9a), roof (#c9b6f2), walls (#f7b6cf), floor (#8ccfff), door (#b98a6a).
```

---

## Bộ 2: Badge thường

Phong cách lấy từ icon hạng có sẵn (`assets/rank/gold.png`): sticker phẳng, viền nâu tím đậm `#4e3d4a`, màu pastel của khối trong game, một vệt sáng trắng chéo ở góc trên trái. Mỗi mốc một màu nền, và càng lên cao càng nhiều chi tiết vàng (`#ffd36e`).

Ảnh tạo xong thì thay ảnh cho badge đã có trên Creator Hub. Id của 9 badge mốc giữ nguyên.

### Mốc #1 Block Rookie (`score1000`, điểm 1 000)

```
Draw a square 1:1 game badge icon in a flat, cute sticker style: thick rounded dark plum outlines (#4e3d4a) around every shape, flat pastel fills with no gradients, one soft white diagonal highlight streak near the top left, slightly rounded corners everywhere, like a friendly mobile puzzle game icon. A round badge disc with the same thick outline fills most of the square, and everything important stays inside it because the badge is cropped to a circle. Plain white background outside the disc, no text, letters or numbers.

Disc color: pastel butter yellow (#ffe08a).

Subject: one single square block, plain with no face, in the center of the disc, with three tiny sparkle stars popping around it, the very first block placed. Block color: sky blue (#9fd8ff).
```

### Mốc #2 Regular (`level5`, level 5)

```
Draw a square 1:1 game badge icon in a flat, cute sticker style: thick rounded dark plum outlines (#4e3d4a) around every shape, flat pastel fills with no gradients, one soft white diagonal highlight streak near the top left, slightly rounded corners everywhere, like a friendly mobile puzzle game icon. A round badge disc with the same thick outline fills most of the square, and everything important stays inside it because the badge is cropped to a circle. Plain white background outside the disc, no text, letters or numbers.

Disc color: pastel mint (#b4ebc4).

Subject: a small stack of two square blocks, one on top of the other, with a little check-mark ribbon tag hanging from the top block, showing someone who keeps coming back. Block colors: peach (#ffc4a0) and pink (#ffb3c9).
```

### Mốc #3 Line Clearer (`score5000`, điểm 5 000)

```
Draw a square 1:1 game badge icon in a flat, cute sticker style: thick rounded dark plum outlines (#4e3d4a) around every shape, flat pastel fills with no gradients, one soft white diagonal highlight streak near the top left, slightly rounded corners everywhere, like a friendly mobile puzzle game icon. A round badge disc with the same thick outline fills most of the square, and everything important stays inside it because the badge is cropped to a circle. Plain white background outside the disc, no text, letters or numbers.

Disc color: pastel sky blue (#9fd8ff).

Subject: one full horizontal row of five square blocks across the middle of the disc, bursting into small stars and confetti as the line clears, with short speed lines on both ends. Block colors: alternating butter (#ffe08a), pink (#ffb3c9) and mint (#b4ebc4).
```

### Mốc #4 Puzzler (`level10`, level 10)

```
Draw a square 1:1 game badge icon in a flat, cute sticker style: thick rounded dark plum outlines (#4e3d4a) around every shape, flat pastel fills with no gradients, one soft white diagonal highlight streak near the top left, slightly rounded corners everywhere, like a friendly mobile puzzle game icon. A round badge disc with the same thick outline fills most of the square, and everything important stays inside it because the badge is cropped to a circle. Plain white background outside the disc, no text, letters or numbers.

Disc color: pastel lavender (#cfbdff).

Subject: a small group of square blocks with a T-shaped gap, and a T-shaped piece made of four rounded squares sliding down into the gap with a curved motion arrow, a perfect fit. Block colors: aqua (#9ee6e0) group, pink (#ffb3c9) T piece.
```

### Mốc #5 Combo Master (`score10000`, điểm 10 000)

```
Draw a square 1:1 game badge icon in a flat, cute sticker style: thick rounded dark plum outlines (#4e3d4a) around every shape, flat pastel fills with no gradients, one soft white diagonal highlight streak near the top left, slightly rounded corners everywhere, like a friendly mobile puzzle game icon. A round badge disc with the same thick outline fills most of the square, and everything important stays inside it because the badge is cropped to a circle. Plain white background outside the disc, no text, letters or numbers.

Disc color: pastel peach (#ffc4a0).

Subject: three rows of square blocks stacked on top of each other, all clearing at the same moment, each row flashing with a bright outline, with a big starburst behind them and small gold stars (#ffd36e) flying out. Energetic, celebratory. Block colors: coral (#ff9e9e), butter (#ffe08a), sky (#9fd8ff).
```

### Mốc #6 Block Smith (`level20`, level 20)

```
Draw a square 1:1 game badge icon in a flat, cute sticker style: thick rounded dark plum outlines (#4e3d4a) around every shape, flat pastel fills with no gradients, one soft white diagonal highlight streak near the top left, slightly rounded corners everywhere, like a friendly mobile puzzle game icon. A round badge disc with the same thick outline fills most of the square, and everything important stays inside it because the badge is cropped to a circle. Plain white background outside the disc, no text, letters or numbers.

Disc color: pastel aqua (#9ee6e0).

Subject: a cute little hammer with a rounded head tapping a square block that sits on a small rounded anvil, with tiny sparkles flying from the tap, as if the block is being crafted. Block color: pink (#ffb3c9); hammer head gold (#ffd36e) with a peach handle (#ffc4a0); anvil soft grey-lavender.
```

### Mốc #7 Grid Legend (`score25000`, điểm 25 000)

```
Draw a square 1:1 game badge icon in a flat, cute sticker style: thick rounded dark plum outlines (#4e3d4a) around every shape, flat pastel fills with no gradients, one soft white diagonal highlight streak near the top left, slightly rounded corners everywhere, like a friendly mobile puzzle game icon. A round badge disc with the same thick outline fills most of the square, and everything important stays inside it because the badge is cropped to a circle. Plain white background outside the disc, no text, letters or numbers.

Disc color: pastel pink (#ffb3c9).

Subject: a small square game board seen from the front, a 4 by 4 grid filled with colorful blocks, glowing softly, framed by a gold laurel wreath (#ffd36e) curving around the bottom and sides. Block colors: the full pastel set, butter, sky, peach, mint, lavender, aqua.
```

### Mốc #8 Veteran (`level30`, level 30)

```
Draw a square 1:1 game badge icon in a flat, cute sticker style: thick rounded dark plum outlines (#4e3d4a) around every shape, flat pastel fills with no gradients, one soft white diagonal highlight streak near the top left, slightly rounded corners everywhere, like a friendly mobile puzzle game icon. A round badge disc with the same thick outline fills most of the square, and everything important stays inside it because the badge is cropped to a circle. Plain white background outside the disc, no text, letters or numbers.

Disc color: pastel coral (#ff9e9e).

Subject: a round medal hanging from a short striped ribbon, with three small square blocks in a pyramid embossed on the medal face, and three small stars above it. Medal gold (#ffd36e) with a darker gold rim (#e0a93a); ribbon in sky blue (#9fd8ff) and lavender (#cfbdff) stripes.
```

### Mốc #9 Block Master (`level50`, level 50; tên trên Roblox là "Block Expert")

```
Draw a square 1:1 game badge icon in a flat, cute sticker style: thick rounded dark plum outlines (#4e3d4a) around every shape, flat pastel fills with no gradients, one soft white diagonal highlight streak near the top left, slightly rounded corners everywhere, like a friendly mobile puzzle game icon. A round badge disc with the same thick outline fills most of the square, and everything important stays inside it because the badge is cropped to a circle. Plain white background outside the disc, no text, letters or numbers.

Disc color: gold (#ffd36e) with a darker gold inner ring (#e0a93a).

Subject: a pyramid of six square blocks in all the pastel colors (three on the bottom, two in the middle, one on top), with a small rounded gold crown sitting on the top block, sparkles all around. The most special and celebratory of the set.
```

### Badge hạng (đang hoãn theo LAUNCH.md) — gửi kèm icon hạng tương ứng

Chỉ cần khi bật lại badge hạng. Dùng một prompt cho cả ba, đổi tên hạng và file đính kèm:

```
Using the attached rank icon as the exact design reference (shield shape, colors, block symbol, outline thickness and highlight), create a square 1:1 Roblox badge icon of the same rank. Keep the shield and its symbol exactly the same, centered and a little smaller so it fits inside a circle crop. Behind the shield, add a round disc in a lighter tint of the shield's color with the same thick dark plum outline (#4e3d4a), and a few small sparkle stars around the shield. Flat, cute sticker style, no gradients, plain white background outside the disc, no text, letters or numbers.

Rank: Gold
```

Đổi dòng cuối thành `Rank: Diamond` hoặc `Rank: Master`, và đính kèm `diamond.png` hoặc `master.png`.
