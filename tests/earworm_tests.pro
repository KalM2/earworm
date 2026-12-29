QT += core gui quick quickcontrols2 widgets testlib multimedia svg
linux: QT += dbus
CONFIG += c++17 testcase
TARGET = earworm_tests
TEMPLATE = app

INCLUDEPATH += ../src

HEADERS += ../src/backend.h ../src/theme.h ../src/iconprovider.h ../src/translator.h ../src/book.h \
    ../src/library.h ../src/player.h ../src/sleeptimer.h ../src/bookmarkmodel.h \
    ../src/folderpicker.h

SOURCES += earworm_tests.cpp ../src/backend.cpp ../src/theme.cpp ../src/iconprovider.cpp ../src/translator.cpp \
    ../src/book.cpp ../src/library.cpp ../src/player.cpp ../src/sleeptimer.cpp \
    ../src/bookmarkmodel.cpp

linux {
    SOURCES += ../src/folderpicker_portal.cpp
} else {
    SOURCES += ../src/folderpicker_native.cpp
}

RESOURCES += ../src/resources.qrc
