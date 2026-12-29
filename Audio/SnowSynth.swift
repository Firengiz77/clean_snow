import Foundation

/// Səsi nümunə-nümunə kodla yaradır. AVFoundation-dan asılı deyil, ona görə test olunur.
/// Yalnız səs axınından çağırılır: yaddaş ayırmır, kilid işlətmir.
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

    private let rate: Float
    private var seed: UInt32
    private var feel = ShovelFeel()
    private var gain: Float = 0
    private var masterGain: Float = 0

    private var hiss = Band(), body = Band(), crunch = Band(), iceA = Band(), iceB = Band(), thump = Band(), wind = Band(), gust = Band()
    private var flutter: Float = 1, flutterGoal: Float = 1, flutterLeft = 0
    private var grain: Float = 0, grainDecay: Float = 0.99, grainTone: Float = 0.1
    private var crack: Float = 0, crackDecay: Float = 0.99, crackTone: Float = 0.5
    private var breakOff: Float = 0
    private var windLevel: Float = 0.5, windGoal: Float = 0.5, windTone: Float = 0.04, windToneGoal: Float = 0.04, windLeft = 0

    private var fallen: Float = 0, fallBand = Band(), fallHiss = Band()

    private var strikeLeft = 0, strikeRing: Float = 0, strikeLow: Float = 0, strikePhase: (Float, Float) = (0, 0), strikeTone: Float = 1
    private var motor: Float = 0, motorPhase: Float = 0, motorSpeed: Float = 0, motorWobble: Float = 0, blow = Band()
    private var storm: Float = 0, howl = Band()

    /// Maşından düşən qarın boğuq səsi.
    mutating func thud() { fallen = 1 }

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

    mutating func render(into out: UnsafeMutableBufferPointer<Float>, feel goal: ShovelFeel, isOn: Bool) {
        // Parametrlər sıçramır: hərəkət tez güclənir, dayananda yumşaq sönür.
        let glide = 1 - exp(-1 / (0.05 * rate))
        let attack = 1 - exp(-1 / (0.03 * rate)), release = 1 - exp(-1 / (0.16 * rate))
        let masterRate = 1 - exp(-1 / (0.08 * rate))
        let goalGain = goal.intensity

        // Yük artdıqca ton qalınlaşır, sürət artdıqca nazikləşir.
        let pitch = (0.75 + 0.6 * goal.speed) * (1 - 0.35 * goal.load) * goal.pitch
        let hissF = tone(3400 * pitch), bodyF = tone(900 * pitch)
        let iceF1 = tone(3100), iceF2 = tone(4700), fallF = tone(110), fallHissF = tone(1400), thumpF = tone(130)
        // Saniyədə neçə dənə / çat: sürətlə artır, vaxtı təsadüfidir.
        let grainChance = (12 + 60 * goal.speed) / rate
        let crackChance = (3 + 16 * goal.speed) / rate

        let strikeFade = exp(-1 / (0.045 * rate)), lowFade = exp(-1 / (0.03 * rate)), blowF = tone(1900), turn = 2 * Float.pi / rate

        for i in out.indices {
            feel.fresh += (goal.fresh - feel.fresh) * glide
            feel.hard += (goal.hard - feel.hard) * glide
            feel.ice += (goal.ice - feel.ice) * glide
            gain += (goalGain - gain) * (goalGain > gain ? attack : release)
            masterGain += ((isOn ? 1 : 0) - masterGain) * masterRate

            let noise = random() * 2 - 1

            // Təzə qar: fışıltı, gücü təsadüfi dalğalanır.
            if flutterLeft <= 0 {
                flutterGoal = 0.55 + 0.6 * random()
                flutterLeft = Int(rate * (0.015 + 0.09 * random()))
            }
            flutterLeft -= 1
            flutter += (flutterGoal - flutter) * 0.0025
            let freshOut = (hiss.next(noise, f: hissF, q: 1.1) * 0.30 + body.next(noise, f: bodyF, q: 1.2) * 0.42) * flutter

            // Bərk qar: xırt-xırt, qısa dənələr.
            if feel.hard > 0.02, random() < grainChance {
                grain = 0.5 + 0.5 * random()
                grainDecay = exp(-1 / (rate * (0.006 + 0.022 * random())))
                grainTone = tone(480 + 1100 * random())
            }
            grain *= grainDecay
            let hardOut = crunch.next(noise * grain, f: grainTone, q: 0.45) * 1.5

            // Buz: iti çat, bəzən alçaq səslə qopma.
            if feel.ice > 0.02, random() < crackChance {
                crack = 0.4 + 0.6 * random()
                crackDecay = exp(-1 / (rate * (0.002 + 0.006 * random())))
                crackTone = 0.7 + 0.5 * random()
                if random() < 0.22 { breakOff = 1 }
            }
            crack *= crackDecay
            breakOff *= 0.9992
            let snap = noise * crack
            let iceOut = iceA.next(snap, f: iceF1 * crackTone, q: 0.09) * 0.55
                + iceB.next(snap, f: iceF2 * crackTone * 0.8, q: 0.07) * 0.4
                + thump.next(noise * breakOff, f: thumpF, q: 0.3) * 1.6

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

            let shovel = (freshOut * feel.fresh + hardOut * feel.hard + iceOut * feel.ice) * gain
            fallen *= 0.99985
            let drop = (fallBand.next(noise, f: fallF, q: 0.4) * 2.2 + fallHiss.next(noise, f: fallHissF, q: 1.2) * 0.25) * fallen * fallen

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

            storm += (goal.storm - storm) * masterRate * 0.2
            let gale = storm > 0.001 ? howl.next(noise, f: windTone * 1.6, q: 0.22) * windLevel * 0.16 * storm : 0

            let mixed = (shovel * 0.9 + drop + chop + engine * 0.42 + air * windLevel * (0.055 + 0.06 * storm) + gale) * masterGain
            out[i] = mixed / (1 + abs(mixed))  // yumşaq məhdudlaşdırma
        }
    }
}
