# Buraxılış üçün sənin addımların

Heç nə göndərilməyib. Sıra ilə get.

## 1. Telefonda ölç (vacib)

Simulyatorun FPS-i ölçü deyil, qızma və batareya isə orada ümumiyyətlə yoxdur.

1. Telefonu qoş, Xcode-da oyunu adi qaydada (Debug) işə sal. Oyunda böcək düyməsi → "Ölçü ekranda" → aç.
2. Xcode: Product → Scheme → Edit Scheme → Run → Build Configuration → **Release**. Yenidən işə sal. Ölçü açıq qalır, böcək düyməsi yox olur.
3. Kabeli çıxar (kabel batareyanı doldurur), tətbiqi telefondan aç və 15 dəqiqə oyna. 9-cu gecə (çovğun) ən ağırıdır.
4. Ekrandakı sətri yaz: FPS, ən yavaş 1%, MB, qızma, Q (2 yüksək, 1 orta, 0 aşağı). Batareyanı əvvəl və sonra qeyd et.
5. Hədəf: 60 FPS, ən yavaş 1% 45-dən yuxarı, qızma "isti"yə çatmır, batareya 15 dəqiqədə 5%-dən az düşür.
6. Köhnə telefon tapsan (iPhone XR, 11, SE 2), orada da yoxla: avtomatik səviyyə orada hələ sınanmayıb.
7. Sonda ölçünü söndür: Debug build-də böcək → "Ölçü ekranda". Scheme-i Debug-a qaytar.

## 2. Əllə yoxla

- Səsi qulaqcıqla və telefonun öz dinamiki ilə dinlə
- Ayarlar → Əlçatanlıq → VoiceOver ilə menyunu gəz
- Ayarlar → Əlçatanlıq → Hərəkət → Hərəkəti azalt ilə bir gecə oyna
- Oyunun ortasında zəng gəlsin: səs və oyun qayıdırmı

## 3. Apple hesabı

- Apple Developer Program üzvlüyü (ödənişlidir, illik)
- App Store Connect → Agreements: müqaviləni qəbul et. Oyun pullu olacaqsa, bank və vergi məlumatı da
- Avropa İttifaqında satış üçün DSA "trader" statusunu bildir

## 4. Səhifələr

- `privacy.md`-də `[TARİX]` və `[E-POÇT]` yerlərini doldur və internetdə yerləşdir: məxfilik linki məcburidir
- Dəstək səhifəsi və ya əlaqə linki də məcburidir

## 5. App Store Connect

- Yeni tətbiq: bundle ID `com.sehereqeder.game`, SKU istədiyin mətn, əsas dil **English (U.K.)** və ya **English (U.S.)**. Adın boş olub-olmadığı burada bilinir
- Azərbaycan dili siyahıda yoxdur. `en.md` və `tr.md` mətnlərini yapışdır, `az.md` sayt və sosial şəbəkə üçündür
- Kateqoriya: Games → Simulation, ikinci Casual
- App Privacy: **Data Not Collected**
- Yaş sorğusu: zorakılıq, qumar, reklam, söhbət yoxdur. Sualları özün cavabla
- Şəkillər: `screens/` (1320 x 2868, 6,9 düym). Kiçik ölçülərə App Store özü kiçildir
- Qiymət və ölkələr

## 6. Yüklə və göndər

1. Xcode → Any iOS Device → Product → Archive → Distribute App → App Store Connect
2. TestFlight-da özün və bir neçə nəfər oynasın
3. Review Notes: "The game is in Azerbaijani. No account needed. Drag up to push snow, sideways to turn, down to step back."
4. Submit for Review

Hər yeni yükləmədə `project.yml`-də `CURRENT_PROJECT_VERSION` bir vahid artmalıdır, sonra `xcodegen generate`.
