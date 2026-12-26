#include "islandfont.h"

#include <QApplication>
#include <QEvent>
#include <QFontDatabase>
#include <QQuickItem>
#include <QQuickWindow>

namespace
{
const QString kInter = QStringLiteral("Inter");
// The Arabic face that draws the interface when the machine has one. IBM Plex Sans Arabic is made
// for interfaces and its x-height sits within 5% of Inter's, so Arabic and Latin lines look the
// same size; Noto Sans Arabic, which we ship, has an x-height about a third smaller and a line box
// about three quarters taller at the same pixel size, which is why the Arabic read small and
// crowded in fixed-height rows. It stays in the chain, after Plex, so a machine with no Arabic
// fonts at all still draws Arabic.
const QString kArabicUi = QStringLiteral("IBM Plex Sans Arabic");
// Inter has no Arabic glyphs at all. Without a family that has them in the chain, an Arabic run
// comes out blank rather than as boxes, which is how the first release shipped. The face is built
// in for the same reason Inter is: the app cannot assume the machine has an Arabic font.
const QString kArabic = QStringLiteral("Noto Sans Arabic");

// Text takes the app's font when it is made and keeps it, so text on screen is told by hand. Text
// with a family of its own choice is left alone.
void refit(QQuickItem *item, const QString &from, const QFont &to)
{
    const QVariant value = item->property("font");
    if (value.metaType() == QMetaType::fromType<QFont>()) {
        QFont font = value.value<QFont>();
        if (font.family() == from) {
            font.setFamilies(to.families());
            item->setProperty("font", font);
        }
    }
    const auto children = item->childItems();
    for (QQuickItem *child : children)
        refit(child, from, to);
}
}

IslandFont::IslandFont(QObject *parent)
    : QObject(parent)
    , m_theirs(QApplication::font())
    , m_family(m_theirs.family())
{
    for (const char *weight : {"Light", "Regular", "Medium", "SemiBold", "Bold"})
        QFontDatabase::addApplicationFont(QStringLiteral(":/data/fonts/Inter-%1.ttf").arg(QLatin1String(weight)));
    QFontDatabase::addApplicationFont(QStringLiteral(":/data/fonts/NotoSansArabic-Regular.ttf"));
    qApp->installEventFilter(this);
    apply();
}

void IslandFont::setSystem(bool on)
{
    if (on == m_system)
        return;
    m_system = on;
    apply();
    Q_EMIT systemChanged();
}

// Some platform themes (qt6ct) set their own font shortly after the start, and Plasma when the user picks another.
bool IslandFont::eventFilter(QObject *watched, QEvent *event)
{
    if (watched == qApp && event->type() == QEvent::ApplicationFontChange) {
        const QFont font = QApplication::font();
        if (font.family() != kInter && font != m_theirs) {
            m_theirs = font;
            apply();
        }
    }
    return false;
}

void IslandFont::apply()
{
    QFont font = m_theirs;
    if (!m_system) {
        // Inter draws the Latin, then an interface-grade Arabic face if the machine has one, then
        // the Noto Sans Arabic we ship, then the system's font. Order matters: Qt takes the first
        // family that has the character.
        font.setFamilies({kInter, kArabicUi, kArabic, m_theirs.family()});
        font.setWeight(QFont::Normal);
        // A style name such as "Regular" would win over the weights the interface asks for.
        font.setStyleName(QString());
    }
    if (font != QApplication::font())
        QApplication::setFont(font);
    if (font.family() == m_family)
        return;
    const auto windows = QGuiApplication::allWindows();
    for (QWindow *window : windows) {
        if (auto *quick = qobject_cast<QQuickWindow *>(window))
            refit(quick->contentItem(), m_family, font);
    }
    m_family = font.family();
}
