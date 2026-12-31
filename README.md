# Oltin Imperiyasi (Godot 4)

**Oltin Imperiyasi** — O'zbek tilidagi interfeysga ega 3D Idle Geologiya va Konchilik Tycoon o'yini (Godot 4, GDScript, Mobile renderer, 9:16 portret `540x960`).

## Tezkor ishga tushirish

1. **Godot 4.3+** (yoki 4.2+) ni oching.
2. `project.godot` faylini import qiling.
3. **F5** bosing — o'yin tashqi aktivlarsiz darhol ishga tushadi.

## 7-Bosqichli O'yin Sikli (`autoload/GameState.gd`)

1. **Geologik Qidiruv (Survey)**: 6 ta O'zbekiston konlari (`Qizilqum Chekkasi`, `Zarafshon Terrasasi`, `Nurota Tizmasi`, `Olmaliq Kamarlari`, `Chotqol Yoriqlari`, `Muruntov Chuqurligi`).
2. **Burg'ulash (Drilling)**: 3D burg'ulash uskunalari chuqurlikni oshirib, dala kern namunalarini chiqaradi.
3. **Kern Tashish (Transport)**: Sariq 3D pikaplar (`CoreTruck3D`) `Path3D` yo'li bo'ylab kernlarni daladan Bazaga tashiydi.
4. **Markaziy Kern Ombori**: Sig'im cheklovi (bottleneck) va vizual kern qutilari.
5. **Kern Kesish Sexi**: Boshlanishida buzilgan (`broken: true`); ta'mirlangach arra aylanib uchqun chiqaradi.
6. **2-Bosqichli Maydalash**: Jag'li maydalagich + Pulverizator; boshlanishida buzilgan (`broken: true`).
7. **Laboratoriya Tahlili -> Oltin Karyeri**: 3 xil pullik Tashqi Laboratoriya shartnomasi yoki bepul avto-ishlaydigan Shaxsiy Laboratoriya -> `g/t` hisobot -> Passiv `+$ / s` daromad beruvchi Oltin Karyeri (`GoldQuarry3D`).

## Boshqaruv

- **Surish (Chap tugma / 1 barmoq)**: Xaritani siljitish (pan)
- **G'ildirak / Pinch**: Yaqinlashtirish va uzoqlashtirish (zoom)
- **O'ng tugma / 2 barmoq**: Kamerani aylantirish (orbit)
- **Bosish (Tap / Click)**: 6 ta kon yoki 3 ta shahar markazidan (`1. Baza`, `2. Lab`, `3. Kontora`) birini tanlash

## Loyiha Tuzilmasi

- `project.godot` — 540x960 portret, `canvas_items` / `expand`, Mobile renderer, `GameState` autoload
- `data/balance.json` — Boshlang'ich holat, 6 kon, 3 lab shartnomasi, Shaxsiy Lab, 4 Kontora xonasi
- `autoload/GameState.gd` — 7-bosqichli simulyatsiya, signallar, har 10 soniyada `user://oltin_save.json` saqlash va oflayn daromad
- `scenes/World3D.tscn`, `scripts/World3D.gd`, `scripts/CameraRig3D.gd` — 3D dunyo, kamera va raycast tanlash
- `scripts/entities/` — `Worker3D.gd`, `CoreTruck3D.gd`, `DrillingRig3D.gd`, `ProcessingBase3D.gd`, `GoldQuarry3D.gd`
- `scenes/ui/HUD.tscn`, `scripts/ui/HUD.gd` — O'zbek tilidagi mobil HUD va pastki oynalar
- `assets/models/` — Keyinchalik `.glb` modellarni almashtirish uchun tayyor papka
