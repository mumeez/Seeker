#pragma once

#include <QByteArray>
#include <QObject>
#include <QTimer>
#include <array>
#include <memory>

class QAudioSink;

class AudioEngine : public QObject {
    Q_OBJECT

    Q_PROPERTY(bool enabled READ enabled WRITE setEnabled NOTIFY changed)
    Q_PROPERTY(double volume READ volume WRITE setVolume NOTIFY changed)
    Q_PROPERTY(bool audioAvailable READ audioAvailable NOTIFY changed)

public:
    static constexpr int SampleRate = 44100;
    static constexpr int KeyClickVariants = 8;

    explicit AudioEngine(QObject *parent = nullptr);
    ~AudioEngine() override;

    bool enabled() const { return m_enabled; }
    Q_INVOKABLE void setEnabled(bool enabled);

    double volume() const { return m_volume; }
    Q_INVOKABLE void setVolume(double volume);

    bool audioAvailable() const { return m_audioAvailable; }

    Q_INVOKABLE void playKeyClick(int variant = 0);
    Q_INVOKABLE void playSpacebar();
    Q_INVOKABLE void playReturn();
    Q_INVOKABLE void playBackspace();
    Q_INVOKABLE void playPageTurn();
    Q_INVOKABLE void playLeatherCreak();
    Q_INVOKABLE void playRibbonSlide();
    Q_INVOKABLE void playCrtPowerOn();

    // Pure procedural PCM generators (44.1 kHz, 16-bit signed mono, little-endian).
    // Exposed statically so tests can verify synthesis deterministically without audio hardware.
    static QByteArray synthesizeKeyClick(int variant = 0);
    static QByteArray synthesizeSpacebar();
    static QByteArray synthesizeReturn();
    static QByteArray synthesizeBackspace();
    static QByteArray synthesizePageTurn();
    static QByteArray synthesizeLeatherCreak();
    static QByteArray synthesizeRibbonSlide();
    static QByteArray synthesizeCrtPowerOn();

signals:
    void changed();

private:
    class MixerDevice;

    bool ensureAudioInitialized();
    void playBuffer(const std::shared_ptr<const QByteArray> &pcm);

    bool m_enabled = true;
    double m_volume = 0.65;
    bool m_initAttempted = false;
    bool m_audioAvailable = false;

    std::unique_ptr<MixerDevice> m_mixer;
    std::unique_ptr<QAudioSink> m_sink;
    QTimer m_idleSuspendTimer;

    // Lazily cached synthesized buffers
    std::array<std::shared_ptr<const QByteArray>, KeyClickVariants> m_keyClicks;
    std::shared_ptr<const QByteArray> m_spacebar;
    std::shared_ptr<const QByteArray> m_return;
    std::shared_ptr<const QByteArray> m_backspace;
    std::shared_ptr<const QByteArray> m_pageTurn;
    std::shared_ptr<const QByteArray> m_leatherCreak;
    std::shared_ptr<const QByteArray> m_ribbonSlide;
    std::shared_ptr<const QByteArray> m_crtPowerOn;
};
