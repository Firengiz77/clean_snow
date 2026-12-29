---
name: gercekci-sahne
description: 3B oyun ya da sahneyi kutulardan film görüntüsüne 12 adımda çıkarır. Kullanıcı "gerçekçi yap", "oyunum çok basit duruyor", "film gibi olsun" dediğinde ya da Three.js, Blender, Unity veya Unreal ile sahne yaptırırken kullan.
---

# Gerçekçi sahne: 12 terim

"Gerçekçi yap" tek başına bir şey anlatmaz. Aşağıdaki 12 adımın her biri tek bir şeyi düzeltir.

## Nasıl çalışılır

1. Önce sahnenin şu anki halinin görüntüsünü al ve bak. Hangi adımların eksik olduğunu yaz.
2. Adımları sırayla uygula. Her adımda yalnız o adımın işini yap.
3. Her adımdan sonra aynı kameradan yeni görüntü al, öncekiyle yan yana karşılaştır. Fark gözle seçilmiyorsa ayarı güçlendir, seçilmeden sonraki adıma geçme.
4. Her adımı tek bir ayarla açılıp kapanır yap (ör. `BASAMAK = 0..12`). Önce/sonra göstermek ve hatayı bulmak kolaylaşır.
5. Oyunsa her adımdan sonra kare hızını ölç. 60'ın altına düşerse o adımı hafiflet.
6. Bittiğini söylemeden önce sahneyi hareket halinde kontrol et: titreme, iç içe geçme, havada duran nesne var mı?

## 12 komut

Köşeli parantezleri kendi sahnene göre doldur, sırayla gönder.

**1. Displacement** (yüzey gerçekten kabarır)
> [Su / zemin / dağ] şu an dümdüz. Displacement ekle: yüzeyin köşelerini gerçekten oynat, büyük ve küçük dalgaları üst üste bindir. Yakında ağ sık, uzakta seyrek olsun.

**2. Blender** (kutular modele döner)
> [Karakter / araç] hâlâ kutulardan oluşuyor. Gerçek oranlarıyla baştan modelle: ana gövde, sonra ikinci derece parçalar, sonra küçük ayrıntılar. Bilgisayarımda Blender varsa Python ile orada yap, GLB olarak al. Farklı açılardan görüntü alıp silüeti kontrol et.

**3. Instancing** (sahne dolar)
> Sahne boş duruyor. [Kaya / bayrak / tekne / ağaç] için 3-5 farklı kalıp yap, instancing ile çok sayıda kopyala. Boyut, dönüş ve aralıkları rastgele değiştir. Ön, orta ve arka planda ayrı ayrı bir şeyler olsun, yolun önünü kapatma.

**4. Normal Map** (küçük pürüzler)
> Yüzeyler plastik gibi pürüzsüz. Her malzemeye kendi dokusuna uygun normal map ekle: [pul, kumaş dokusu, kaya çatlağı, su kırışığı]. İki ölçek kullan, biri iri biri ince.

**5. PBR** (malzeme neyden yapıldığını belli eder)
> Malzemeleri PBR'a çevir. Her biri için renk, roughness ve metalness değerini gerçek karşılığına göre ayrı seç. Islak yer parlak, kumaş mat olsun. Rengi ve roughness'ı lekeyle boz, hiçbir yüzey tek renk kalmasın.

**6. Shadow Map** (gölgeler)
> Güneşten gelen gölgeleri aç. Gölge ana nesnenin çevresinde keskin olsun, titremesin. Nesneler yere ve suya basıyor görünsün, havada duran kalmasın.

**7. Ambient Occlusion** (köşelere derinlik)
> Girintiler ve temas yerleri fazla aydınlık. Ambient occlusion ekle: pulların arası, kayaların dibi, eşyaların birleştiği yerler hafifçe koyulaşsın. Açık yüzeyler kirli görünmesin.

**8. HDRI** (ışık gökyüzünden gelir)
> Düz renk gökyüzünü kaldır, [gün batımı / bulutlu / gece] HDRI gökyüzü koy. Sahneyi o gökyüzüyle aydınlat, suda ve metalde yansısın. Güneş ışığının yönü ve rengi gökyüzündeki güneşle aynı olsun.

**9. Atmospheric Scattering** (uzaklar pusa girer)
> Uzak dağlar yakın nesneler kadar net. Uzaklıkla artan pus ekle. Pusun rengi gökyüzünden gelsin, güneşe bakan tarafta daha sıcak olsun. Yakındaki nesnelere dokunma.

**10. Particle System** (hava ve su canlanır)
> Hareket var ama iz bırakmıyor. Parçacık sistemi ekle: [su sıçraması, köpük, sis, toz, kıvılcım]. Parçacık yalnız temas olan yerden çıksın, hıza göre çoğalsın, yumuşakça kaybolsun.

**11. Bloom** (ışık taşar)
> Güneş, fener ve parlak yansımalara bloom ekle. Yalnız gerçekten parlak yerler taşsın. Eşiği yüksek tut, görüntünün tamamı sisli olmasın.

**12. Color Grading** (film rengi)
> Son olarak renk ayarı yap: gölgeler hafif [mavi-yeşil], ışıklar hafif [turuncu], kontrast biraz yüksek. Kenarları çok az karart, ince gren ekle. Ten ve ana nesnenin rengi bozulmasın. Önce ve sonrayı yan yana göster.

## Sık yapılan hatalar

- Hepsini tek mesajda istemek. Bir şey bozulunca hangisi bozdu anlaşılmaz.
- 11 ve 12'ye erken geçmek. Bloom ve renk, kötü modeli kurtarmaz.
- Boş sahneye efekt eklemek. Önce 3. adım, sonra gerisi.
- Görüntüye bakmadan "tamam" demek. Claude'dan her adımda ekran görüntüsü alıp kontrol etmesini iste.