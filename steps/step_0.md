iPhone üçün "Səhərə qədər" adlı 3D oyun qururuq. Oyunçu gecə 04:00-dan 07:00-a qədər küçənin qarını barmaqla kürüyür. Əsas qayda: qar yox olmur, kürəyin qabağında yığılır və harasa tökülməlidir. Məqsəd ASMR kimi ləzzətli kürümədir.

Texnologiya: Swift, SwiftUI (menyular), RealityKit (ARView, cameraMode .nonAR, kamera icazəsi istəmə), Metal, iOS 18+, yalnız portret. Kamera yuxarıdan, maili baxır. Kənar kitabxana istifadə etmə. API-lərdən əmin deyilsənsə, Apple sənədlərini yoxla.

1. Layihəni XcodeGen ilə yarat. Yoxdursa, quraşdırmazdan əvvəl soruş.
2. Qovluqlar: App, Game, Snow, Render, Audio, UI, Models, Tests.
3. Kutulardan sadə küçə göstər: yol, səki, 3 maşın, 2 ev, kürək.
4. VISUAL_STEP = 0...12 ayarı yarat, debug menyusundan dəyişsin. Hər vizual addım bununla açılıb-bağlanacaq.
5. CLAUDE.md yaz: ideya, texnologiya, build və test əmrləri və bu qaydalar:
   - yalnız istənilən mərhələni et, sonda build və testlər keçsin, commit et;
   - qar məntiqi RealityKit-dən asılı olmasın;
   - oyundakı mətnlər Azərbaycan dilində olsun;
   - vizual addımlarda .claude/skills/gercekci-sahne qaydalarına əməl et: eyni kameradan əvvəl/sonra şəkli çək və müqayisə et, fərq görünmürsə gücləndir, hərəkətdə titrəmə, iç-içə keçmə və havada qalan əşya olub-olmadığını yoxla;
   - hədəf real iPhone-da 60 FPS-dir. Simulyatorun FPS-i ölçü sayılmır, telefonda ölçməyi məndən istə.