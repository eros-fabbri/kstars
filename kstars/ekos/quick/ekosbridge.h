/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#pragma once

#include "modulebridges.h"
#include "profilebridge.h"

#include <QImage>
#include <QPointer>
#include <QQuickImageProvider>
#include <QStringList>

namespace Ekos
{
class Manager;
}

namespace EkosQuick
{

/**
 * @brief EkosBridge exposes Ekos to the QML user interface as the "ekos" context property.
 *
 * It drives Ekos::Manager without showing its window: profiles, starting and stopping INDI, connecting
 * the devices and the log, plus one bridge for each module (mount, capture, align, guide, focus and
 * scheduler), the profile editor and the
 * revision of the latest captured image, which QML shows from "image://ekos/preview/<revision>".
 */
class EkosBridge : public QObject
{
        Q_OBJECT
        Q_PROPERTY(QStringList profiles READ profiles NOTIFY profilesChanged)
        Q_PROPERTY(QString currentProfile READ currentProfile WRITE setCurrentProfile NOTIFY profilesChanged)
        Q_PROPERTY(Status indiStatus READ indiStatus NOTIFY statusChanged)
        Q_PROPERTY(Status ekosStatus READ ekosStatus NOTIFY statusChanged)
        Q_PROPERTY(bool running READ running NOTIFY statusChanged)
        Q_PROPERTY(QStringList log READ log NOTIFY logChanged)
        Q_PROPERTY(int previewRevision READ previewRevision NOTIFY previewChanged)
        Q_PROPERTY(EkosQuick::MountBridge *mount READ mount CONSTANT)
        Q_PROPERTY(EkosQuick::CaptureBridge *capture READ capture CONSTANT)
        Q_PROPERTY(EkosQuick::AlignBridge *align READ align CONSTANT)
        Q_PROPERTY(EkosQuick::GuideBridge *guide READ guide CONSTANT)
        Q_PROPERTY(EkosQuick::FocusBridge *focus READ focus CONSTANT)
        Q_PROPERTY(EkosQuick::SchedulerBridge *scheduler READ scheduler CONSTANT)
        Q_PROPERTY(EkosQuick::ProfileBridge *profileEditor READ profileEditor CONSTANT)
        Q_PROPERTY(bool standalone READ standalone CONSTANT)

    public:
        /** Same values as Ekos::CommunicationStatus. */
        enum Status
        {
            Idle,
            Pending,
            Success,
            Error
        };
        Q_ENUM(Status)

        explicit EkosBridge(QObject *parent = nullptr);

        QStringList profiles() const;
        QString currentProfile() const;
        void setCurrentProfile(const QString &profile);
        Status indiStatus() const;
        Status ekosStatus() const;
        bool running() const
        {
            return ekosStatus() == Success;
        }
        QStringList log() const;
        /** 0 until Ekos receives its first image. */
        int previewRevision() const
        {
            return m_PreviewRevision;
        }
        /** The latest image Ekos received, stretched for display. Null before the first image. */
        QImage previewImage() const;

        MountBridge *mount() const
        {
            return m_Mount;
        }
        CaptureBridge *capture() const
        {
            return m_Capture;
        }
        AlignBridge *align() const
        {
            return m_Align;
        }
        GuideBridge *guide() const
        {
            return m_Guide;
        }
        FocusBridge *focus() const
        {
            return m_Focus;
        }
        SchedulerBridge *scheduler() const
        {
            return m_Scheduler;
        }
        ProfileBridge *profileEditor() const
        {
            return m_Profiles;
        }
        /** True when KStars runs this interface alone, with its sky map window hidden. */
        bool standalone() const;

        /** Starts INDI and the drivers of the current profile. */
        Q_INVOKABLE void start();
        /** Stops the drivers and INDI. */
        Q_INVOKABLE void stop();
        Q_INVOKABLE void connectDevices();
        Q_INVOKABLE void disconnectDevices();
        /** Opens the classic Ekos window, for the settings this interface does not have yet. */
        Q_INVOKABLE void showClassicEkos();
        /** Opens the KStars sky map window. */
        Q_INVOKABLE void showSkyMap();

    Q_SIGNALS:
        void profilesChanged();
        void statusChanged();
        void logChanged();
        void previewChanged();

    private:
        Ekos::Manager *manager() const;
        void attachModules();

        QPointer<Ekos::Manager> m_Manager;
        MountBridge *m_Mount {nullptr};
        CaptureBridge *m_Capture {nullptr};
        AlignBridge *m_Align {nullptr};
        GuideBridge *m_Guide {nullptr};
        FocusBridge *m_Focus {nullptr};
        SchedulerBridge *m_Scheduler {nullptr};
        ProfileBridge *m_Profiles {nullptr};
        int m_PreviewRevision {0};
};

/** Serves the latest Ekos image to QML as "image://ekos/preview/<revision>". */
class PreviewImageProvider : public QQuickImageProvider
{
    public:
        explicit PreviewImageProvider(EkosBridge *bridge);

        QImage requestImage(const QString &id, QSize *size, const QSize &requestedSize) override;

    private:
        QPointer<EkosBridge> m_Bridge;
};

}
