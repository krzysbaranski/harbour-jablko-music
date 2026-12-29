TARGET = harbour-applemusic

CONFIG += sailfishapp

QT += core gui gui-private qml quick

SOURCES += \
    src/main.cpp \
    src/nativewindowhost.cpp

HEADERS += \
    src/nativewindowhost.h

SAILFISHAPP_ICONS = 86x86 108x108 128x128 172x172

OTHER_FILES += \
    harbour-applemusic.desktop \
    rpm/harbour-applemusic.spec \
    qml/harbour-applemusic.qml \
    qml/components/NavBar.qml \
    qml/cover/CoverPage.qml \
    qml/js/apple_music.js \
    qml/js/framescript.js \
    qml/js/storage.js \
    qml/pages/PlayerPage.qml \
    qml/pages/SettingsPage.qml
