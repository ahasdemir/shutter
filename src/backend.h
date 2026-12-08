#pragma once

#include <QDateTime>
#include <QImageCapture>
#include <QMediaCaptureSession>
#include <QMediaDevices>
#include <QMediaRecorder>
#include <QObject>
#include <QPointer>
#include <QSettings>
#include <QString>
#include <QTimer>
#include <QVariantList>
#include <QVideoSink>

class QAudioInput;
class QCamera;

// Shutter's one job: one camera, photos and clips from the keyboard, saved
// under Pictures/Shutter and Videos/Shutter with names that sort by the time
// they were taken.
//
// Everything that needs the camera, the disk, or a setting lives here; Main.qml
// only lays it out. Tests construct it with activateHardware=false and temp
// folders, so they never touch the user's camera or their own pictures.
class Backend : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString state READ state NOTIFY changed)
    Q_PROPERTY(QString message READ message NOTIFY changed)
    Q_PROPERTY(QVariantList cameras READ cameras NOTIFY devicesChanged)
    Q_PROPERTY(int cameraIndex READ cameraIndex NOTIFY devicesChanged)
    Q_PROPERTY(QString formatLabel READ formatLabel NOTIFY changed)
    Q_PROPERTY(QString mode READ mode WRITE setMode NOTIFY modeChanged)
    Q_PROPERTY(bool recording READ recording NOTIFY recordingChanged)
    Q_PROPERTY(double elapsed READ elapsed NOTIFY elapsedChanged)
    Q_PROPERTY(int delay READ delay NOTIFY delayChanged)
    Q_PROPERTY(int countdown READ countdown NOTIFY countdownChanged)
    Q_PROPERTY(bool mirror READ mirror WRITE setMirror NOTIFY mirrorChanged)
    Q_PROPERTY(bool sound READ sound NOTIFY soundChanged)
    Q_PROPERTY(bool ready READ ready NOTIFY changed)
    Q_PROPERTY(QString lastPath READ lastPath NOTIFY saved)
    Q_PROPERTY(QString lastKind READ lastKind NOTIFY saved)
    Q_PROPERTY(QString photoDir READ photoDir NOTIFY changed)
    Q_PROPERTY(QString videoDir READ videoDir NOTIFY changed)
    // The same folders as "~/Pictures/Shutter", for the window to show.
    Q_PROPERTY(QString photoLabel READ photoLabel NOTIFY changed)
    Q_PROPERTY(QString videoLabel READ videoLabel NOTIFY changed)

public:
    explicit Backend(QObject *parent = nullptr);
    // Tests: no hardware, and the pictures go to folders of their own.
    Backend(bool activateHardware, const QString &photoRoot = {}, const QString &videoRoot = {}, QObject *parent = nullptr);
    ~Backend() override;

    QString state() const { return m_state; }
    QString message() const { return m_message; }
    QVariantList cameras() const { return m_cameras; }
    int cameraIndex() const { return m_cameraIndex; }
    QString formatLabel() const { return m_formatLabel; }
    QString mode() const { return m_mode; }
    bool recording() const { return m_recorder && m_recorder->recorderState() == QMediaRecorder::RecordingState; }
    double elapsed() const { return m_elapsed; }
    int delay() const { return m_delay; }
    int countdown() const { return m_countdownLeft; }
    bool mirror() const { return m_mirror; }
    bool sound() const { return m_sound; }
    bool ready() const { return m_state == QLatin1String("ready"); }
    QString lastPath() const { return m_lastPath; }
    QString lastKind() const { return m_lastKind; }
    QString photoDir() const { return m_photoRoot; }
    QString videoDir() const { return m_videoRoot; }
    QString photoLabel() const { return shortened(m_photoRoot); }
    QString videoLabel() const { return shortened(m_videoRoot); }

    // The file name a capture at `when` gets: IMG_2026-12-08_18-31-02.jpg,
    // with a counter when two land in the same second.
    static QString freeName(const QString &folder, const QString &prefix, const QString &suffix, const QDateTime &when);
    // A path under the home folder reads "~/Pictures/Shutter" on screen.
    static QString shortened(const QString &path);

    Q_INVOKABLE void setPreview(QObject *sink);
    Q_INVOKABLE void selectCamera(int index);
    Q_INVOKABLE void setMode(const QString &mode);
    Q_INVOKABLE void setMirror(bool value);
    Q_INVOKABLE void setSound(bool value);
    // Space: a photo, or a clip started and stopped, after the timer's delay.
    Q_INVOKABLE void shutter();
    Q_INVOKABLE void cancelCountdown();
    Q_INVOKABLE void cycleDelay();
    Q_INVOKABLE void openLast();
    Q_INVOKABLE void retry();
    Q_INVOKABLE void stopRecording();
    // Rebuilds the labels the backend wrote itself, after a language change.
    void retranslate();

signals:
    void changed();
    void devicesChanged();
    void modeChanged();
    void recordingChanged();
    void elapsedChanged();
    void delayChanged();
    void countdownChanged();
    void mirrorChanged();
    void soundChanged();
    void saved();
    // The moment the picture is taken, for the window's flash.
    void flashed();

private:
    void refreshDevices();
    void activateCamera();
    void releaseCamera();
    void takePhoto();
    void startRecording();
    void setupCapture();
    void applyAudioInput();
    void failed(const QString &message);
    void note(const QString &message);
    bool ensureFolder(const QString &folder);

    QMediaDevices m_devices;
    QMediaCaptureSession m_capture;
    QPointer<QVideoSink> m_preview;
    QPointer<QCamera> m_camera;
    QPointer<QAudioInput> m_audio;
    QPointer<QImageCapture> m_image;
    QPointer<QMediaRecorder> m_recorder;
    QSettings m_settings;
    QTimer m_countdown;
    bool m_activateHardware;
    bool m_persist;
    QString m_photoRoot, m_videoRoot;
    QString m_cameraId, m_mode = QStringLiteral("photo"), m_state = QStringLiteral("starting");
    QString m_message, m_formatLabel, m_lastPath, m_lastKind;
    QVariantList m_cameras;
    int m_cameraIndex = -1;
    int m_delay = 0;
    int m_countdownLeft = 0;
    bool m_mirror = true;
    bool m_sound = true;
    bool m_stopping = false;
    double m_elapsed = 0;
};
