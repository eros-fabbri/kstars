/*
    SPDX-FileCopyrightText: 2026 KStars developers
    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "livebridge.h"

#include "ekos/capture/camera.h"
#include "ekos/capture/capture.h"
#include "ekos/manager.h"
#include "indi/indicamera.h"
#include "indi/videowg.h"

namespace EkosQuick
{

// While a camera carries this property, the classic stream window stays closed (see CameraProcess).
static const char *const LiveProperty = "ekosQuickLive";

LiveBridge::LiveBridge(QObject *parent) : QObject(parent)
{
}

LiveBridge::~LiveBridge()
{
    if (m_Camera)
        m_Camera->setProperty(LiveProperty, false);
    delete m_Decoder;
}

ISD::Camera *LiveBridge::findCamera() const
{
    auto manager = Ekos::Manager::Instance();
    if (manager == nullptr || manager->captureModule() == nullptr)
        return nullptr;
    auto camera = manager->captureModule()->mainCamera();
    return camera.isNull() ? nullptr : camera->activeCamera();
}

bool LiveBridge::available() const
{
    return m_Camera && m_Camera->hasVideoStream();
}

QString LiveBridge::cameraName() const
{
    return m_Camera ? m_Camera->getDeviceName() : QString();
}

void LiveBridge::refresh()
{
    setCamera(findCamera());
}

void LiveBridge::setCamera(ISD::Camera *camera)
{
    if (camera == m_Camera)
    {
        Q_EMIT availableChanged();
        return;
    }

    if (m_Camera)
    {
        if (m_Active)
            m_Camera->setVideoStreamEnabled(false);
        m_Camera->setProperty(LiveProperty, false);
        disconnect(m_Camera, nullptr, this, nullptr);
    }
    m_Camera = camera;
    setActive(false);

    if (m_Camera)
    {
        connect(m_Camera, &ISD::Camera::videoStreamToggled, this, [this](bool enabled)
        {
            setActive(enabled && m_Camera && m_Camera->property(LiveProperty).toBool());
        });
        // The camera is gone with its driver.
        connect(m_Camera, &QObject::destroyed, this, [this]()
        {
            setActive(false);
            Q_EMIT availableChanged();
        });
    }
    Q_EMIT availableChanged();
}

bool LiveBridge::start()
{
    if (!m_Camera)
        refresh();
    if (!available())
    {
        setError(tr("This camera has no live video in its INDI driver."));
        return false;
    }

    setError(QString());
    if (m_Decoder == nullptr)
    {
        // Decodes JPEG, mono and RGB frames; it is a widget but it is never shown.
        m_Decoder = new VideoWG();
        connect(m_Decoder, &VideoWG::imageChanged, this, &LiveBridge::decoded);
    }
    m_Camera->setProperty(LiveProperty, true);
    connect(m_Camera, &ISD::Camera::showVideoFrame, this, &LiveBridge::frameReceived, Qt::UniqueConnection);

    double seconds = 0;
    if (m_Camera->getStreamExposure(&seconds) && seconds != m_Exposure)
    {
        m_Exposure = seconds;
        Q_EMIT exposureChanged();
    }

    m_Fps = 0;
    m_Clock.invalidate();
    if (!m_Camera->setVideoStreamEnabled(true))
    {
        m_Camera->setProperty(LiveProperty, false);
        setError(tr("The driver did not start the video stream."));
        return false;
    }
    setActive(true);
    return true;
}

void LiveBridge::stop()
{
    if (!m_Camera)
        return;
    m_Camera->setVideoStreamEnabled(false);
    m_Camera->setProperty(LiveProperty, false);
    disconnect(m_Camera, &ISD::Camera::showVideoFrame, this, &LiveBridge::frameReceived);
    setActive(false);
}

void LiveBridge::setExposure(double seconds)
{
    if (!m_Camera || seconds <= 0)
        return;
    if (m_Camera->setStreamExposure(seconds))
    {
        m_Exposure = seconds;
        Q_EMIT exposureChanged();
    }
}

void LiveBridge::setActive(bool active)
{
    if (m_Active == active)
        return;
    m_Active = active;
    Q_EMIT activeChanged();
}

void LiveBridge::setError(const QString &text)
{
    if (m_Error == text)
        return;
    m_Error = text;
    Q_EMIT errorChanged();
}

void LiveBridge::frameReceived(INDI::Property prop, int width, int height)
{
    if (!m_Active || m_Decoder == nullptr || !prop.isValid() || prop.getBLOB() == nullptr)
        return;
    auto blob = prop.getBLOB()->at(0);
    if (blob == nullptr)
        return;
    if (width > 0 && height > 0)
        m_Decoder->setSize(width, height);
    m_Decoder->newFrame(blob);
}

void LiveBridge::decoded(const QSharedPointer<QImage> &frame)
{
    if (frame.isNull() || frame->isNull())
        return;
    m_Image = frame->copy();

    // Frames per second, smoothed so the number can be read.
    if (m_Clock.isValid())
    {
        const qint64 ms = m_Clock.restart();
        if (ms > 0)
            m_Fps = m_Fps <= 0 ? 1000.0 / ms : 0.8 * m_Fps + 0.2 * (1000.0 / ms);
    }
    else
        m_Clock.start();

    ++m_Revision;
    Q_EMIT frameChanged();
}

}
