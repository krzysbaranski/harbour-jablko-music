#ifndef NATIVEWINDOWHOST_H
#define NATIVEWINDOWHOST_H

#include <QObject>
#include <QPointer>
#include <QString>

class QWindow;
class QQuickView;

class NativeWindowHost : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QWindow *nativeWindow READ nativeWindow CONSTANT)
    Q_PROPERTY(QString profilePath READ profilePath CONSTANT)

public:
    explicit NativeWindowHost(QQuickView *chromeView, const QString &profilePath, QObject *parent = nullptr);
    ~NativeWindowHost() override;

    QWindow *nativeWindow() const;
    QString profilePath() const;

    void showWindows();
    Q_INVOKABLE void prepareUserJs() const;

Q_SIGNALS:
    void closing();

protected:
    bool eventFilter(QObject *watched, QEvent *event) override;

private:
    void bootstrapNativeSurface();
    void applyWaylandWindowProperties();

    QPointer<QQuickView> m_chromeView;
    QWindow *m_nativeWindow = nullptr;
    QString m_profilePath;
    bool m_nativeInitialized = false;
    bool m_closing = false;
};

#endif // NATIVEWINDOWHOST_H
