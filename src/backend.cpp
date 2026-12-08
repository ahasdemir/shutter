#include "backend.h"

#include <QAudioDevice>
#include <QAudioInput>
#include <QCamera>
#include <QCameraFormat>
#include <QDesktopServices>
#include <QDir>
#include <QFileInfo>
#include <QMediaFormat>
#include <QStandardPaths>
#include <QUrl>
#include <algorithm>

// The largest picture the camera offers that still runs at a rate a clip can
// use; a camera that only advertises slow modes gets its best one anyway.
static QCameraFormat chooseFormat(const QCameraDevice &device) {
    QCameraFormat best;
    double bestScore = -1;
    const auto formats = device.videoFormats();
    for (const QCameraFormat &format : formats) {
        const QSize size = format.resolution();
        if (size.width() < 320 || size.height() < 240 || format.maxFrameRate() < 10)
            continue;
        double score = double(size.width()) * double(size.height());
        if (format.maxFrameRate() >= 24)
            score *= 1.5;
        if (format.pixelFormat() == QVideoFrameFormat::Format_NV12 || format.pixelFormat() == QVideoFrameFormat::Format_Jpeg)
            score *= 1.1;
        if (score > bestScore) {
            bestScore = score;
            best = format;
        }
    }
    if (best.isNull() && !formats.isEmpty())
        best = formats.first();
    return best;
}

Backend::Backend(QObject *parent) : Backend(true, {}, {}, parent) {}

Backend::Backend(bool activateHardware, const QString &photoRoot, const QString &videoRoot, QObject *parent)
    : QObject(parent), m_activateHardware(activateHardware), m_persist(activateHardware) {
    const QString pictures = QStandardPaths::writableLocation(QStandardPaths::PicturesLocation);
    const QString videos = QStandardPaths::writableLocation(QStandardPaths::MoviesLocation);
    m_photoRoot = !photoRoot.isEmpty() ? photoRoot : (pictures.isEmpty() ? QDir::homePath() + "/Pictures" : pictures) + "/Shutter";
    m_videoRoot = !videoRoot.isEmpty() ? videoRoot : (videos.isEmpty() ? QDir::homePath() + "/Videos" : videos) + "/Shutter";

    if (m_persist) {
        m_cameraId = m_settings.value("camera/id").toString();
        m_mirror = m_settings.value("camera/mirror", true).toBool();
        m_sound = m_settings.value("camera/sound", true).toBool();
        m_delay = m_settings.value("camera/delay", 0).toInt();
        m_mode = m_settings.value("camera/mode", QStringLiteral("photo")).toString();
    }

    m_countdown.setInterval(1000);
    connect(&m_countdown, &QTimer::timeout, this, [this] {
        if (--m_countdownLeft <= 0) {
            m_countdown.stop();
            m_countdownLeft = 0;
            emit countdownChanged();
            if (m_mode == QLatin1String("video"))
                startRecording();
            else
                takePhoto();
            return;
        }
        emit countdownChanged();
    });

    if (m_activateHardware) {
        connect(&m_devices, &QMediaDevices::videoInputsChanged, this, &Backend::refreshDevices);
        QTimer::singleShot(0, this, &Backend::refreshDevices);
    } else {
        m_state = QStringLiteral("unavailable");
        m_message = tr("No camera found. Connect one, then press Retry.");
        emit changed();
    }
}

Backend::~Backend() {
    releaseCamera();
}

QString Backend::freeName(const QString &folder, const QString &prefix, const QString &suffix, const QDateTime &when) {
    const QString base = prefix + "_" + when.toString("yyyy-MM-dd_HH-mm-ss");
    QString path = folder + "/" + base + suffix;
    for (int n = 2; QFileInfo::exists(path); ++n)
        path = folder + "/" + base + "-" + QString::number(n) + suffix;
    return path;
}

QString Backend::shortened(const QString &path) {
    const QString home = QDir::homePath();
    return path.startsWith(home + "/") ? "~" + path.mid(home.size()) : path;
}

void Backend::setPreview(QObject *sink) {
    if (auto *videoSink = qobject_cast<QVideoSink *>(sink))
        m_capture.setVideoSink(videoSink);
}

void Backend::refreshDevices() {
    QStringList ids;
    QVariantList cameras;
    // An infrared sensor (for face unlock) advertises only greyscale, and
    // would show as a dark grey picture.
    for (const QCameraDevice &device : QMediaDevices::videoInputs()) {
        const auto formats = device.videoFormats();
        if (!formats.isEmpty()
            && std::all_of(formats.begin(), formats.end(), [](const QCameraFormat &format) {
                   return format.pixelFormat() == QVideoFrameFormat::Format_Y8
                       || format.pixelFormat() == QVideoFrameFormat::Format_Y16;
               }))
            continue;
        int count = 0;
        for (const QCameraDevice &other : QMediaDevices::videoInputs())
            if (other.description() == device.description())
                ++count;
        const QString label = count > 1 ? device.description() + " · " + QString::fromUtf8(device.id()) : device.description();
        ids << QString::fromLatin1(device.id().toBase64());
        cameras << QVariantMap{{"id", ids.last()}, {"label", label}};
    }

    if (cameras.isEmpty()) {
        m_cameras.clear();
        m_cameraIndex = -1;
        emit devicesChanged();
        m_state = QStringLiteral("unavailable");
        m_message = tr("No camera found. Connect one, then press Retry.");
        emit changed();
        return;
    }

    const QString wanted = ids.contains(m_cameraId) ? m_cameraId
                                                    : QString::fromLatin1(QMediaDevices::defaultVideoInput().id().toBase64());
    m_cameras = cameras;
    m_cameraIndex = qMax(0, ids.indexOf(wanted));
    m_cameraId = ids[m_cameraIndex];
    emit devicesChanged();
    activateCamera();
}

void Backend::activateCamera() {
    if (!m_activateHardware)
        return;
    releaseCamera();
    m_state = QStringLiteral("starting");
    m_message.clear();
    emit changed();

    QCameraDevice selected;
    for (const QCameraDevice &device : QMediaDevices::videoInputs())
        if (QString::fromLatin1(device.id().toBase64()) == m_cameraId)
            selected = device;
    if (selected.isNull()) {
        failed(tr("That camera is no longer connected."));
        return;
    }

    m_camera = new QCamera(selected, this);
    const QCameraFormat format = chooseFormat(selected);
    if (!format.isNull()) {
        m_camera->setCameraFormat(format);
        m_formatLabel = tr("%1 × %2 · %3 fps")
                            .arg(format.resolution().width())
                            .arg(format.resolution().height())
                            .arg(format.maxFrameRate(), 0, 'f', format.maxFrameRate() == int(format.maxFrameRate()) ? 0 : 1);
    } else {
        m_formatLabel = tr("No video format");
    }

    m_capture.setCamera(m_camera);

    connect(m_camera, &QCamera::activeChanged, this, [this] {
        if (!m_camera)
            return;
        m_state = m_camera->isActive() ? QStringLiteral("ready") : QStringLiteral("starting");
        if (m_camera->isActive()) {
            m_message.clear();
            if (m_persist) {
                m_settings.setValue("camera/id", m_cameraId);
                m_settings.setValue("camera/label", m_camera->cameraDevice().description());
            }
        }
        emit changed();
    });
    connect(m_camera, &QCamera::errorOccurred, this, [this](QCamera::Error, const QString &error) {
        failed(tr("Camera: %1").arg(error));
    });
    m_camera->start();
    emit changed();
}

void Backend::releaseCamera() {
    if (m_recorder && m_recorder->recorderState() != QMediaRecorder::StoppedState)
        m_recorder->stop();
    if (m_image) {
        m_image->disconnect(this);
        m_capture.setImageCapture(nullptr);
        delete m_image;
        m_image = nullptr;
    }
    if (m_recorder) {
        m_recorder->disconnect(this);
        m_capture.setRecorder(nullptr);
        delete m_recorder;
        m_recorder = nullptr;
    }
    if (m_camera) {
        m_camera->disconnect(this);
        m_camera->stop();
        m_capture.setCamera(nullptr);
        delete m_camera;
        m_camera = nullptr;
    }
    if (m_audio) {
        m_capture.setAudioInput(nullptr);
        delete m_audio;
        m_audio = nullptr;
    }
}

void Backend::failed(const QString &message) {
    m_state = QStringLiteral("unavailable");
    m_message = message;
    emit changed();
}

void Backend::note(const QString &message) {
    m_message = message;
    emit changed();
}

bool Backend::ensureFolder(const QString &folder) {
    if (QDir().mkpath(folder))
        return true;
    note(tr("Can't write to %1.").arg(folder));
    return false;
}

void Backend::selectCamera(int index) {
    if (index < 0 || index >= m_cameras.size() || recording())
        return;
    m_cameraIndex = index;
    m_cameraId = m_cameras[index].toMap().value("id").toString();
    if (m_persist)
        m_settings.setValue("camera/id", m_cameraId);
    emit devicesChanged();
    activateCamera();
}

void Backend::setMode(const QString &mode) {
    if (recording() || m_countdownLeft > 0)
        return;
    const QString wanted = mode == QLatin1String("video") ? QStringLiteral("video") : QStringLiteral("photo");
    if (m_mode == wanted)
        return;
    m_mode = wanted;
    if (m_persist)
        m_settings.setValue("camera/mode", m_mode);
    emit modeChanged();
}

void Backend::setMirror(bool value) {
    if (m_mirror == value)
        return;
    m_mirror = value;
    if (m_persist)
        m_settings.setValue("camera/mirror", m_mirror);
    emit mirrorChanged();
}

void Backend::setSound(bool value) {
    if (m_sound == value)
        return;
    m_sound = value;
    if (m_persist)
        m_settings.setValue("camera/sound", m_sound);
    if (m_capture.camera())
        applyAudioInput();
    emit soundChanged();
}

void Backend::cycleDelay() {
    m_delay = m_delay == 0 ? 3 : m_delay == 3 ? 10 : 0;
    if (m_persist)
        m_settings.setValue("camera/delay", m_delay);
    emit delayChanged();
}

void Backend::setupCapture() {
    // Both are rebuilt with the camera, so a source change never leaves a
    // recorder pointed at the camera that left.
    if (!m_camera)
        return;
    if (!m_image) {
        m_image = new QImageCapture(this);
        m_image->setFileFormat(QImageCapture::JPEG);
        m_image->setQuality(QImageCapture::VeryHighQuality);
        m_capture.setImageCapture(m_image);
        connect(m_image, &QImageCapture::imageSaved, this, [this](int, const QString &path) {
            m_lastPath = path;
            m_lastKind = QStringLiteral("photo");
            m_message.clear();
            emit saved();
            emit changed();
        });
        connect(m_image, &QImageCapture::errorOccurred, this, [this](int, QImageCapture::Error, const QString &error) {
            note(tr("Photo: %1").arg(error));
        });
    }
    if (!m_recorder) {
        m_recorder = new QMediaRecorder(this);
        QMediaFormat format;
        format.setFileFormat(QMediaFormat::MPEG4);
        format.setVideoCodec(QMediaFormat::VideoCodec::H264);
        if (m_sound)
            format.setAudioCodec(QMediaFormat::AudioCodec::AAC);
        m_recorder->setMediaFormat(format);
        m_recorder->setQuality(QMediaRecorder::HighQuality);
        m_capture.setRecorder(m_recorder);
        applyAudioInput();
        connect(m_recorder, &QMediaRecorder::recorderStateChanged, this, [this](QMediaRecorder::RecorderState state) {
            if (state == QMediaRecorder::StoppedState && m_stopping) {
                m_stopping = false;
                const QString savedPath = m_recorder->actualLocation().toLocalFile();
                if (!savedPath.isEmpty()) {
                    m_lastPath = savedPath;
                    m_lastKind = QStringLiteral("video");
                    m_message.clear();
                    emit saved();
                }
                m_elapsed = 0;
                emit elapsedChanged();
            }
            emit recordingChanged();
            emit changed();
        });
        connect(m_recorder, &QMediaRecorder::durationChanged, this, [this](qint64 ms) {
            m_elapsed = ms / 1000.0;
            emit elapsedChanged();
        });
        connect(m_recorder, &QMediaRecorder::errorOccurred, this, [this](QMediaRecorder::Error, const QString &error) {
            if (m_recorder && m_recorder->recorderState() != QMediaRecorder::StoppedState) {
                m_stopping = false;
                m_recorder->stop();
            }
            note(tr("Video: %1").arg(error));
        });
    }
}

void Backend::applyAudioInput() {
    if (m_audio) {
        m_capture.setAudioInput(nullptr);
        delete m_audio;
        m_audio = nullptr;
    }
    if (!m_sound)
        return;
    const QAudioDevice device = QMediaDevices::defaultAudioInput();
    if (device.isNull())
        return;
    m_audio = new QAudioInput(device, this);
    m_capture.setAudioInput(m_audio);
}

void Backend::takePhoto() {
    setupCapture();
    if (!m_image || !ready()) {
        note(tr("The camera isn't ready to take a picture yet."));
        return;
    }
    if (!ensureFolder(m_photoRoot))
        return;
    const QString path = freeName(m_photoRoot, "IMG", ".jpg", QDateTime::currentDateTime());
    emit flashed();
    if (m_image->captureToFile(path) < 0)
        note(tr("Photo: %1").arg(m_image->errorString()));
}

void Backend::startRecording() {
    setupCapture();
    if (!m_recorder || !ready()) {
        note(tr("The camera isn't ready to record yet."));
        return;
    }
    if (!ensureFolder(m_videoRoot))
        return;
    const QString path = freeName(m_videoRoot, "VID", ".mp4", QDateTime::currentDateTime());
    m_recorder->setOutputLocation(QUrl::fromLocalFile(path));
    m_stopping = false;
    m_recorder->record();
    emit recordingChanged();
    emit changed();
}

void Backend::stopRecording() {
    if (!m_recorder || m_recorder->recorderState() == QMediaRecorder::StoppedState)
        return;
    m_stopping = true;
    m_recorder->stop();
}

void Backend::shutter() {
    if (recording()) {
        stopRecording();
        return;
    }
    if (m_countdownLeft > 0) {
        cancelCountdown();
        return;
    }
    if (!ready()) {
        note(tr("No camera yet. Connect one, then press Retry."));
        return;
    }
    // The timer is for getting into the picture, so a clip starts at once.
    if (m_mode == QLatin1String("video")) {
        startRecording();
        return;
    }
    if (m_delay <= 0) {
        takePhoto();
        return;
    }
    m_countdownLeft = m_delay;
    emit countdownChanged();
    m_countdown.start();
}

void Backend::cancelCountdown() {
    if (m_countdownLeft == 0)
        return;
    m_countdown.stop();
    m_countdownLeft = 0;
    emit countdownChanged();
}

void Backend::openLast() {
    const QString path = m_lastPath.isEmpty() ? (m_mode == QLatin1String("video") ? m_videoRoot : m_photoRoot) : m_lastPath;
    if (!QFileInfo::exists(path)) {
        note(tr("Nothing saved there yet."));
        return;
    }
    QDesktopServices::openUrl(QUrl::fromLocalFile(path));
}

void Backend::retry() {
    if (m_activateHardware)
        refreshDevices();
    else
        note(tr("No camera found. Connect one, then press Retry."));
}

void Backend::retranslate() {
    if (!m_formatLabel.isEmpty() && m_camera) {
        const QCameraFormat format = m_camera->cameraFormat();
        if (!format.isNull())
            m_formatLabel = tr("%1 × %2 · %3 fps")
                                .arg(format.resolution().width())
                                .arg(format.resolution().height())
                                .arg(format.maxFrameRate(), 0, 'f', format.maxFrameRate() == int(format.maxFrameRate()) ? 0 : 1);
    }
    emit changed();
}
