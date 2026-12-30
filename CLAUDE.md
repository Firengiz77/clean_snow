# Clean Snow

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
blender -b -P tools/blender/gear.py -- <şəkil qovluğu>    # mağazadakı alətlər, qarüfürənin borusu və əlləri, itmiş əşyalar
blender -b -P tools/blender/maps.py                      # xəritələrin öz modelləri: çörəkxana, məktəb, səbət, sürüşkən, qar adam
blender -b -P tools/blender/town.py                      # gecə 4-10 xəritələrinin binaları və əşyaları; `-- - peaks,well` yalnız seçilənləri yaradır
blender -b -P tools/blender/menu.py                      # ana menyunun əşyaları: başlıq lövhəsi, küçə lövhəsi, qaraj, qutu, poçt qutusu
blender -b -P tools/blender/step8.py                      # Resources/Textures/sky_*: gecə və səhər HDRI-si (hesablanır, yüklənmir)
blender -b -P tools/blender/icon.py                       # Resources/Assets.xcassets: ikon və açılış ekranı
```

`step2.py`, `step3.py` və `gear.py` hər modelin AO-sunu da bişirir (`Resources/Textures/ao_<model>.png`, ikinci UV), ona görə bir neçə dəqiqə çəkir.

Yer şeyderi `Render/Ground.metal`-da, modellərinki (addım 7-dən) `Render/Model.metal`-da, göy `Render/Sky.metal`-da, ortaq duman `Render/Air.h`-dadır. Hissəciklərin məntiqi `Snow/SnowSpray.swift`, görüntüsü `Render/ParticleCloud.swift` və `Render/Particles.metal`-dadır. Build üçün bir dəfə `xcodebuild -downloadComponent MetalToolchain` lazımdır.
Kadrın üstündən keçən effektlər (bloom, rəng ayarı) `Render/PostEffects.swift` və `Render/Post.metal`-dadır.
Material Blender-dəki adı ilə tanınır (`Render/SurfaceLibrary.swift`), naxışın ölçüsü `kit.py`-dəki `TILE`-dadır.

Əvvəl/sonra şəkli üçün eyni kamera (DEBUG): `xcrun simctl launch "iPhone 17" com.sehereqeder.game -demo push -VISUAL_STEP 3` (`push`, `wall`, `again`, `turn`, `car`, `back`, `ice`, `roof`, `find`, `walk`).
Hərəkətin ortasını eyni kadrda dayandırmaq üçün `-freeze 80` əlavə et.
Göyün keçidini dondurmaq üçün `-dawn 0.5`, istənilən yerdən baxmaq üçün `-look x,y,z,dx,dy,dz` əlavə et.

Şəkil üçün gecə və alət: `-demo push -night 9 -tool blower`. İrəliləyişə toxunmadan sınamaq üçün `-progress new` və ya `-progress full`.

## Gecələr

- Gecələr `Resources/nights.json`-dadır (`Game/NightPlan.swift`). Xəritələr `Resources/maps.json`-dadır (`Game/StreetMap.swift`), hər gecənin öz xəritəsi var. Yeni xəritəni `MapTests` yoxlayır: qar ayrılmış yerlərə sığır, tiyə hər xanaya çatır.
- Xəritənin çətinliyi JSON sahələridir: `cobble` + `stuck` (qar daşlara yapışır), `rinks` [x, z, rx, rz] (kürək buzda sürüşür), `slope` + `pull` (qar aşağı sürüşür), `shelters` (talvar altında qar azdır). `covers` yuxarıdan baxışda gizlənən damlardır, `scenery` xəritədən kənardakı binalar, `wooded` meşədir.
- Fənərlərin yeri və rəngi hava teksturasının ikinci sətrindədir (`NightSky.lampPixels`, `Air.h`), ən çoxu dörd fənər.
- İtmiş əşyalar yalnız `Reach`-in tapdığı yerdə gizlənir.
- Bütün küçələrin ölçüsü 12 x 24 m qalmalıdır, `Air.h` və `Ground.metal` ona bağlıdır.
- Alətin bütün fərqi `Tool.config`-dədir (`hardBite`, `iceBite`, `bladeWidth`, `throwReach`), səsi `ShovelFeel`-dədir.
- Alət gecənin ortasında `GameSession.change(to:)` ilə dəyişir, qar şəbəkəsi eyni qalır (`SnowWorld.swapTool`). Siyahı açıq olanda vaxt `pace` qədər yavaşlayır. Hər alət öz işində birinci olmalıdır: `everyToolWinsAtItsOwnJob`.
- HUD-dakı alət düyməsinin toxunuşunu SwiftUI yox, `StreetARView` tutur (`toolButton`, `tap`): üstündən başlayan sürüşdürmə kürüməyə keçməlidir.
- `SnowGrid.bonded` qarın yerə bərkimiş hissəsidir: özü sürüşmür, yalnız alət qoparır. Yağan qar `fallen`-də sayılır, qarüfürənin atdığı `SnowWorld.airborne`-dadır.
- İrəliləyiş `Game/Progress.swift`-dədir, `Application Support/progress.json`-a yazılır. Yeni sahə `decodeIfPresent` ilə oxunmalıdır.
- Gecəni və ya hədləri dəyişəndə `CampaignTests` adi kürəklə hər gecənin keçildiyini botla yoxlayır.

Tələlər: `.lit` `CustomMaterial`-da `clearcoat` yuvasının teksturası ağ oxunur, `custom` və ya `specular` yuvasını işlət. Göyün işığını yalnız `ImageBasedLightReceiverComponent` alan modellər görür, yeni əşya `NightSky.light`-dan keçməlidir. Dik qar üzündə tekstura yalnız yuxarıdan düşsə, zolaq kimi dartılır: `Ground.metal`-dakı `sideways` (triplanar) onu yandan salır. `renderCallbacks` aktiv kamera yaranmamış yazılsa, RealityKit çökür (`GameView.connectPost`).

## Ana menyu

- Menyu 3D səhnədir: yerlər və kamera `Game/MenuStage.swift`-də (saf məntiq), görüntü `Render/MenuScene.swift`-də, görünməz düymələr `UI/MainMenuView.swift`-də. Əşya yerini dəyişəndə toxunma sahəsi də oradan hesablanır.
- Bölmələr (`Game/MenuSection.swift`): kamera qaraja, qutuya, poçt qutusuna və ya gecələrin şəhərciyinə gedir, panel `UI/Boards.swift`-dəki lövhədir. Standart siyahı və ağ vərəq işlətmə. Alət və əşyaların hərəkəti, şəhərcik `Render/MenuExhibits.swift`-dədir. Şəkil üçün `-section tools|collection|settings|nights`.
- Yeni düymə `ChimeButton` olmalıdır, səs ondan gəlir.
- Gecədən əvvəl `GameSession.Phase.intro` xəritəni göstərir. Şəkil üçün: `-intro 0.35 -night 2`.

## Səs, qrafika səviyyəsi, buraxılış

- Menyunun musiqisi `Audio/MenuTune.swift`-də notlardan hesablanır (fayl yoxdur), `SoundEngine.playMusic` onu oyuna girəndə yumşaq söndürür. Musiqi və effektlər ayrı ayardır (`music`, `sound`).
- Qarın səsi davamlı küy olmamalıdır (şırıltı kimi eşidilir). `SnowSynth` onu dalğa ilə (`press`) gələn qısa dənələrdən (`crush`) qurur, stereodur. `SoundTests` 3 kHz-dən yuxarı payı yoxlayır.
- `GraphicsQuality` yüngülləşdirməni, `QualityGovernor` avtomatik enməni idarə edir. Yeni ağır effekt aşağı səviyyədə yüngülləşməlidir. Sınamaq üçün `-quality low|medium|high|automatic`.
- Ölçü: Sazlama → "Ölçü ekranda" və ya `-meter YES` (Release-də də işləyir). `-clean YES` mağaza şəkli üçün sazlama düyməsini gizlədir.
- "Hərəkəti azalt" açıqdırsa kamera uçmur, gren donur, çovğun sakitləşir. Yeni hərəkət də buna baxmalıdır.
- Mağaza mətnləri, şəkillər və buraxılış addımları `store/`-dadır. Yeni məlumat toplanarsa və ya şəbəkə işlənərsə, `PrivacyInfo.xcprivacy` və `store/privacy.md` dəyişməlidir.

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
