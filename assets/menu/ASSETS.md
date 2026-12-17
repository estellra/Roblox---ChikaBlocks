# Main Menu assets

The PNGs here are uploaded and their ids are in `src/client/Views/Theme.luau` → `Theme.Images`. A slot left "" shows
the stand-in in the last column.

| Theme slot | File | Shows | Stand-in if "" |
| --- | --- | --- | --- |
| `MenuLogo` | `menu_logo.png` (1024×646) | the "Chika Blocks" logo | the logo drawn in text |
| `MenuMascot` | `menu_mascot.png` (484×512) | the bun with its puzzle cube, sitting in a cloud | `MascotHappy` |
| `MenuIconPlay` | `icon_play.png` | triangle left of PLAY | text only |
| `MenuIconRanked` | `icon_ranked.png` | star medal on the Ranked tile | text only |
| `MenuIconCoop` | `icon_coop.png` | two buns on the Co-op tile | text only |
| `MenuIconLeaderboard` | `icon_leaderboard.png` | trophy on a podium | text only |
| `MenuIconCosmetic` | `icon_cosmetic.png` | hanger with the cube and tag | text only |
| `MenuIconSettings` | `icon_settings.png` | brown gear | the old Settings icon |
| `MenuIconTutorial` | `icon_tutorial.png` | open book | text only |
| `MenuIconSupport` | `icon_heart.png` (256×212) | the heart left of "Support us" (its "+♥" bubble is drawn in code) | text only |
| `MenuIconCodes` | `icon_codes.png` | gift box | text only |
| `MenuBackground` | `menu_background.png` (1024×576, from 5.webp) | the sky with its clouds | the drawn gradient sky and clouds |
| `MenuRibbon` | `menu_ribbon.png` (463×72, about the size it is shown at) | the Leaderboard's ribbon in pink, 9-sliced under the tagline | no ribbon |

The pennants under Support us and Tutorial are two stretches of the Leaderboard's `LeaderboardBunting` (offsets in
`MenuView`: `BUNTING_LEFT`, `BUNTING_RIGHT`). The mascot's cloud is drawn in code (`Clay.cloud` with a blue outline).
`icon_support.png` (heart with the bubble) is no longer used.

Re-cut from the mockup images: `python cut.py <folder with 2.webp, 3.webp, 4.webp, 5.webp> .`
