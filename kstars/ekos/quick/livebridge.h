/*
    SPDX-FileCopyrightText: 2026 KStars developers
    SPDX-License-Identifier: GPL-2.0-or-later
*/

#pragma once

#include <QElapsedTimer>
#include <QImage>
#include <QObject>
#include <QPointer>
#include <QSharedPointer>

#include <indiproperty.h>

class VideoWG;

namespace ISD
{
class Camera;
}

namespace EkosQuick
{

/**
 * @brief The live video stream of the capture camera, for the Ekos Quick window.
 *
 * The INDI driver streams frames (the live view of a DSLR, the video of a planetary camera). They are
 * decoded by a VideoWG that is never shown, the decoder of the classic stream window, and the window
 * itself stays closed while Ekos Quick shows the stream. QML reads the frames from the image provider
 * as "image://ekos/live/<revision>".
 */
class LiveBridge : public QObject
{
        Q_OBJECT
        // A child of "ekos" in Ekos Remote: its own type name, or QtRO mixes it up with the other children.
        Q_CLASSINFO("RemoteObject Type", "LiveBridge")
        Q_PROPERTY(QString name READ name CONSTANT)
        Q_PROPERTY(bool available READ available NOTIFY availableChanged)
        Q_PROPERTY(QString camera READ cameraName NOTIFY availableChanged)
        Q_PROPERTY(bool active READ active NOTIFY activeChanged)
        Q_PROPERTY(int revision READ revision NOTIFY frameChanged)
        Q_PROPERTY(int imageWidth READ imageWidth NOTIFY frameChanged)
        Q_PROPERTY(int imageHeight READ imageHeight NOTIFY frameChanged)
        Q_PROPERTY(double fps READ fps NOTIFY frameChanged)
        Q_PROPERTY(double exposure READ exposure NOTIFY exposureChanged)
        Q_PROPERTY(QString error READ error NOTIFY errorChanged)

    public:
        explicit LiveBridge(QObject *parent = nullptr);
        ~LiveBridge() override;

        QString name() const
        {
            return QStringLiteral("live");
        }
        bool available() const;
        QString cameraName() const;
        bool active() const
        {
            return m_Active;
        }
        int revision() const
        {
            return m_Revision;
        }
        int imageWidth() const
        {
            return m_Image.width();
        }
        int imageHeight() const
        {
            return m_Image.height();
        }
        double fps() const
        {
            return m_Fps;
        }
        double exposure() const
        {
            return m_Exposure;
        }
        QString error() const
        {
            return m_Error;
        }
        QImage image() const
        {
            return m_Image;
        }

        /** Looks again for the capture camera, after Ekos connects or changes train. */
        Q_INVOKABLE void refresh();
        Q_INVOKABLE bool start();
        Q_INVOKABLE void stop();
        /** Exposure of each frame of the stream, in seconds, if the driver lets it change. */
        Q_INVOKABLE void setExposure(double seconds);

    Q_SIGNALS:
        void availableChanged();
        void activeChanged();
        void frameChanged();
        void exposureChanged();
        void errorChanged();

    private:
        ISD::Camera *findCamera() const;
        void setCamera(ISD::Camera *camera);
        void setActive(bool active);
        void setError(const QString &text);
        void frameReceived(INDI::Property prop, int width, int height);
        void decoded(const QSharedPointer<QImage> &frame);

        QPointer<ISD::Camera> m_Camera;
        VideoWG *m_Decoder {nullptr};
        QImage m_Image;
        bool m_Active {false};
        int m_Revision {0};
        double m_Fps {0};
        double m_Exposure {0};
        QString m_Error;
        QElapsedTimer m_Clock;
};

}
