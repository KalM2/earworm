// earworm — a smart audiobook player for the desktop.

#include <QApplication>
#include <QFont>
#include <QFontDatabase>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QUrl>

#include "backend.h"
#include "iconprovider.h"
#include "theme.h"
#include "translator.h"

int main(int argc, char *argv[]) {
    QApplication app(argc, argv);
    app.setApplicationName("earworm");
    app.setApplicationVersion("0.1.0");

    if (QFontDatabase::addApplicationFont(":/fonts/Inter-Variable.ttf") < 0
        || QFontDatabase::addApplicationFont(":/fonts/Syne-Variable.ttf") < 0) {
        qFatal("Unable to load Earworm's bundled fonts");
    }

    // Matches the window to earworm.desktop, so the compositor (Wayland app_id)
    // and the launcher pick up the installed icon.
    app.setDesktopFileName("earworm");
    app.setWindowIcon(QIcon::fromTheme("earworm"));

    QQuickStyle::setStyle("Material");

    // Installed before anything is translated, and every qsTr() binding is
    // re-evaluated when the Omarchy language changes.
    Translator translator;
    app.installTranslator(&translator);

    Theme theme;
    Backend backend;

    auto applyThemeFont = [&app, &theme] {
        QFont appFont(theme.uiFontFamily());
        appFont.setStyleHint(QFont::SansSerif);
        app.setFont(appFont);
    };
    applyThemeFont();
    QObject::connect(&theme, &Theme::changed, &app, applyThemeFont);

    QQmlApplicationEngine engine;
    engine.addImageProvider("earworm-icons", new SvgIconProvider);
    QObject::connect(&translator, &Translator::changed, &engine, &QQmlEngine::retranslate);
    engine.rootContext()->setContextProperty("translator", &translator);
    engine.rootContext()->setContextProperty("theme", &theme);
    engine.rootContext()->setContextProperty("backend", &backend);
    engine.load(QUrl("qrc:/Main.qml"));
    if (engine.rootObjects().isEmpty())
        return 1;

    return app.exec();
}
