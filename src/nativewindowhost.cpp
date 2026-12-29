#include "nativewindowhost.h"

#include <QCoreApplication>
#include <QDir>
#include <QEvent>
#include <QFile>
#include <QGuiApplication>
#include <QOpenGLContext>
#include <QOpenGLFunctions>
#include <QPlatformSurfaceEvent>
#include <QQuickView>
#include <QScreen>
#include <QSurfaceFormat>
#include <QTextStream>
#include <QWindow>
#include <qpa/qplatformnativeinterface.h>

NativeWindowHost::NativeWindowHost(QQuickView *chromeView, const QString &profilePath, QObject *parent)
    : QObject(parent)
    , m_chromeView(chromeView)
    , m_profilePath(profilePath)
{
    prepareUserJs();

    // Create a dedicated native OpenGL ES QWindow for QMozNativeView.
    // Sharing QQuickView's Wayland EGL surface causes EGL_BAD_ACCESS (0x3002).
    m_nativeWindow = new QWindow;
    m_nativeWindow->setSurfaceType(QWindow::OpenGLSurface);

    QSurfaceFormat format;
    format.setRenderableType(QSurfaceFormat::OpenGLES);
    format.setVersion(2, 0);
    format.setRedBufferSize(5);
    format.setGreenBufferSize(6);
    format.setBlueBufferSize(5);
    format.setAlphaBufferSize(0);
    format.setDepthBufferSize(0);
    format.setStencilBufferSize(0);
    m_nativeWindow->setFormat(format);

    if (QScreen *screen = QGuiApplication::primaryScreen()) {
        m_nativeWindow->resize(screen->size());
    }
    m_nativeWindow->setTitle(QStringLiteral("Apple Music"));
    m_nativeWindow->setObjectName(QStringLiteral("WebView"));

    m_nativeWindow->installEventFilter(this);

    if (m_chromeView) {
        m_chromeView->setColor(Qt::transparent);
        m_chromeView->setTransientParent(m_nativeWindow);
        m_chromeView->installEventFilter(this);
    }
}

NativeWindowHost::~NativeWindowHost()
{
    if (m_nativeWindow) {
        m_nativeWindow->removeEventFilter(this);
        delete m_nativeWindow;
        m_nativeWindow = nullptr;
    }
}

QWindow *NativeWindowHost::nativeWindow() const
{
    return m_nativeWindow;
}

QString NativeWindowHost::profilePath() const
{
    return m_profilePath;
}

void NativeWindowHost::showWindows()
{
    if (m_nativeWindow) {
        m_nativeWindow->showFullScreen();
    }
    if (m_chromeView) {
        m_chromeView->showFullScreen();
    }
}

void NativeWindowHost::prepareUserJs() const
{
    if (m_profilePath.isEmpty()) {
        return;
    }
    const QString mozillaDirPath = m_profilePath + QStringLiteral("/.mozilla");
    QDir dir;
    if (!dir.mkpath(mozillaDirPath)) {
        return;
    }
    QFile userJs(mozillaDirPath + QStringLiteral("/user.js"));
    if (userJs.open(QIODevice::WriteOnly | QIODevice::Truncate | QIODevice::Text)) {
        QTextStream out(&userJs);
        out << "// Managed by harbour-applemusic: persistent session & background playback\n";
        out << "user_pref(\"network.cookie.cookieBehavior\", 0);\n";
        out << "user_pref(\"network.cookie.lifetimePolicy\", 0);\n";
        out << "user_pref(\"privacy.clearOnShutdown.cookies\", false);\n";
        out << "user_pref(\"privacy.clearOnShutdown.offlineApps\", false);\n";
        out << "user_pref(\"privacy.clearOnShutdown.sessions\", false);\n";
        out << "user_pref(\"dom.storage.enabled\", true);\n";
        out << "user_pref(\"dom.disable_open_during_load\", false);\n";
        out << "user_pref(\"media.autoplay.default\", 0);\n";
        out << "user_pref(\"media.block-autoplay-until-in-foreground\", false);\n";
        out << "user_pref(\"media.eme.enabled\", true);\n";
        out << "user_pref(\"media.gmp-widevinecdm.enabled\", true);\n";
        out << "user_pref(\"media.gmp-widevinecdm.visible\", true);\n";
        out << "user_pref(\"media.suspend-bkgnd-video.enabled\", false);\n";
        out << "user_pref(\"dom.min_background_timeout_value\", 1000);\n";
        out << "user_pref(\"dom.min_background_timeout_value_without_budget_throttling\", 1000);\n";
        out << "user_pref(\"dom.timeout.enable_budget_timer_throttling\", false);\n";
        out << "user_pref(\"dom.timeout.throttling_delay\", 600000);\n";
        userJs.close();
    }
}

void NativeWindowHost::applyWaylandWindowProperties()
{
    if (!m_nativeWindow || !m_nativeWindow->handle()) {
        return;
    }
    QPlatformNativeInterface *native = QGuiApplication::platformNativeInterface();
    if (!native) {
        return;
    }
    native->setWindowProperty(m_nativeWindow->handle(), QStringLiteral("BACKGROUND_VISIBLE"), false);
    native->setWindowProperty(m_nativeWindow->handle(), QStringLiteral("HAS_CHILD_WINDOWS"), true);
}

void NativeWindowHost::bootstrapNativeSurface()
{
    if (!m_nativeWindow || !m_nativeWindow->isExposed() || m_nativeInitialized) {
        return;
    }
    // Wayland cannot map m_nativeWindow or expose its transient QQuickView child
    // until m_nativeWindow commits an initial EGL buffer.
    QOpenGLContext context;
    context.setFormat(m_nativeWindow->format());
    if (context.create() && context.makeCurrent(m_nativeWindow)) {
        if (QOpenGLFunctions *gl = context.functions()) {
            gl->glClearColor(0.08f, 0.08f, 0.09f, 1.0f);
            gl->glClear(GL_COLOR_BUFFER_BIT);
        }
        context.swapBuffers(m_nativeWindow);
        context.doneCurrent();
        m_nativeInitialized = true;
    } else {
        qWarning("harbour-applemusic: cannot bootstrap native Gecko surface");
    }
}

bool NativeWindowHost::eventFilter(QObject *watched, QEvent *event)
{
    if (watched == m_nativeWindow) {
        if (event->type() == QEvent::PlatformSurface) {
            auto *surfaceEvent = static_cast<QPlatformSurfaceEvent *>(event);
            m_nativeInitialized = false;
            if (surfaceEvent->surfaceEventType() == QPlatformSurfaceEvent::SurfaceCreated) {
                applyWaylandWindowProperties();
            }
        } else if (event->type() == QEvent::Expose) {
            bootstrapNativeSurface();
        }
    }

    if ((watched == m_nativeWindow || watched == m_chromeView)
            && event->type() == QEvent::Close
            && !m_closing) {
        m_closing = true;
        Q_EMIT closing();
        if (m_chromeView) {
            m_chromeView->hide();
        }
        if (m_nativeWindow) {
            m_nativeWindow->hide();
        }
        QCoreApplication::quit();
    }

    return QObject::eventFilter(watched, event);
}
