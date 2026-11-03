// SPDX-License-Identifier: GPL-3.0-only
#include "QmlAsk.h"

#include <QEventLoop>
#include <QFileInfo>
#include <QTimer>

#include "PrismForkHooks.h"

QmlAsk::QmlAsk(QObject* parent) : QObject(parent) {}

void QmlAsk::install()
{
    PrismForkHooks::ask = [this](const QString& t, const QString& x, const QStringList& b) { return ask(t, x, b); };
    PrismForkHooks::pick = [this](const QString& t, const QString& x, const QStringList& i, QStringList& c) { return pick(t, x, i, c); };
}

int QmlAsk::ask(const QString& title, const QString& text, const QStringList& buttons)
{
    if (m_open)  // já tem uma pergunta na tela: não empilha (o motor trata como "fechou")
        return -1;
    m_mode = "ask";
    m_title = title;
    m_text = text;
    m_buttons = buttons;
    m_items.clear();
    m_answer = -1;
    m_open = true;
    emit changed();
    QEventLoop loop;
    connect(this, &QmlAsk::answered, &loop, &QEventLoop::quit);
    loop.exec();
    return m_answer;
}

bool QmlAsk::pick(const QString& title, const QString& text, const QStringList& items, QStringList& chosen)
{
    if (m_open)
        return false;
    m_mode = "pick";
    m_title = title;
    m_text = text;
    m_buttons.clear();
    m_rawItems = items;
    m_items.clear();
    for (const auto& it : items) {
        QFileInfo fi(it);
        QString name = fi.fileName();
        for (const auto* ext : { ".jar", ".zip" })
            if (name.endsWith(ext))
                name.chop(4);
        m_items << QVariantMap{ { "label", name }, { "detail", fi.path() == "." ? QString() : fi.path() } };
    }
    m_pickOk = false;
    m_chosen.clear();
    m_open = true;
    emit changed();
    QEventLoop loop;
    connect(this, &QmlAsk::answered, &loop, &QEventLoop::quit);
    loop.exec();
    chosen = m_chosen;
    return m_pickOk;
}

void QmlAsk::answer(int button)
{
    if (!m_open)
        return;
    m_answer = button;
    m_open = false;
    emit changed();
    emit answered();
}

void QmlAsk::answerPick(bool ok, const QVariantList& checkedRows)
{
    if (!m_open)
        return;
    m_pickOk = ok;
    m_chosen.clear();
    for (const auto& r : checkedRows) {
        int i = r.toInt();
        if (i >= 0 && i < m_rawItems.size())
            m_chosen << m_rawItems[i];
    }
    m_open = false;
    emit changed();
    emit answered();
}

void QmlAsk::testPick()
{
    if (qEnvironmentVariable("PRISMFORK_TEST_STEPS").isEmpty())
        return;
    QTimer::singleShot(0, this, [this] {
        QStringList chosen;
        QStringList items{ "mods/Zoomify-2.14.jar", "mods/Distant Horizons-2.3.0.jar", "mods/ModernUI-3.11.jar",
                           "resourcepacks/Fresh Animations.zip", "shaderpacks/ComplementaryUnbound_r5.4.zip" };
        bool ok = pick(tr("Mods opcionais"),
                       tr("Este modpack tem mods opcionais. Marque os que quer instalar (os outros ficam desligados e dá pra ligar depois)."),
                       items, chosen);
        qDebug() << "QML UI test pick" << ok << chosen;
    });
}
