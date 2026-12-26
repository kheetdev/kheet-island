#include "appconfig.h"
#include "plasmasettings.h"

#include <LayerShellQt/Window>
#include <QApplication>
#include <QLocale>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickWindow>
#include <QSettings>

int main(int argc, char *argv[])
{
    // For uninstalling: Plasma's own volume box and popups come back, and nothing starts at login.
    if (argc > 1 && qstrcmp(argv[1], "--restore-plasma") == 0) {
        QCoreApplication app(argc, argv);
        PlasmaSettings plasma;
        plasma.setOsdEnabled(true);
        plasma.setPopupsEnabled(true);
        AppConfig().setAutostart(false);
        return 0;
    }

    // Qt also takes this widget style as the Qt Quick one, and QML fails to load if there is no such
    // Qt Quick style (Darkly, for one).
    const QByteArray style = qgetenv("QT_STYLE_OVERRIDE");
    qunsetenv("QT_STYLE_OVERRIDE");
    // QApplication, not QGuiApplication: the settings window uses the desktop style, which needs QtWidgets.
    QApplication app(argc, argv);
    // KGlobalAccel files the shortcut under this app in System Settings → Shortcuts.
    app.setDesktopFileName(QStringLiteral("dynamic-island"));
    app.setApplicationDisplayName(QStringLiteral("Dynamic Island"));

    // Closing the settings window must not quit the island.
    app.setQuitOnLastWindowClosed(false);

    // The interface speaks Arabic unless another language was picked in Settings. Read here so the
    // first frame is already right: dates, month names and the direction of the layout all follow
    // the default locale. Tr owns the setting afterwards; this only sets the starting point.
    AppConfig::migrateFromOlderApp();
    const QString configPath = AppConfig::defaultPath();
    QString language = QStringLiteral("ar");
    {
        const QSettings saved(configPath, QSettings::IniFormat);
        // Root-level, the way Tr's own Settings element writes it: an INI file has no group that
        // "general/language" can reach, because QSettings treats [General] as the root section.
        language = saved.value(QStringLiteral("language"), language).toString();
    }
    if (language == QLatin1String("system"))
        language = QLocale::system().name().startsWith(QLatin1String("ar"))
                       ? QStringLiteral("ar") : QStringLiteral("en");
    QLocale::setDefault(QLocale(language));
    QGuiApplication::setLayoutDirection(language == QLatin1String("ar") ? Qt::RightToLeft
                                                                       : Qt::LeftToRight);

    QQmlApplicationEngine engine;
    // Where the language setting lives, so Tr can write to the same file as everything else.
    engine.rootContext()->setContextProperty(QStringLiteral("islandConfigPath"), configPath);
    engine.loadFromModule("Island", "Main");
    if (engine.rootObjects().isEmpty())
        return 1;
    // The QML has its style now; apps started from the island should still get the user's.
    if (!style.isEmpty())
        qputenv("QT_STYLE_OVERRIDE", style);

    auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().first());
    auto *layer = LayerShellQt::Window::get(window);
    // KWin maps unknown scopes to a normal window, which Show Desktop hides.
    layer->setScope(QStringLiteral("dock"));
    layer->setLayer(LayerShellQt::Window::LayerTop);
    layer->setAnchors(LayerShellQt::Window::AnchorTop);
    // -1 ignores other docks' reserved space, so a top panel doesn't push the island below it.
    layer->setExclusiveZone(-1);
    layer->setKeyboardInteractivity(LayerShellQt::Window::KeyboardInteractivityNone);
    layer->setMargins({0, 0, 0, 0});
    window->show();

    return app.exec();
}
