#pragma once

#include <QObject>
#include <qqmlintegration.h>

// Owns ~/.config/dynamic-island.conf, which may hold secret calendar links, so it is kept private (0600).
class AppConfig : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(QString path READ path CONSTANT)
    Q_PROPERTY(bool autostart READ autostart WRITE setAutostart NOTIFY autostartChanged)

public:
    explicit AppConfig(QObject *parent = nullptr);
    explicit AppConfig(const QString &path, QObject *parent = nullptr);

    QString path() const { return m_path; }
    bool autostart() const;
    void setAutostart(bool on);

    static QString defaultPath();
    static QString autostartPath();

    // The settings file the older dynamic-island app wrote to, at the same place ours used to be.
    static QString olderPath();

    // Copies an older app's settings into ours, once, the first time we run. Everything except the
    // general group: that is where the language, the Hijri switch and the digits live, the older
    // app had none of them, and inheriting a leftover "language=en" is how an Arabic-first install
    // came up in English with no Hijri date.
    static void migrateFromOlderApp();

Q_SIGNALS:
    void autostartChanged();

private:
    QString m_path;
};
