#include "audioengine.h"

#include <QAudioDevice>
#include <QAudioFormat>
#include <QAudioSink>
#include <QIODevice>
#include <QMediaDevices>
#include <QtEndian>
#include <algorithm>
#include <atomic>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <mutex>
#include <vector>

namespace {

constexpr double kPi = 3.14159265358979323846;
constexpr double kTwoPi = 2.0 * kPi;
constexpr double kSr = static_cast<double>(AudioEngine::SampleRate);

// Deterministic xorshift64* PRNG for repeatable organic textures.
struct Rng {
    uint64_t state;
    explicit Rng(uint64_t seed) : state(seed ? seed : 0x9E3779B97F4A7C15ULL) {}

    double nextSigned() {
        uint64_t x = state;
        x ^= x >> 12;
        x ^= x << 25;
        x ^= x >> 27;
        state = x;
        const uint64_t r = x * 2685821657736338717ULL;
        const double u = static_cast<double>((r >> 11) & ((1ULL << 53) - 1)) / static_cast<double>(1ULL << 53);
        return u * 2.0 - 1.0;
    }
};

// Paul Kellet's economical pink noise filter (-3 dB/octave).
struct PinkNoise {
    Rng rng;
    double b0 = 0.0, b1 = 0.0, b2 = 0.0, b3 = 0.0, b4 = 0.0, b5 = 0.0, b6 = 0.0;

    explicit PinkNoise(uint64_t seed) : rng(seed) {}

    double next() {
        const double white = rng.nextSigned();
        b0 = 0.99886 * b0 + white * 0.0555179;
        b1 = 0.99332 * b1 + white * 0.0750759;
        b2 = 0.96900 * b2 + white * 0.1538520;
        b3 = 0.86650 * b3 + white * 0.3104856;
        b4 = 0.55000 * b4 + white * 0.5329522;
        b5 = -0.7616 * b5 - white * 0.0168980;
        const double pink = (b0 + b1 + b2 + b3 + b4 + b5 + b6 + white * 0.5362) * 0.11;
        b6 = white * 0.115926;
        return pink;
    }
};

// Direct Form II transposed biquad filter.
struct Biquad {
    double b0 = 1.0, b1 = 0.0, b2 = 0.0;
    double a1 = 0.0, a2 = 0.0;
    double z1 = 0.0, z2 = 0.0;

    void setBandpass(double freqHz, double q) {
        const double w0 = kTwoPi * std::clamp(freqHz, 20.0, kSr * 0.45) / kSr;
        const double alpha = std::sin(w0) / (2.0 * std::max(0.1, q));
        const double a0 = 1.0 + alpha;
        b0 = alpha / a0;
        b1 = 0.0;
        b2 = -alpha / a0;
        a1 = (-2.0 * std::cos(w0)) / a0;
        a2 = (1.0 - alpha) / a0;
    }

    void setLowpass(double freqHz, double q = 0.707) {
        const double w0 = kTwoPi * std::clamp(freqHz, 20.0, kSr * 0.45) / kSr;
        const double cosW = std::cos(w0);
        const double alpha = std::sin(w0) / (2.0 * std::max(0.1, q));
        const double a0 = 1.0 + alpha;
        b0 = ((1.0 - cosW) * 0.5) / a0;
        b1 = (1.0 - cosW) / a0;
        b2 = ((1.0 - cosW) * 0.5) / a0;
        a1 = (-2.0 * cosW) / a0;
        a2 = (1.0 - alpha) / a0;
    }

    void setHighpass(double freqHz, double q = 0.707) {
        const double w0 = kTwoPi * std::clamp(freqHz, 20.0, kSr * 0.45) / kSr;
        const double cosW = std::cos(w0);
        const double alpha = std::sin(w0) / (2.0 * std::max(0.1, q));
        const double a0 = 1.0 + alpha;
        b0 = ((1.0 + cosW) * 0.5) / a0;
        b1 = (-(1.0 + cosW)) / a0;
        b2 = ((1.0 + cosW) * 0.5) / a0;
        a1 = (-2.0 * cosW) / a0;
        a2 = (1.0 - alpha) / a0;
    }

    double process(double x) {
        const double y = b0 * x + z1;
        z1 = b1 * x - a1 * y + z2;
        z2 = b2 * x - a2 * y;
        return y;
    }
};

// Encodes normalized float samples [-1..1] to 16-bit signed mono little-endian PCM,
// applying gentle fade-in/out and peak normalization to targetPeak.
QByteArray encodePcm(std::vector<double> &samples, double targetPeak, int fadeInSamples = 24, int fadeOutSamples = 160) {
    const int n = static_cast<int>(samples.size());
    if (n == 0)
        return {};

    // Remove DC offset
    double mean = 0.0;
    for (double s : samples)
        mean += s;
    mean /= static_cast<double>(n);
    for (double &s : samples)
        s -= mean;

    // Smooth edge fades to guarantee click-free playback
    const int fin = std::min(fadeInSamples, n / 4);
    for (int i = 0; i < fin; ++i) {
        const double g = static_cast<double>(i) / static_cast<double>(std::max(1, fin));
        samples[static_cast<size_t>(i)] *= g;
    }
    const int fout = std::min(fadeOutSamples, n / 3);
    for (int i = 0; i < fout; ++i) {
        const double g = static_cast<double>(i) / static_cast<double>(std::max(1, fout));
        samples[static_cast<size_t>(n - 1 - i)] *= g;
    }

    double peak = 0.0;
    for (double s : samples)
        peak = std::max(peak, std::abs(s));

    const double scale = (peak > 1e-7) ? (std::clamp(targetPeak, 0.05, 0.95) / peak) : 0.0;

    QByteArray out(n * 2, Qt::Uninitialized);
    char *dst = out.data();
    for (int i = 0; i < n; ++i) {
        const double v = std::clamp(samples[static_cast<size_t>(i)] * scale, -1.0, 1.0);
        const auto pcm = static_cast<qint16>(std::lround(v * 32767.0));
        qToLittleEndian<qint16>(pcm, dst + i * 2);
    }
    return out;
}

} // namespace

class AudioEngine::MixerDevice : public QIODevice {
public:
    explicit MixerDevice(QObject *parent = nullptr) : QIODevice(parent) {
        open(QIODevice::ReadOnly);
    }

    bool isSequential() const override { return true; }

    qint64 bytesAvailable() const override {
        return std::max<qint64>(8192, QIODevice::bytesAvailable());
    }

    void setVolume(float vol) {
        m_volume.store(std::clamp(vol, 0.0f, 1.0f), std::memory_order_relaxed);
    }

    void addVoice(const std::shared_ptr<const QByteArray> &pcm) {
        if (!pcm || pcm->size() < 2)
            return;
        std::lock_guard<std::mutex> lock(m_mutex);
        if (m_voices.size() >= 16)
            m_voices.erase(m_voices.begin());
        m_voices.push_back(Voice{pcm, 0});
    }

    bool hasActiveVoices() const {
        std::lock_guard<std::mutex> lock(m_mutex);
        return !m_voices.empty();
    }

    void clear() {
        std::lock_guard<std::mutex> lock(m_mutex);
        m_voices.clear();
    }

protected:
    qint64 readData(char *data, qint64 maxlen) override {
        const qint64 sampleCount = maxlen / 2;
        if (sampleCount <= 0)
            return 0;

        const float vol = m_volume.load(std::memory_order_relaxed);
        std::lock_guard<std::mutex> lock(m_mutex);

        if (m_voices.empty() || vol <= 1e-5f) {
            std::memset(data, 0, static_cast<size_t>(sampleCount * 2));
            return sampleCount * 2;
        }

        for (qint64 i = 0; i < sampleCount; ++i) {
            float mix = 0.0f;
            for (auto &voice : m_voices) {
                const qsizetype totalSamples = voice.pcm->size() / 2;
                if (voice.sampleOffset < totalSamples) {
                    const char *src = voice.pcm->constData() + voice.sampleOffset * 2;
                    const qint16 sample = qFromLittleEndian<qint16>(src);
                    mix += static_cast<float>(sample) / 32768.0f;
                    ++voice.sampleOffset;
                }
            }
            mix *= vol;
            // Soft saturation prevents harsh digital clipping during fast chords/typing.
            const float limited = std::tanh(mix);
            const auto outSample = static_cast<qint16>(std::lround(std::clamp(limited, -1.0f, 1.0f) * 32767.0f));
            qToLittleEndian<qint16>(outSample, data + i * 2);
        }

        m_voices.erase(std::remove_if(m_voices.begin(), m_voices.end(),
                                      [](const Voice &v) { return v.sampleOffset >= (v.pcm->size() / 2); }),
                       m_voices.end());

        return sampleCount * 2;
    }

    qint64 writeData(const char *, qint64) override { return -1; }

private:
    struct Voice {
        std::shared_ptr<const QByteArray> pcm;
        qsizetype sampleOffset = 0;
    };

    mutable std::mutex m_mutex;
    std::vector<Voice> m_voices;
    std::atomic<float> m_volume{0.65f};
};

AudioEngine::AudioEngine(QObject *parent) : QObject(parent) {
    // CRITICAL: Never touch QMediaDevices / QAudioSink in constructor!
    // Hardware initialization is strictly lazy on the first play*() call when enabled.
    m_idleSuspendTimer.setSingleShot(true);
    m_idleSuspendTimer.setInterval(3000);
    connect(&m_idleSuspendTimer, &QTimer::timeout, this, [this] {
        if (m_sink && m_mixer && !m_mixer->hasActiveVoices() && m_sink->state() == QAudio::ActiveState) {
            m_sink->suspend();
        }
    });
}

AudioEngine::~AudioEngine() {
    m_idleSuspendTimer.stop();
    if (m_sink) {
        m_sink->stop();
        m_sink.reset();
    }
    m_mixer.reset();
}

void AudioEngine::setEnabled(bool enabled) {
    if (m_enabled == enabled)
        return;
    m_enabled = enabled;
    if (!m_enabled) {
        m_idleSuspendTimer.stop();
        if (m_mixer)
            m_mixer->clear();
        if (m_sink && m_sink->state() == QAudio::ActiveState)
            m_sink->suspend();
    }
    emit changed();
}

void AudioEngine::setVolume(double volume) {
    const double clamped = std::clamp(volume, 0.0, 1.0);
    if (std::abs(m_volume - clamped) < 1e-9)
        return;
    m_volume = clamped;
    if (m_mixer)
        m_mixer->setVolume(static_cast<float>(m_volume));
    emit changed();
}

bool AudioEngine::ensureAudioInitialized() {
    if (m_initAttempted)
        return m_audioAvailable;

    m_initAttempted = true;

    const QAudioDevice device = QMediaDevices::defaultAudioOutput();
    if (device.isNull()) {
        m_audioAvailable = false;
        return false;
    }

    QAudioFormat format;
    format.setSampleRate(SampleRate);
    format.setChannelCount(1);
    format.setSampleFormat(QAudioFormat::Int16);

    if (!device.isFormatSupported(format)) {
        m_audioAvailable = false;
        return false;
    }

    m_mixer = std::make_unique<MixerDevice>();
    m_mixer->setVolume(static_cast<float>(m_volume));

    m_sink = std::make_unique<QAudioSink>(device, format);
    m_sink->setBufferSize(4096); // ~46ms buffer at 44.1kHz Int16 mono
    m_sink->start(m_mixer.get());

    if (m_sink->error() != QAudio::NoError) {
        m_sink->stop();
        m_sink.reset();
        m_mixer.reset();
        m_audioAvailable = false;
        return false;
    }

    m_audioAvailable = true;
    emit changed();
    return true;
}

void AudioEngine::playBuffer(const std::shared_ptr<const QByteArray> &pcm) {
    if (!m_enabled || !pcm || pcm->isEmpty())
        return;
    if (!ensureAudioInitialized())
        return;

    m_mixer->addVoice(pcm);
    if (m_sink->state() == QAudio::SuspendedState) {
        m_sink->resume();
    } else if (m_sink->state() == QAudio::StoppedState) {
        m_sink->start(m_mixer.get());
    }
    m_idleSuspendTimer.start();
}

// --- Playback triggers ---

void AudioEngine::playKeyClick(int variant) {
    if (!m_enabled)
        return;
    const int idx = ((variant % KeyClickVariants) + KeyClickVariants) % KeyClickVariants;
    if (!m_keyClicks[static_cast<size_t>(idx)]) {
        m_keyClicks[static_cast<size_t>(idx)] = std::make_shared<QByteArray>(synthesizeKeyClick(idx));
    }
    playBuffer(m_keyClicks[static_cast<size_t>(idx)]);
}

void AudioEngine::playSpacebar() {
    if (!m_enabled)
        return;
    if (!m_spacebar)
        m_spacebar = std::make_shared<QByteArray>(synthesizeSpacebar());
    playBuffer(m_spacebar);
}

void AudioEngine::playReturn() {
    if (!m_enabled)
        return;
    if (!m_return)
        m_return = std::make_shared<QByteArray>(synthesizeReturn());
    playBuffer(m_return);
}

void AudioEngine::playBackspace() {
    if (!m_enabled)
        return;
    if (!m_backspace)
        m_backspace = std::make_shared<QByteArray>(synthesizeBackspace());
    playBuffer(m_backspace);
}

void AudioEngine::playPageTurn() {
    if (!m_enabled)
        return;
    if (!m_pageTurn)
        m_pageTurn = std::make_shared<QByteArray>(synthesizePageTurn());
    playBuffer(m_pageTurn);
}

void AudioEngine::playLeatherCreak() {
    if (!m_enabled)
        return;
    if (!m_leatherCreak)
        m_leatherCreak = std::make_shared<QByteArray>(synthesizeLeatherCreak());
    playBuffer(m_leatherCreak);
}

void AudioEngine::playRibbonSlide() {
    if (!m_enabled)
        return;
    if (!m_ribbonSlide)
        m_ribbonSlide = std::make_shared<QByteArray>(synthesizeRibbonSlide());
    playBuffer(m_ribbonSlide);
}

void AudioEngine::playCrtPowerOn() {
    if (!m_enabled)
        return;
    if (!m_crtPowerOn)
        m_crtPowerOn = std::make_shared<QByteArray>(synthesizeCrtPowerOn());
    playBuffer(m_crtPowerOn);
}

// --- Procedural PCM Synthesizers ---

QByteArray AudioEngine::synthesizeKeyClick(int variant) {
    const int v = ((variant % KeyClickVariants) + KeyClickVariants) % KeyClickVariants;
    const double pitchScale = 0.93 + 0.02 * static_cast<double>(v); // +-7% organic switch pitch variation
    const int totalSamples = static_cast<int>(kSr * 0.048);         // 48 ms
    std::vector<double> buf(static_cast<size_t>(totalSamples), 0.0);

    Rng rng(0x4B455900ULL + static_cast<uint64_t>(v) * 7919ULL);
    Biquad clickBand;
    clickBand.setBandpass(3600.0 * pitchScale, 2.2);
    Biquad housingLp;
    housingLp.setLowpass(1450.0 * pitchScale, 0.9);

    const double bodyF1 = 265.0 * pitchScale;
    const double bodyF2 = 580.0 * pitchScale;
    const double bottomDelay = 0.011 + 0.0005 * static_cast<double>(v % 4);

    for (int i = 0; i < totalSamples; ++i) {
        const double t = static_cast<double>(i) / kSr;
        const double white = rng.nextSigned();

        // Crisp tactile leaf click transient
        const double clickEnv = std::exp(-t / 0.0022);
        const double click = clickBand.process(white) * clickEnv * 1.35;

        // Warm keycap housing resonance
        const double bodyEnv = std::exp(-t / 0.0085);
        const double body = (std::sin(kTwoPi * bodyF1 * t) * 0.65 + std::sin(kTwoPi * bodyF2 * t) * 0.35) * bodyEnv;

        // Secondary bottom-out clack
        double bottom = 0.0;
        if (t >= bottomDelay) {
            const double tb = t - bottomDelay;
            const double bEnv = std::exp(-tb / 0.0045);
            bottom = (housingLp.process(white) * 0.5 + std::sin(kTwoPi * 310.0 * pitchScale * tb) * 0.4) * bEnv * 0.55;
        }

        buf[static_cast<size_t>(i)] = click + body * 0.72 + bottom;
    }

    return encodePcm(buf, 0.68, 12, 180);
}

QByteArray AudioEngine::synthesizeSpacebar() {
    const int totalSamples = static_cast<int>(kSr * 0.082); // 82 ms
    std::vector<double> buf(static_cast<size_t>(totalSamples), 0.0);

    Rng rng(0x5350414345ULL);
    Biquad thockLp;
    thockLp.setLowpass(880.0, 0.85);
    Biquad stabBp;
    stabBp.setBandpass(1950.0, 1.8);

    for (int i = 0; i < totalSamples; ++i) {
        const double t = static_cast<double>(i) / kSr;
        const double white = rng.nextSigned();

        // Deep damped stabilizer thock
        const double lowEnv = std::exp(-t / 0.019);
        const double lowBody = (std::sin(kTwoPi * 124.0 * t) * 0.78 + std::sin(kTwoPi * 218.0 * t) * 0.35) * lowEnv;

        const double noiseEnv = std::exp(-t / 0.011);
        const double thumpNoise = thockLp.process(white) * noiseEnv * 0.85;

        const double stabEnv = std::exp(-t / 0.003);
        const double stabClick = stabBp.process(white) * stabEnv * 0.42;

        buf[static_cast<size_t>(i)] = lowBody + thumpNoise + stabClick;
    }

    return encodePcm(buf, 0.76, 16, 260);
}

QByteArray AudioEngine::synthesizeReturn() {
    const int totalSamples = static_cast<int>(kSr * 0.145); // 145 ms
    std::vector<double> buf(static_cast<size_t>(totalSamples), 0.0);

    Rng rng(0x52455455524EULL);
    Biquad clickBp;
    clickBp.setBandpass(2400.0, 2.0);
    Biquad thunkLp;
    thunkLp.setLowpass(1100.0, 0.8);

    for (int i = 0; i < totalSamples; ++i) {
        const double t = static_cast<double>(i) / kSr;
        const double white = rng.nextSigned();

        // Firm mechanical Enter thunk
        const double bodyEnv = std::exp(-t / 0.016);
        const double thunk = (std::sin(kTwoPi * 152.0 * t) * 0.75 + std::sin(kTwoPi * 340.0 * t) * 0.35
                              + thunkLp.process(white) * 0.55)
                           * bodyEnv;

        const double snap = clickBp.process(white) * std::exp(-t / 0.0028) * 0.7;

        // Subtle warm terminal confirmation chime
        double chime = 0.0;
        if (t >= 0.010) {
            const double tc = t - 0.010;
            const double attack = 1.0 - std::exp(-tc / 0.004);
            const double decay = std::exp(-tc / 0.042);
            chime = (std::sin(kTwoPi * 660.0 * tc) * 0.65 + std::sin(kTwoPi * 990.0 * tc) * 0.25) * attack * decay
                  * 0.24;
        }

        buf[static_cast<size_t>(i)] = thunk + snap + chime;
    }

    return encodePcm(buf, 0.76, 16, 360);
}

QByteArray AudioEngine::synthesizeBackspace() {
    const int totalSamples = static_cast<int>(kSr * 0.040); // 40 ms
    std::vector<double> buf(static_cast<size_t>(totalSamples), 0.0);

    Rng rng(0x4241434BULL);
    Biquad tickBp;
    tickBp.setBandpass(1850.0, 2.6);

    for (int i = 0; i < totalSamples; ++i) {
        const double t = static_cast<double>(i) / kSr;
        const double white = rng.nextSigned();

        const double tick = tickBp.process(white) * std::exp(-t / 0.0032) * 1.1;
        const double body = std::sin(kTwoPi * 320.0 * t) * std::exp(-t / 0.0055) * 0.62;

        buf[static_cast<size_t>(i)] = tick + body;
    }

    return encodePcm(buf, 0.62, 12, 160);
}

QByteArray AudioEngine::synthesizePageTurn() {
    const double duration = 0.33; // 330 ms
    const int totalSamples = static_cast<int>(kSr * duration);
    std::vector<double> buf(static_cast<size_t>(totalSamples), 0.0);

    PinkNoise pink(0x50414745ULL);
    Rng crackleRng(0x435241434BULL);

    Biquad liftHp;
    liftHp.setHighpass(2600.0, 0.8);
    Biquad swooshBp;
    swooshBp.setBandpass(1100.0, 1.35);
    Biquad settleLp;
    settleLp.setLowpass(420.0, 0.9);

    for (int i = 0; i < totalSamples; ++i) {
        const double t = static_cast<double>(i) / kSr;
        const double p = pink.next();

        // Stage 1 (0–65ms): crisp finger lift off cotton-rag edge
        double lift = 0.0;
        if (t < 0.075) {
            const double u = t / 0.075;
            const double env = std::sin(kPi * u) * std::exp(-t / 0.032);
            const double micro = (std::abs(crackleRng.nextSigned()) > 0.94) ? crackleRng.nextSigned() * 0.5 : 0.0;
            lift = liftHp.process(p + micro) * env * 0.65;
        }

        // Stage 2 (30–255ms): sweeping bandpass swoosh as the sheet arcs over
        double swoosh = 0.0;
        if (t >= 0.025 && t <= 0.265) {
            const double u = (t - 0.025) / 0.24;
            if ((i & 31) == 0) {
                const double sweepHz = 820.0 + 1350.0 * std::sin(kPi * u);
                swooshBp.setBandpass(sweepHz, 1.45);
            }
            const double env = std::pow(std::sin(kPi * u), 1.3);
            swoosh = swooshBp.process(p) * env * 1.25;
        }

        // Stage 3 (210–330ms): soft paper settle snap onto opposing folio
        double settle = 0.0;
        if (t >= 0.205) {
            const double ts = t - 0.205;
            const double env = (1.0 - std::exp(-ts / 0.008)) * std::exp(-ts / 0.028);
            const double thump = std::sin(kTwoPi * 138.0 * ts) * 0.42 + settleLp.process(p) * 0.85;
            settle = thump * env * 0.72;
        }

        buf[static_cast<size_t>(i)] = lift + swoosh + settle;
    }

    return encodePcm(buf, 0.74, 48, 500);
}

QByteArray AudioEngine::synthesizeLeatherCreak() {
    const double duration = 0.29; // 290 ms
    const int totalSamples = static_cast<int>(kSr * duration);
    std::vector<double> buf(static_cast<size_t>(totalSamples), 0.0);

    PinkNoise pink(0x4C454154484552ULL);
    Biquad warmLp;
    warmLp.setLowpass(540.0, 1.1);
    Biquad grainBp;
    grainBp.setBandpass(240.0, 2.8);

    double phase = 0.0;
    for (int i = 0; i < totalSamples; ++i) {
        const double t = static_cast<double>(i) / kSr;
        const double u = t / duration;

        // Smooth bell envelope with stick-slip leather flex modulation
        const double env = std::pow(std::sin(kPi * u), 1.15);
        const double stickSlip = 0.62 + 0.38 * std::sin(kTwoPi * (19.0 + 7.0 * u) * t);

        // Slow resonant pitch bend typical of supple goatskin binding
        const double freq = 104.0 + 42.0 * std::sin(kPi * u) + 8.0 * std::sin(kTwoPi * 23.0 * t);
        phase += kTwoPi * freq / kSr;

        const double creakTone = std::sin(phase) * 0.65 + std::sin(phase * 2.02) * 0.28 + std::sin(phase * 3.05) * 0.12;
        const double p = pink.next();
        const double friction = warmLp.process(p) * 0.65 + grainBp.process(p) * 0.55;

        buf[static_cast<size_t>(i)] = (creakTone * 0.7 + friction * 0.65) * env * stickSlip;
    }

    return encodePcm(buf, 0.66, 80, 560);
}

QByteArray AudioEngine::synthesizeRibbonSlide() {
    const double duration = 0.195; // 195 ms
    const int totalSamples = static_cast<int>(kSr * duration);
    std::vector<double> buf(static_cast<size_t>(totalSamples), 0.0);

    PinkNoise pink(0x524942424F4EULL);
    Biquad silkBp;
    silkBp.setBandpass(3100.0, 2.4);
    Biquad airHp;
    airHp.setHighpass(1800.0, 0.7);

    for (int i = 0; i < totalSamples; ++i) {
        const double t = static_cast<double>(i) / kSr;
        const double u = t / duration;

        if ((i & 31) == 0) {
            silkBp.setBandpass(2500.0 + 1600.0 * std::sin(kPi * u), 2.5);
        }

        const double env = std::pow(std::sin(kPi * u), 1.5);
        const double p = pink.next();
        const double silk = silkBp.process(p) * 0.9 + airHp.process(p) * 0.25;

        buf[static_cast<size_t>(i)] = silk * env;
    }

    return encodePcm(buf, 0.52, 80, 440);
}

QByteArray AudioEngine::synthesizeCrtPowerOn() {
    const double duration = 0.42; // 420 ms
    const int totalSamples = static_cast<int>(kSr * duration);
    std::vector<double> buf(static_cast<size_t>(totalSamples), 0.0);

    PinkNoise pink(0x435254505752ULL);
    Biquad staticBp;
    staticBp.setBandpass(3400.0, 1.8);

    double sweepPhase = 0.0;
    for (int i = 0; i < totalSamples; ++i) {
        const double t = static_cast<double>(i) / kSr;

        // Warm 60 Hz + 120 Hz degauss coil hum with gentle saturation
        const double humAttack = 1.0 - std::exp(-t / 0.014);
        const double humDecay = std::exp(-t / 0.135);
        const double humRaw = std::sin(kTwoPi * 60.0 * t) * 0.75 + std::sin(kTwoPi * 120.0 * t) * 0.42
                            + std::sin(kTwoPi * 180.0 * t) * 0.16;
        const double hum = std::tanh(humRaw * 1.4) * humAttack * humDecay * 0.85;

        // Subtle cathode high-voltage static brush & rising bloom sweep
        const double sweepFreq = 1600.0 + 2600.0 * std::min(1.0, t / 0.28);
        sweepPhase += kTwoPi * sweepFreq / kSr;
        const double sweepEnv = (1.0 - std::exp(-t / 0.045)) * std::exp(-t / 0.16);
        const double bloom = std::sin(sweepPhase) * sweepEnv * 0.11;

        const double stat = staticBp.process(pink.next()) * std::exp(-t / 0.055) * 0.22;

        // Warm cathode chime harmonic
        const double chimeEnv = (1.0 - std::exp(-t / 0.025)) * std::exp(-t / 0.18);
        const double chime = (std::sin(kTwoPi * 440.0 * t) * 0.5 + std::sin(kTwoPi * 660.0 * t) * 0.3) * chimeEnv * 0.28;

        buf[static_cast<size_t>(i)] = hum + bloom + stat + chime;
    }

    return encodePcm(buf, 0.70, 64, 800);
}
