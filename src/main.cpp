#include <cstdlib>

#include <QDir>
#include <QGuiApplication>
#include <QQmlContext>
#include <QQuickView>
#include <QQuickWindow>
#include <QScopedPointer>
#include <QStandardPaths>

#include <sailfishapp.h>

#include "nativewindowhost.h"

int main(int argc, char *argv[])
{
    setenv("MOZ_DISABLE_CRASH_GUARD", "1", 1);
    setenv("MOZ_WEBGL_PREFER_EGL", "1", 1);

    // Required so the Silica overlay QQuickView composites transparently over
    // the dedicated native QWindow used by QMozNativeView.
    QQuickWindow::setDefaultAlphaBuffer(true);

    QScopedPointer<QGuiApplication> app(SailfishApp::application(argc, argv));
    app->setOrganizationName(QStringLiteral("harbour-applemusic"));
    app->setApplicationName(QStringLiteral("harbour-applemusic"));

    const QString profilePath = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
    QDir().mkpath(profilePath);

    QScopedPointer<QQuickView> view(SailfishApp::createView());
    view->setTitle(QStringLiteral("Apple Music"));

    NativeWindowHost host(view.data(), profilePath);
    view->rootContext()->setContextProperty(QStringLiteral("nativeHost"), &host);
    view->setSource(SailfishApp::pathTo(QStringLiteral("qml/harbour-applemusic.qml")));

    host.showWindows();

    return app->exec();
}
