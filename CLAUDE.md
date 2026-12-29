# Səhərə qədər

iPhone üçün 3D oyun. Oyunçu gecə 04:00-dan 07:00-a qədər küçənin qarını barmaqla kürüyür.
Əsas qayda: qar yox olmur, kürəyin qabağında yığılır və harasa tökülməlidir. Məqsəd ASMR kimi ləzzətli kürümədir.

## Texnologiya

- Swift 6, SwiftUI (menyular), RealityKit (`ARView`, `cameraMode: .nonAR`, kamera icazəsi istənmir), Metal
- iOS 18+, yalnız iPhone, yalnız portret. Kamera əsasən oyunçunun gözündəndir (əllər və kürək görünür), ayarlardan yuxarıdan baxışa keçir
- Kənar kitabxana yoxdur. API-dən əmin deyilsənsə, Apple sənədlərini yoxla.
- `.xcodeproj` git-də saxlanmır, `project.yml`-dən yaradılır.

## Əmrlər

```sh
xcodegen generate     # fayl əlavə ediləndə/silinəndə də lazımdır
xcodebuild build -project SehereQeder.xcodeproj -scheme SehereQeder -destination 'platform=iOS Simulator,name=iPhone 17' -derivedDataPath build
xcodebuild test  -project SehereQeder.xcodeproj -scheme SehereQeder -destination 'platform=iOS Simulator,name=iPhone 17' -derivedDataPath build
```

Yalnız məntiq testləri: `-only-testing:SehereQederTests`.

3D modellər `Resources/Models3D/*.usdz` Blender skriptlərindən yaranır, əl ilə dəyişmə:

```sh
blender -b -P tools/blender/step2.py -- <şəkil qovluğu>   # maşın, ev, kürək, əllər, lampa
blender -b -P tools/blender/step3.py -- <şəkil qovluğu>   # ağac, kol, hasar, qab, skamya, buz
blender -b -P tools/blender/step4.py                      # Resources/Textures: normal map və ləkə teksturaları
blender -b -P tools/blender/step8.py                      # Resources/Textures/sky_*: gecə və səhər HDRI-si (hesablanır, yüklənmir)
```

`step2.py` və `step3.py` hər modelin AO-sunu da bişirir (`Resources/Textures/ao_<model>.png`, ikinci UV), ona görə bir neçə dəqiqə çəkir.

Yer şeyderi `Render/Ground.metal`-da, modellərinki (addım 7-dən) `Render/Model.metal`-da, göy `Render/Sky.metal`-da, ortaq duman `Render/Air.h`-dadır. Hissəciklərin məntiqi `Snow/SnowSpray.swift`, görüntüsü `Render/ParticleCloud.swift` və `Render/Particles.metal`-dadır. Build üçün bir dəfə `xcodebuild -downloadComponent MetalToolchain` lazımdır.
Kadrın üstündən keçən effektlər (bloom, rəng ayarı) `Render/PostEffects.swift` və `Render/Post.metal`-dadır.
Material Blender-dəki adı ilə tanınır (`Render/SurfaceLibrary.swift`), naxışın ölçüsü `kit.py`-dəki `TILE`-dadır.

Əvvəl/sonra şəkli üçün eyni kamera (DEBUG): `xcrun simctl launch "iPhone 17" com.sehereqeder.game -demo push -VISUAL_STEP 3` (`push`, `turn`, `car`, `back`, `ice`, `roof`, `find`, `walk`).
Hərəkətin ortasını eyni kadrda dayandırmaq üçün `-freeze 80` əlavə et.
Göyün keçidini dondurmaq üçün `-dawn 0.5`, istənilən yerdən baxmaq üçün `-look x,y,z,dx,dy,dz` əlavə et.

Tələlər: `.lit` `CustomMaterial`-da `clearcoat` yuvasının teksturası ağ oxunur, `custom` və ya `specular` yuvasını işlət. Göyün işığını yalnız `ImageBasedLightReceiverComponent` alan modellər görür, yeni əşya `NightSky.light`-dan keçməlidir. `renderCallbacks` aktiv kamera yaranmamış yazılsa, RealityKit çökür (`GameView.connectPost`).

## Qovluqlar

- `App` giriş nöqtəsi, `Models` ayarlar və sadə tiplər, `UI` SwiftUI ekranları
- `Snow` qar şəbəkəsi və kürək (saf məntiq), `Game` küçə planı və oyun qaydaları (saf məntiq)
- `Render` RealityKit səhnəsi, `Audio` səs sintezi və titrəyiş
- `Tests` məntiq testləri, `UITests` toxunuşla oyun testi, `steps` mərhələlərin tapşırıqları

`VISUAL_STEP = 0...12` ayarı (`AppSettings.visualStep`) debug menyusundan dəyişir. Hər vizual addım bununla açılıb-bağlanır.

## Qaydalar

- Yalnız istənilən mərhələni et, sonda build və testlər keçsin, commit et.
- Qar məntiqi RealityKit-dən asılı olmasın.
- Oyundakı mətnlər Azərbaycan dilində olsun.
- Vizual addımlarda `.claude/skills/gercekci-sahne` qaydalarına əməl et: eyni kameradan əvvəl/sonra şəkli çək və müqayisə et, fərq görünmürsə gücləndir, hərəkətdə titrəmə, iç-içə keçmə və havada qalan əşya olub-olmadığını yoxla.
- Hədəf real iPhone-da 60 FPS-dir. Simulyatorun FPS-i ölçü sayılmır, telefonda ölçməyi istifadəçidən istə.
