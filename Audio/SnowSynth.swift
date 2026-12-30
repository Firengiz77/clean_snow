import Foundation

/// Səsi nümunə-nümunə kodla yaradır. AVFoundation-dan asılı deyil, ona görə test olunur.
/// Yalnız səs axınından çağırılır: yaddaş ayırmır, kilid işlətmir.
///
/// Qarın səsi davamlı küy deyil (küy şırıltı kimi eşidilir): bir-birinin ardınca əzilən dənələrdən qurulur.
/// Qar tiyənin qabağında yığılır, dözmür və xırtlayır, ona görə dənələr ritmli dalğalarla (`press`) gəlir.
/// Hər dənə stereo səhnədə öz yerindədir, qulaqcıqda səs lap yaxından gəlir.
struct SnowSynth {
    /// İkinci dərəcəli rezonans süzgəci (state variable, zolaq çıxışı).
    private struct Band {
        var low: Float = 0, band: Float = 0
        mutating func next(_ x: Float, f: Float, q: Float) -> Float {
            low += f * band
            let high = x - low - q * band
            band += f * high
            return band
        }
    }

    /// Əzilən bir qar dənəsi və ya buz çatı: öz tonu və yeri olan qısa, yumşaq başlayan küy.
    private struct Grain {
        var env: Float = 0, rise: Float = 0
        var decay: Float = 0, riseDecay: Float = 0
        var f: Float = 0.1, q: Float = 1
        var left: Float = 0, right: Float = 0
        var filter = Band()
    }

    private let rate: Float
    private var seed: UInt32
    private var feel = ShovelFeel()
    private var gain: Float = 0
    private var masterGain: Float = 0

    private var grains = [Grain](repeating: Grain(), count: 20)
    private var nextGrain = 0
    /// Qarın sıxılıb qırılması: hər dalğa bir "xırt"dır.
    private var press: Float = 0, pressHit: Float = 0, pressLeft = 0
    private var bedLeft = Band(), bedRight = Band(), deep = Band(), thump = Band(), wind = Band(), gust = Band()
    private var breakOff: Float = 0
    /// Kürəyin səsindən iti tezlikləri götürən iki pilləli süzgəc.
    private var soft: (Float, Float, Float, Float) = (0, 0, 0, 0)
    private var windLevel: Float = 0.5, windGoal: Float = 0.5, windTone: Float = 0.04, windToneGoal: Float = 0.04, windLeft = 0

    private var fallen: Float = 0, fallBand = Band(), fallSoft = Band()
    private var dropped: Float = 0, dropBand = Band()

    private var strikeLeft = 0, strikeRing: Float = 0, strikeLow: Float = 0, strikePhase: (Float, Float) = (0, 0), strikeTone: Float = 1
    private var motor: Float = 0, motorPhase: Float = 0, motorSpeed: Float = 0, motorWobble: Float = 0, blow = Band()
    private var storm: Float = 0, howl = Band()
    private var tapped = 0, tapEnv: Float = 0, tapGap = 0, tapBand = Band(), bellEnv: Float = 0, bellPhase: Float = 0

    /// Maşından düşən qarın boğuq səsi.
    mutating func thud() { fallen = 1 }

    /// Kürək qalxanda yığının yumşaq çökməsi. `amount` yükdür, 0...1.
    mutating func settle(_ amount: Float) { dropped = max(dropped, min(max(amount, 0), 1)) }

    /// Düymə: qarın qısa xırtıltısı, ardınca balaca zəng.
    mutating func tap() { (tapped, tapGap, bellEnv, bellPhase) = (4, 0, 1, 0) }

    init(sampleRate: Double, seed: UInt32 = 0x1234_5678) {
        rate = Float(sampleRate)
        self.seed = seed | 1
    }

    /// 0..<1
    private mutating func random() -> Float {
        seed ^= seed << 13
        seed ^= seed >> 17
        seed ^= seed << 5
        return Float(seed >> 8) / Float(1 << 24)
    }

    private func tone(_ hz: Float) -> Float { 2 * sin(.pi * min(hz, rate / 6.5) / rate) }

    /// `length` dənənin sönmə vaxtıdır, saniyə. `level` çıxışdakı gücü süzgəcin enindən asılı olmur.
    private mutating func crush(_ hz: Float, q: Float, length: Float, level: Float) {
        let f = tone(hz), pan = 0.5 + (random() - 0.5) * 0.8
        var g = Grain()
        g.env = 1
        g.rise = 1
        g.decay = exp(-1 / (rate * length))
        // Yumşaq başlanğıc: şıqqıltı yox, xırtıltı.
        g.riseDecay = exp(-1 / (rate * min(length * 0.25, 0.0015)))
        g.f = f
        g.q = q
        let power = level * (q / f).squareRoot()
        g.left = power * (1 - pan).squareRoot()
        g.right = power * pan.squareRoot()
        grains[nextGrain] = g
        nextGrain = (nextGrain + 1) % grains.count
    }

    /// Stereo səs. İki bufer eyni uzunluqdadır.
    mutating func render(left outLeft: UnsafeMutableBufferPointer<Float>, right outRight: UnsafeMutableBufferPointer<Float>, feel goal: ShovelFeel, isOn: Bool) {
        // Parametrlər sıçramır: hərəkət tez güclənir, dayananda yumşaq sönür.
        let glide = 1 - exp(-1 / (0.05 * rate))
        let attack = 1 - exp(-1 / (0.03 * rate)), release = 1 - exp(-1 / (0.16 * rate))
        let masterRate = 1 - exp(-1 / (0.08 * rate))
        let goalGain = goal.intensity

        // Yük artdıqca ton qalınlaşır, sürət artdıqca bir az nazikləşir.
        let pitch = (0.85 + 0.3 * goal.speed) * (1 - 0.35 * goal.load) * goal.pitch
        let bedF = tone(430 * pitch), deepF = tone(150 * pitch), thumpF = tone(120)
        let fallF = tone(95), fallSoftF = tone(420), dropF = tone(210)
        // Saniyədə neçə xırtıltı dalğası, dalğanın içində neçə dənə: hamısı sürətlə artır, vaxtı təsadüfidir.
        let pressGap = rate / (2.6 + 5.4 * goal.speed)
        let pressRise = 1 - exp(-1 / (0.007 * rate)), pressFade = exp(-1 / ((0.085 - 0.035 * goal.speed) * rate))
        let freshChance = (24 + 130 * goal.speed) / rate
        let hardChance = (12 + 60 * goal.speed) / rate
        let iceChance = (3 + 14 * goal.speed) / rate
        let smooth = 1 - exp(-2 * Float.pi * 6200 * goal.pitch.squareRoot() / rate)

        let tapF = tone(1050), tapFade = exp(-1 / (0.011 * rate)), bellFade = exp(-1 / (0.22 * rate))
        let strikeFade = exp(-1 / (0.045 * rate)), lowFade = exp(-1 / (0.03 * rate)), blowF = tone(900), turn = 2 * Float.pi / rate

        for i in outLeft.indices {
            feel.fresh += (goal.fresh - feel.fresh) * glide
            feel.hard += (goal.hard - feel.hard) * glide
            feel.ice += (goal.ice - feel.ice) * glide
            gain += (goalGain - gain) * (goalGain > gain ? attack : release)
            masterGain += ((isOn ? 1 : 0) - masterGain) * masterRate

            let noise = random() * 2 - 1, other = random() * 2 - 1

            // Qar sıxılır və xırtlayır: aralıqlar və güc hər dəfə fərqlidir.
            if pressLeft <= 0 {
                pressHit = 0.55 + 0.45 * random()
                pressLeft = Int(pressGap * (0.6 + 0.8 * random()))
            }
            pressLeft -= 1
            pressHit *= pressFade
            press += (pressHit - press) * pressRise

            // Dənələr dalğanın üstündə sıxlaşır, arada seyrəlir.
            if gain > 0.004 {
                let crowd = 0.12 + 1.6 * press
                if random() < freshChance * crowd * feel.fresh {
                    let r = random(), size = random()
                    crush(380 * pitch * exp2(2.5 * r), q: 0.75, length: 0.004 + 0.010 * size, level: (0.17 + 0.80 * size * size) * feel.fresh)
                }
                if feel.hard > 0.02, random() < hardChance * crowd {
                    let r = random(), size = random()
                    crush(560 * goal.pitch * exp2(2.1 * r), q: 0.5, length: 0.005 + 0.016 * size, level: (0.38 + 1.1 * size * size) * feel.hard)
                }
                if feel.ice > 0.02, random() < iceChance {
                    let r = random(), size = random()
                    // Buz: şüşə kimi qısa, amma qulağı deşməyən çat, bəzən alçaq səslə qopma.
                    crush(1100 * exp2(1.3 * r), q: 0.13, length: 0.004 + 0.009 * size, level: (0.7 + 1.2 * size) * feel.ice)
                    if random() < 0.25 { breakOff = 0.5 + 0.5 * size }
                }
            }
            var left: Float = 0, right: Float = 0
            for k in grains.indices where grains[k].env > 0.0008 {
                let x = grains[k].filter.next(noise * (grains[k].env - grains[k].rise), f: grains[k].f, q: grains[k].q)
                grains[k].env *= grains[k].decay
                grains[k].rise *= grains[k].riseDecay
                left += x * grains[k].left
                right += x * grains[k].right
            }

            // Dənələrin altında yumşaq, qalın itələmə. Eni üçün hər qulaqda öz küyü var.
            breakOff *= 0.9992
            let swell = (0.22 + 0.95 * press) * (0.35 * feel.ice + 0.7 * feel.hard + feel.fresh)
            let low = deep.next(noise, f: deepF, q: 0.8) * 0.75 * swell + thump.next(noise * breakOff, f: thumpF, q: 0.3) * 1.5 * feel.ice
            left = (left + bedLeft.next(noise, f: bedF, q: 1.1) * 0.55 * swell + low) * gain
            right = (right + bedRight.next(other, f: bedF, q: 1.1) * 0.55 * swell + low) * gain
            soft.0 += (left - soft.0) * smooth
            soft.1 += (soft.0 - soft.1) * smooth
            soft.2 += (right - soft.2) * smooth
            soft.3 += (soft.2 - soft.3) * smooth

            // Sakit gecə küləyi.
            if windLeft <= 0 {
                windGoal = 0.25 + 0.75 * random()
                windToneGoal = tone(170 + 330 * random())
                windLeft = Int(rate * (1.5 + 4 * random()))
            }
            windLeft -= 1
            windLevel += (windGoal - windLevel) * 0.00002
            windTone += (windToneGoal - windTone) * 0.00002
            let air = wind.next(noise, f: windTone, q: 0.35) + gust.next(noise, f: windTone * 2.1, q: 0.5) * 0.25

            fallen *= 0.99985
            dropped *= 0.99991
            let drop = (fallBand.next(noise, f: fallF, q: 0.4) * 2.2 + fallSoft.next(other, f: fallSoftF, q: 1.2) * 0.4) * fallen * fallen
                + dropBand.next(noise, f: dropF, q: 0.9) * 0.9 * dropped * dropped

            // Buz qıran: bərabər ritmə yaxın metal zərbə, hərəsinin tonu bir az fərqli.
            var chop: Float = 0
            if goal.strike > 0 || strikeRing > 0.001 {
                if strikeLeft <= 0, goal.strike > 0 {
                    strikeRing = goal.strike * (0.7 + 0.3 * random())
                    strikeLow = strikeRing
                    strikeTone = 0.94 + 0.12 * random()
                    strikeLeft = Int(rate * (0.30 - 0.14 * goal.speed) * (0.85 + 0.3 * random()))
                }
                strikeLeft -= 1
                strikeRing *= strikeFade
                strikeLow *= lowFade
                strikePhase.0 = (strikePhase.0 + turn * 2350 * strikeTone).truncatingRemainder(dividingBy: 2 * .pi)
                strikePhase.1 = (strikePhase.1 + turn * 3710 * strikeTone).truncatingRemainder(dividingBy: 2 * .pi)
                chop = (sin(strikePhase.0) * 0.30 + sin(strikePhase.1) * 0.17) * strikeRing + noise * strikeLow * strikeLow * 0.7
            }

            // Mühərrik: dövrə yüklə dəyişir, partlayışlar bir az qeyri-bərabərdir.
            motor += (goal.motor - motor) * attack * 0.25
            var engine: Float = 0
            if motor > 0.002 {
                motorSpeed += ((34 + 26 * min(motor * 1.6, 1)) - motorSpeed) * attack * 0.1
                motorWobble += (noise - motorWobble) * 0.002
                motorPhase = (motorPhase + turn * motorSpeed * (1 + motorWobble * 0.6)).truncatingRemainder(dividingBy: 4 * .pi)
                let p = motorPhase
                engine = (sin(p) * 0.5 + sin(p * 2 + 0.6) * 0.42 + sin(p * 3 + 1.1) * 0.26 + sin(p * 0.5) * 0.3) * (0.25 + 0.35 * motor)
                    + blow.next(noise, f: blowF, q: 1.0) * max(motor - 0.45, 0) * 0.75
            }

            var click: Float = 0
            if tapped > 0 || tapEnv > 0.001 || bellEnv > 0.001 {
                if tapped > 0, tapGap <= 0 {
                    tapEnv = 0.5 + 0.5 * random()
                    tapGap = Int(rate * (0.012 + 0.014 * random()))
                    tapped -= 1
                }
                tapGap -= 1
                tapEnv *= tapFade
                bellEnv *= bellFade
                bellPhase = (bellPhase + turn * 1568).truncatingRemainder(dividingBy: 200 * .pi)
                // Zəng qardan sonra açılır.
                let ring = (sin(bellPhase) + 0.35 * sin(bellPhase * 2.76)) * bellEnv * (1 - bellEnv * bellEnv)
                click = tapBand.next(noise * tapEnv, f: tapF, q: 0.7) * 0.5 + ring * 0.11
            }

            storm += (goal.storm - storm) * masterRate * 0.2
            let gale = storm > 0.001 ? howl.next(noise, f: windTone * 1.6, q: 0.22) * windLevel * 0.16 * storm : 0

            let common = drop + chop + click + engine * 0.42 + air * windLevel * (0.055 + 0.06 * storm) + gale
            let l = (soft.1 * 0.9 + common) * masterGain, r = (soft.3 * 0.9 + common) * masterGain
            outLeft[i] = l / (1 + abs(l))  // yumşaq məhdudlaşdırma
            outRight[i] = r / (1 + abs(r))
        }
    }
}
