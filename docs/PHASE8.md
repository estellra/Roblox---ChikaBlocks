# Giai đoạn 8: Âm thanh, nhạc và hiệu ứng

> Plan lập ngày 2026-12-04; ba câu hỏi về asset, âm lượng và nhạc đã chốt cùng ngày (xem [Quyết định](#quyết-định)). Gồm 3 mốc M34–M36 cho bản hiện tại (solo, Co-op, PVP, các tutorial). Gói SFX/VFX bán theo kiểu cosmetic vẫn thuộc giai đoạn 4.

## Bối cảnh

- **Âm thanh:** trong code chưa có gì: không có `Sound`, `SoundGroup` hay `AudioPlayer`. `Theme.Images.Sound` và `Theme.Images.Settings` là icon đã upload nhưng chưa dùng.
- **VFX đã có** (chỉ là UI 2D, dùng tween):
  - `BoardView.playMoveEffects`: ô bị xóa chớp rồi co lại, ô còn lại của khối vừa đặt hiện lần lượt, bảng giật nhẹ (`PUNCH_SCALE`) khi xóa từ 2 đường.
  - `BoardView`: bóng khối (ghost) lướt theo con trỏ, các hàng sắp xóa được tô sáng, viền nhấn nước của bạn chơi Co-op (`accent`).
  - `Hud.showGain`: chữ "+điểm" bay lên. `ComboPopup`: linh vật với câu "Combo xN!" / "Board clear!" và `sparkle()`.
  - Game Over: mascot vui hay buồn, tiêu đề "New best!". Dòng "Level up!" trong `Hud.showRewards`.
  - PVP: `pushBoard(side)` đẩy bảng khi nhận rác, dòng "+N garbage from …".
- Những chỗ để gắn âm thanh đã có sẵn:
  - Mọi nước đi của solo và tutorial đi qua `GameController` (gọi `playMoveEffects` ở dòng 789); Co-op đi qua `GameController.sourceChanged`.
  - `DragController.pick` / `drop` / `returnToTray` / `rotate`.
  - Nút bấm đều tạo bằng `Clay.button` / `Clay.iconButton`.
  - PVP: `PvpRunController` (`startClock`, `onResult`, `showResult`).

## Quyết định

1. **Dùng `Sound` + `SoundGroup` (API cũ), không dùng Audio API.** Toàn bộ âm thanh là 2D và chỉ phát trên client, nên chỉ cần 2 `SoundGroup` (`Music`, `SFX`) là đủ để chỉnh âm lượng từng kênh. Audio API phải nối dây (`Wire`) cho từng nguồn mà không đem lại gì thêm ở đây.
2. **Chỉ client phát âm thanh.** Server không phát gì: nước của bạn chơi Co-op hay rác PVP đều đã có sự kiện tới client, client tự phát.
3. **Asset để placeholder, bạn tự tạo sau.** Code và bảng `Theme.Sounds` làm xong với id rỗng (`""`). `Audio.play` bỏ qua im lặng cue chưa có id; trong Studio thì in cảnh báo một lần cho mỗi cue. Asset tự tạo phải upload dưới cùng chủ sở hữu (tài khoản hoặc Group) với experience thì mới phát được. Muốn nghe thử trước khi có asset thật thì tạm điền id tiếng có sẵn của Roblox, không bắt buộc.
4. **Cài đặt: hai thanh trượt âm lượng, Music và SFX**, từ 0 đến 100 %, bước 10 %. Kéo về 0 là tắt. Mặc định Music 50 %, SFX 80 %. Lưu trong profile để giữ giữa các thiết bị.
5. **Nhạc theo phong cách lo-fi dễ thương:** nhịp chậm, êm, không lấn tiếng SFX. Bài PVP vẫn lo-fi nhưng nhịp nhanh hơn.
6. **Tôn trọng `GuiService.ReducedMotionEnabled`:** khi người chơi bật giảm chuyển động thì bỏ rung, chớp và confetti; âm thanh vẫn giữ.
7. **Không đổi luật chơi, không đổi remote của gameplay.** Chỉ thêm một remote cho cài đặt.

## Kiến trúc

| File | Mới? | Vai trò |
|---|---|---|
| `src/client/Util/Audio.luau` | Mới | Tạo 2 `SoundGroup`, `play(cue, pitch?)`, `setMusic(track)` (chuyển bài mờ dần trong 0,6 giây), `setVolume(kênh, 0..1)` đặt `SoundGroup.Volume`. Cue chưa có id thì bỏ qua. Cue nào phát chồng nhau được (đặt khối nhanh) thì clone ra rồi tự hủy khi phát xong |
| `src/client/Views/Theme.luau` | Sửa | Thêm bảng `Theme.Sounds` (cue → asset id, âm lượng riêng của cue), cạnh `Theme.Images`. Id để `""` cho tới khi có asset |
| `src/shared/Net.luau`, `src/server/PlayerData.luau`, `src/shared/Config.luau` | Sửa | Remote `SetVolume(channel, level)`; profile có thêm `volume = { music = 0.5, sfx = 0.8 }` (mặc định ở `Config.AUDIO`). Profile cũ chưa có thì dùng mặc định, không cần migration |
| `src/server/Services/SettingsService.luau` | Mới | Gọi `PlayerData.setVolume`: chỉ nhận `music` / `sfx` và số hữu hạn (loại NaN và ±inf), kẹp vào 0..1 rồi làm tròn tới 0,1; có giới hạn tần suất. Không gửi lại Profile (client đã áp dụng) |
| `src/client/Views/SettingsView.luau`, `src/client/Controllers/SettingsController.luau` | Mới | Panel có 2 thanh trượt, mở từ nút ⚙ trong menu và nút Settings trong panel Pause. Thanh trượt theo lần nhấn và kéo trên thanh (tự xử lý input, không dùng `UIDragDetector`), chạm vào thanh thì nhảy tới chỗ chạm; tay cầm chọn thanh rồi trái/phải đổi 10 %, B để đóng. Âm lượng đổi ngay khi kéo, chỉ gửi lên server khi thả tay (hoặc mỗi lần bấm trái/phải) |
| `Clay.luau` | Sửa | `Clay.button` và `Clay.iconButton` phát `click`, nên mọi nút đều có tiếng mà không phải sửa từng chỗ |
| `GameController`, `DragController`, `Hud`, `TrayView`, `PvpRunController`, `MenuController` | Sửa | Gọi `Audio.play` / `Audio.setMusic` ở các chỗ đã kể trên |
| `BoardView`, `ComboPopup`, `PvpView`, `OpponentBoardView` | Sửa | VFX của M36 |

## Danh sách cue

| Nhóm | Cue | Phát khi |
|---|---|---|
| UI | `click` | Bấm bất kỳ nút Clay nào |
| UI | `open` | Mở panel (Pause, Game Over, Leaderboard, Wardrobe, Settings) |
| Kéo thả | `pick` | Nhặt khối |
| Kéo thả | `place` | Đặt khối thành công |
| Kéo thả | `invalid` | Thả ở chỗ không đặt được, khối về khay |
| Kéo thả | `rotate` | Xoay khối |
| Bảng | `clear` | Xóa đường. **Cao độ tăng theo số đường xóa cùng lúc** (1, 2, 3+) |
| Bảng | `combo` | Combo từ x2. **Cao độ tăng theo mức combo**, tối đa ở x6 |
| Bảng | `boardClear` | Dọn sạch bảng |
| Bảng | `deal` | Ra bộ khối mới |
| Ván | `gameOver`, `newBest` | Màn Game Over (có kỷ lục mới thì phát `newBest` thay `gameOver`) |
| Ván | `revive` | Hồi sinh thành công |
| Ván | `levelUp` | Lên level ở màn Game Over |
| Tutorial | `lessonDone` | Qua một bài |
| Co-op | `partnerPlace` | Bạn chơi đặt khối (nhỏ hơn `place`) |
| Co-op | `invite` | Nhận lời mời Co-op hoặc Duel |
| PVP | `matchFound` | Ghép được trận |
| PVP | `countdown`, `go` | Đếm 3-2-1 và lúc bắt đầu |
| PVP | `tick` | Mỗi giây trong 10 giây cuối |
| PVP | `garbageSend`, `garbageHit` | Gửi rác đi, nhận rác vào |
| PVP | `win`, `lose` | Màn kết quả |

Nhạc gồm 3 bài lặp, đều lo-fi dễ thương: **Menu** (nhẹ nhất), **Play** (solo, Co-op, tutorial) và **PVP** (nhịp nhanh hơn). Chưa có bài PVP thì PVP dùng tạm bài Play. Mở panel Game Over hay Pause thì nhạc nhỏ xuống còn một nửa.

## VFX bổ sung (M36)

Chỉ dùng `ImageLabel` cùng tween, giống phần đã có; `ParticleEmitter` không chạy trong UI 2D. Mảnh vụn và lấp lánh lấy từ một pool nhỏ, không tạo mới mỗi lần.

1. **Lấp lánh dọc đường bị xóa:** dùng ảnh `Theme.Images.Sparkle` sẵn có, bung ra từ các ô đang co lại.
2. **Combo leo thang:** viền bảng sáng lên theo mức combo (x2, x4, x6), tắt khi combo về 0.
3. **Dọn sạch bảng:** một vệt sáng quét ngang bảng (`UIGradient` chạy `Offset`) kèm confetti.
4. **Kỷ lục mới:** confetti trên panel Game Over.
5. **Lên level:** dòng "Level up!" bật lên cùng tiếng `levelUp`.
6. **PVP:**
   - Gửi rác: một vệt bay từ bảng mình sang bảng nhỏ của đối thủ.
   - Nhận rác: viền đỏ chớp phía rác vào, cộng với `pushBoard` đã có.
   - 10 giây cuối: đồng hồ đập theo nhịp `tick`.

Mọi hiệu ứng ở mục này đều tắt khi `ReducedMotionEnabled` bật (âm thanh vẫn phát).

## Các mốc

| Mốc | Nội dung | Xong khi |
|---|---|---|
| **M34** | `Audio.luau`, `Theme.Sounds` (placeholder), cài đặt lưu trong profile và `SettingsView` có thanh trượt, tiếng `click` / `open`, chỗ chuyển 3 bài nhạc | Kéo thanh Music và SFX trong menu và Pause bằng chuột, cảm ứng và tay cầm; vào lại vẫn giữ mức đã chọn; `setMusic` được gọi đúng bài giữa menu, ván thường và PVP (kiểm bằng log khi chưa có asset) |
| **M35** | Toàn bộ cue gameplay ở bảng trên, cho solo, Co-op, PVP và các tutorial | Đi hết một ván mỗi chế độ trong Studio: cue nào cũng được gọi đúng lúc (kiểm bằng log khi chưa có asset), không cue nào kêu hai lần (một nước đi được server xác nhận hay resync thì không phát lại) |
| **M36** | VFX bổ sung, kể cả trường hợp `ReducedMotionEnabled` | Xem được trên PC và Device Simulator (điện thoại dọc và ngang); khung hình không tụt khi xóa nhiều đường liên tục |

Sau M35: bạn tạo asset và điền id vào `Theme.Sounds`, rồi nghe lại để chỉnh âm lượng từng cue và cao độ của `clear` / `combo`.

## Test

- **Lune:**
  - Server chỉ nhận `music` / `sfx`; giá trị không phải số, NaN, ±inf thì bỏ; ngoài 0..1 thì kẹp lại; làm tròn tới 0,1. Profile cũ chưa có `volume` thì dùng mặc định.
  - Mọi cue trong bảng có trong `Theme.Sounds` (id được phép rỗng tới khi có asset).
- **Studio:**
  - Một ván mỗi chế độ (solo, Co-op với `coopbot`, PVP với bot) và một tutorial, đối chiếu với bảng cue.
  - Kéo SFX về 0 thì không còn tiếng nào; kéo Music về 0 thì nhạc im ngay; kéo lên lại thì nghe lại.
  - Output không có lỗi "failed to load" (chưa có quyền dùng asset).
- **Thủ công sau khi publish** (thêm vào [LAUNCH.md](LAUNCH.md)):
  - Âm thanh có phát trên server thật và điện thoại thật.
  - Cài đặt giữ nguyên khi vào server khác.
  - Âm lượng nhạc so với SFX nghe có ổn trên loa điện thoại không.

## Rủi ro

- **Quyền dùng asset:** asset của người khác mà chưa chia sẻ quyền cho experience thì không phát được, và Studio có thể chạy khác server thật. Phải kiểm Output trên bản publish.
- **Phát hai lần:** client đoán trước kết quả nước đi rồi server mới xác nhận, nên âm thanh chỉ được gắn vào nước đi do chính client đoán trước (như `playMoveEffects` đang làm), không gắn vào lúc resync.
- **Điện thoại yếu:** giới hạn số `Sound` phát cùng lúc (khoảng 8); confetti lấy từ pool.

- **Quên điền asset:** cue thiếu id thì im lặng chứ không lỗi, nên dễ publish với id rỗng. LAUNCH.md có dòng kiểm việc này.

## Kết quả M34

Làm ngày 2026-12-04, đã chạy thử trong Studio (Rojo sync, một client, PC 1276×584). Chưa commit.

### Đã làm

- `Util/Audio.luau`: hai `SoundGroup` (`Music`, `SFX`) trong `SoundService`, `play(cue, pitch?)` (tối đa 8 tiếng cùng lúc, tiếng không tải được cũng được dọn sau 6 giây), `setMusic(track)` mờ dần 0,6 giây, `setDucked` (nhạc còn một nửa dưới panel Pause / Game Over), `setVolume` / `getVolume`.
- `Theme.Sounds` (25 cue của bảng trên) và `Theme.Music` (`menu`, `play`, `pvp`), id đều là `""`. Studio in `[Audio] "<tên>" has no asset yet` một lần cho mỗi tên.
- Lưu âm lượng: `PlayerData.volume`, `PlayerData.setVolume`, remote `SetVolume`, `SettingsService`, trường `volume` trong Profile.
- Panel Settings: nút ⚙ trong menu (bên trái Tutorial) và nút **Settings** dưới Menu trong panel Pause. Khi mở từ Pause, Backspace / B chỉ đóng Settings, không Resume (`Hud.holdPauseKeys`).
- Đã gắn: `click` cho mọi nút Clay (cả nút tròn), `open` khi mở Pause, Leaderboard, Wardrobe, Settings; nhạc `menu` khi hiện menu, `play` khi vào ván, `pvp` khi vào trận PVP (cả tutorial PVP), nhạc nhỏ lại dưới panel.

### Khác plan

- Tên remote và trường dữ liệu: `SetVolume` và `volume` thay cho `SetSetting` và `settings`.
- Server không gửi lại Profile sau `SetVolume`. Client đã đổi một kênh trong phiên thì giữ mức của mình, không bị một Profile cũ (gửi trước khi server lưu) kéo ngược lại.
- Kéo thanh SFX thì phát `click` ở mỗi bước, để nghe được mức mới.
- Settings mở trên nền trời (che bàn chơi) giống Wardrobe, kể cả khi mở từ Pause.

### Test

- `lune run tests/run.luau`: **529 pass, 0 fail** (thêm 4 test cho `setVolume` và mặc định khớp `Config.AUDIO`). `stylua --check`: sạch. `selene src`: 0 lỗi, 2 cảnh báo có sẵn. `rojo build`: được.
- Studio, PC:
  - Menu → ⚙ mở Settings (Music 50 %, SFX 80 %). Kéo thanh Music bằng chuột từ 50 % về 20 %, bấm cuối thanh SFX nhảy lên 100 %. `SoundGroup` đổi ngay; Profile từ server trả về `music=0.2 sfx=1`.
  - Backspace đóng Settings, menu hiện lại.
  - Trong ván: Pause → Settings → Backspace đóng Settings, panel Pause vẫn mở; Backspace lần nữa mới Resume.
  - Chọn thanh Music (đặt `SelectedObject` bằng lệnh), bấm Right, Right, DPadRight: 0,2 → 0,5, lựa chọn vẫn ở thanh.
  - Gửi `SetVolume` với NaN và kênh `master`: bị bỏ qua.
  - Output: chỉ có cảnh báo placeholder của `menu`, `play`, `open`, `click` và cảnh báo `ContentId 203785492` có từ trước.
- Dữ liệu `PlayerData_Dev` của tài khoản thử: âm lượng để lại mặc định (50 % / 80 %).

### Chưa kiểm được

- Nghe thật: chưa có asset, nên chuyển bài, mờ dần và nhạc nhỏ lại dưới panel mới chỉ kiểm qua code và log.
- Tay cầm thật (A trên thanh, cần trái, B); cảm ứng và Device Simulator (điện thoại dọc / ngang: nút ⚙ cạnh Tutorial, panel Pause thêm một nút).
- Vào lại server khác vẫn giữ mức đã chọn (cần bản publish).

## Kết quả M35

Làm ngày 2026-12-05, đã chạy thử trong Studio (Rojo sync, một client, PC). Chưa commit.

### Đã làm

| Cue | Gắn ở |
|---|---|
| `pick`, `invalid` | `DragController.pick`; `drop` khi khối không đặt được mà đang ở trên bảng (thả lại vào khay hay hủy bằng phím thì im) |
| `place`, `partnerPlace`, `clear`, `combo`, `boardClear` | `GameController.playMoveSounds`, gọi cạnh `playMoveEffects` (nước solo đoán trước, và `sourceChanged` của Co-op / PVP). `clear` cao 1 / 1,12 / 1,25 theo số đường; `combo` từ x2 (1,00) tới x6 (1,24) |
| `rotate` | `GameController.tryRotate` khi xoay được (mọi chế độ, cả khi đang kéo) |
| `deal` | `TrayView.render` khi có khối mới hiện ra (một lần cho cả bộ). Vẽ lại khay solo khi rời Co-op / PVP thì im (`renderQuietly`) |
| `gameOver`, `newBest` | `GameController.presentGameOver` (Co-op chỉ có `gameOver`). Không đặt trong `Hud.showGameOver` vì màn hoàn thành tutorial cũng gọi hàm đó |
| `levelUp` | `Hud.showRewards`, lúc thanh EXP đầy |
| `revive` | Trạng thái ván (solo và Co-op) gửi với lý do `revive` (Co-op: cả hai người nghe) |
| `lessonDone` | Bước tutorial `next` và `done` của solo và Co-op; `next` của PVP (bài cuối PVP là trận thử, kết thúc bằng `win` / `lose`) |
| `invite` | `CoopInviteView.add` khi là lời mời mới (Co-op và Duel) |
| `matchFound` | Mỗi trận PVP bắt đầu, trừ các bài của tutorial PVP |
| `countdown`, `go` | `PvpView.setCountdown`: mỗi số 3-2-1, và `go` khi hết đếm |
| `tick` | `PvpRunController.tick`: mỗi giây từ 10 giây cuối (không có ở bài tutorial không tính giờ) |
| `garbageSend`, `garbageHit` | Nước PVP đoán trước có `attack > 0`; kết quả server có rác vào bảng |
| `win`, `lose` | `PvpView.showResult` theo kết quả (hòa thì im) |

- `Audio.history` và lệnh debug `sounds [clear]`: 100 cue gần nhất (kèm cao độ) và bài nhạc đang phát, vì cue placeholder không kêu.

### Khác plan

- `matchFound` phát cho mọi trận PVP (Ranked, Duel, bot), không chỉ Ranked: trận nào cũng mở bằng màn VS.
- Hòa và trận bị hủy không có tiếng kết quả.

### Test

- `lune run tests/run.luau`: **529 pass, 0 fail**. `stylua --check`: sạch. `selene src`: 0 lỗi, 2 cảnh báo có sẵn. `rojo build`: được.
- Studio, PC, đọc bằng lệnh `sounds`:
  - Solo: vào ván `deal`; 12 nước kéo thả `pick place` (×12), `clear`, `deal` mỗi bộ mới; xoay khi đang kéo `pick rotate`; thả lên ô đã có khối `pick invalid`; chơi tự động tới hết: combo x2 → x6 với cao độ 1,00 → 1,24, rồi `gameOver`.
  - Lên level (đẩy EXP gần mốc bằng `addexp`): `gameOver levelUp`. Hồi sinh bằng giao dịch giả (`fakepurchase` với mã mới): `revive deal`.
  - Co-op với `coopbot`: `deal`, `place`, `partnerPlace`, `gameOver`. Rời run về menu: không còn `deal` thừa (lỗi tìm được và đã sửa).
  - Lời mời giả (`coop invite`): `invite`.
  - PVP với bot: `matchFound deal countdown countdown countdown go`, nhạc `pvp`; nhận rác (`pvp nil 2 garbage`): `garbageHit`; 10 giây cuối: 10 lần `tick`, rồi `lose` (bot thắng).
  - Tutorial PVP: bài 1 `place clear lessonDone`, bài 2 (xóa 2 hàng) `place clear@1.12 garbageSend lessonDone`, bài mới `deal`.
  - Tutorial Co-op (`cooptutorial finish`): đi hết 5 bài; lịch sử khi đó giữ 40 cue nên chỉ còn thấy `lessonDone` cuối (đã tăng lên 100). Tutorial solo: `place clear lessonDone deal`.
  - Output: chỉ có cảnh báo placeholder của từng cue và cảnh báo `ContentId 203785492` có từ trước.
- Dữ liệu `PlayerData_Dev` của tài khoản thử đã đổi: lên level 8 (do `addexp`), thêm một giao dịch hồi sinh giả (`m35-…`) đã dùng cho ván thử.

### Chưa kiểm được

- `boardClear` (chưa dọn sạch bảng lần nào khi thử; đi cùng nhánh với `combo`). `newBest` (ván thử không vượt kỷ lục). Hồi sinh Co-op (cần mua thật hoặc hai người).
- Nghe thật: chưa có asset. Âm lượng từng cue và độ cao của `clear` / `combo` cần chỉnh lại khi có tiếng.
- Tay cầm, cảm ứng, hai tài khoản thật.

## Asset (2026-12-05)

- 25 SFX tạo bằng ElevenLabs (`eleven_text_to_sound_v3`, prompt ngắn theo phong cách clay dễ thương); 3 bài nhạc bạn tự làm bằng phần mềm khác. Tất cả đã upload và điền vào `Theme.Sounds`, `Theme.Music`.
- Studio: cả 28 asset tải được, không lỗi quyền. SFX dài 0,5–6 s (`lose` 6 s, `boardClear` và `newBest` 5 s); nhạc dài 86–119 s.
- `MAX_CUE_SECONDS` tăng từ 6 lên 8 để `lose` không bị cắt đuôi khi tải chậm.
- Chưa nghe trong ván thật: âm lượng từng cue, độ cao `clear` / `combo`, độ dài `deal` (3 s, phát mỗi bộ khối mới), độ rõ của `partnerPlace` (âm lượng 0.4), chỗ nối vòng lặp của nhạc. Phải kiểm lại trên bản publish.

