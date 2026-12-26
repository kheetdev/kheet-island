#include "islandfont.h"

#include <QApplication>
#include <QFontDatabase>
#include <QImage>
#include <QPainter>
#include <QQmlComponent>
#include <QQmlEngine>
#include <QQuickItem>
#include <QQuickWindow>
#include <QTest>

class TestIslandFont : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void switchesTextOnScreen()
    {
        const QString theirs = QApplication::font().family();
        IslandFont island;
        QCOMPARE(QApplication::font().family(), QStringLiteral("Inter"));

        QQmlEngine engine;
        QQmlComponent component(&engine);
        component.setData("import QtQuick; Window { property bool big; property alias text: a; property alias mono: b;"
                          "Text { id: a; text: 'a'; font.pixelSize: big ? 20 : 10; font.weight: Font.DemiBold }"
                          "Text { id: b; text: 'b'; font.family: 'Chosen' } }", QUrl());
        QScopedPointer<QObject> window(component.create());
        QVERIFY2(window, qPrintable(component.errorString()));
        const auto font = [&](const char *name) { return window->property(name).value<QQuickItem *>()->property("font").value<QFont>(); };
        QCOMPARE(font("text").family(), QStringLiteral("Inter"));

        island.setSystem(true);
        QCOMPARE(QApplication::font().family(), theirs);
        QCOMPARE(font("text").family(), theirs);
        QCOMPARE(font("text").weight(), QFont::DemiBold);
        QCOMPARE(font("mono").family(), QStringLiteral("Chosen"));
        // Bindings on the rest of the font still work.
        window->setProperty("big", true);
        QCOMPARE(font("text").pixelSize(), 20);

        // The user picks another system font: followed now, and remembered under Inter.
        QApplication::setFont(QFont(QStringLiteral("Another")));
        QTRY_COMPARE(font("text").family(), QStringLiteral("Another"));
        island.setSystem(false);
        QCOMPARE(font("text").family(), QStringLiteral("Inter"));
        QApplication::setFont(QFont(QStringLiteral("Third")));
        QTRY_COMPARE(QApplication::font().family(), QStringLiteral("Inter"));
        island.setSystem(true);
        QCOMPARE(font("text").family(), QStringLiteral("Third"));
    }

    // What shipped broken: Inter has no Arabic glyphs, and with no other family in the chain an
    // Arabic run drew nothing at all - not boxes, nothing - so every label in an Arabic interface
    // was blank. Two things have to be true, and setting the family name proves neither.
    void drawsArabic()
    {
        // The binary carries the same font resources the app does, so this also fails if the qrc
        // path in IslandFont and the file it names ever drift apart.
        IslandFont island;
        const QStringList families = QApplication::font().families();
        QVERIFY2(families.contains(QStringLiteral("Inter")), qPrintable(families.join(", ")));
        QVERIFY2(families.contains(QStringLiteral("Noto Sans Arabic")), qPrintable(families.join(", ")));
        // Inter first: it draws the Latin, and Qt takes the next family for the Arabic.
        QCOMPARE(families.first(), QStringLiteral("Inter"));

        // The face really covers Arabic, rather than merely being called Arabic, and the name in
        // the chain is the family the bundled file registers - not a system font that happens to
        // share the name.
        QVERIFY(QFontDatabase::writingSystems(QStringLiteral("Noto Sans Arabic"))
                    .contains(QFontDatabase::Arabic));
        const QStringList arabicFaces = QFontDatabase::applicationFontFamilies(
            QFontDatabase::addApplicationFont(QStringLiteral(":/data/fonts/NotoSansArabic-Regular.ttf")));
        QVERIFY2(arabicFaces.contains(QStringLiteral("Noto Sans Arabic")),
                 qPrintable(arabicFaces.join(", ")));

        // And an Arabic run puts ink on the page. Counting pixels is the only way to tell "the
        // family is set" from "there are glyphs": the first is what we shipped, the second is what
        // the interface needs.
        const auto ink = [](const QFont &font, const QString &text) {
            QImage image(220, 60, QImage::Format_ARGB32_Premultiplied);
            image.fill(Qt::white);
            QPainter painter(&image);
            painter.setFont(font);
            painter.drawText(QRect(0, 0, 220, 60), Qt::AlignCenter, text);
            painter.end();
            int drawn = 0;
            for (int y = 0; y < image.height(); ++y) {
                for (int x = 0; x < image.width(); ++x) {
                    if (qGray(image.pixel(x, y)) < 250)
                        ++drawn;
                }
            }
            return drawn;
        };
        const QFont appFont = QApplication::font();
        QVERIFY2(ink(appFont, QStringLiteral("\u0631\u062c\u0628 \u0661\u0664\u0664\u0668")) > 20,
                 "the Arabic date drew nothing");
        QVERIFY2(ink(appFont, QStringLiteral("Rajab")) > 20, "the Latin drew nothing");
    }
};

QTEST_MAIN(TestIslandFont)
#include "tst_islandfont.moc"
