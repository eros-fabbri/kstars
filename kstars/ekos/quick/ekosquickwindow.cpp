/*
    SPDX-FileCopyrightText: 2026 Eros Fabbri

    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "ekosquickwindow.h"

#include "ekosbridge.h"
#include "kstars.h"

#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickWindow>
#include <QtQml>

#include <ekos_debug.h>

namespace EkosQuick
{

Window *Window::s_Instance = nullptr;

void Window::show()
{
    if (s_Instance == nullptr)
    {
        // Owned by KStars, so it is deleted with the main window, before QApplication.
        s_Instance = new Window(KStars::Instance());
    }

    // Without its user interface the window is useless: drop it, so the next request tries again.
    if (s_Instance->m_Window.isNull())
    {
        delete s_Instance;
        return;
    }

    s_Instance->raise();
}

void Window::release()
{
    delete s_Instance;
}

Window::Window(QObject *parent) : QObject(parent)
{
    static bool typesRegistered = false;
    if (!typesRegistered)
    {
        const char *uri = "org.kde.kstars.ekosquick";
        const QString reason = QStringLiteral("Provided by Ekos");
        qmlRegisterUncreatableType<EkosBridge>(uri, 1, 0, "EkosBridge", reason);
        qmlRegisterUncreatableType<ModuleBridge>(uri, 1, 0, "ModuleBridge", reason);
        qmlRegisterUncreatableType<MountBridge>(uri, 1, 0, "MountBridge", reason);
        qmlRegisterUncreatableType<CaptureBridge>(uri, 1, 0, "CaptureBridge", reason);
        qmlRegisterUncreatableType<AlignBridge>(uri, 1, 0, "AlignBridge", reason);
        qmlRegisterUncreatableType<GuideBridge>(uri, 1, 0, "GuideBridge", reason);
        typesRegistered = true;
    }

    m_Bridge = new EkosBridge(this);
    m_Engine = new QQmlApplicationEngine(this);
    // The engine takes ownership of the provider.
    m_Engine->addImageProvider(QStringLiteral("ekos"), new PreviewImageProvider(m_Bridge));
    m_Engine->rootContext()->setContextProperty(QStringLiteral("ekos"), m_Bridge);
    m_Engine->load(QUrl(QStringLiteral("qrc:/qml/ekosquick/Main.qml")));

    if (m_Engine->rootObjects().isEmpty())
    {
        qCWarning(KSTARS_EKOS) << "Ekos Quick: failed to load its user interface.";
        return;
    }

    m_Window = qobject_cast<QQuickWindow *>(m_Engine->rootObjects().constFirst());
}

Window::~Window()
{
    // Delete the user interface before the bridges it uses.
    delete m_Engine;
    m_Engine = nullptr;
    s_Instance = nullptr;
}

void Window::raise()
{
    if (m_Window.isNull())
        return;

    m_Window->show();
    m_Window->raise();
    m_Window->requestActivate();
}

}
