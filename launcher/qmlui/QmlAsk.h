// SPDX-License-Identifier: GPL-3.0-only
// [prism-fork] Perguntas do motor na interface nova (objeto "Ask" no QML, caixa AskBox.qml).
// O motor espera a resposta (igual a um diálogo modal): ask()/pick() rodam um laço de eventos até o QML responder.
#pragma once

#include <QObject>
#include <QStringList>
#include <QVariantList>

class QmlAsk : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool open READ open NOTIFY changed)
    Q_PROPERTY(QString mode READ mode NOTIFY changed)  // "ask" (botões) | "pick" (lista de marcar)
    Q_PROPERTY(QString title READ title NOTIFY changed)
    Q_PROPERTY(QString text READ text NOTIFY changed)
    Q_PROPERTY(QStringList buttons READ buttons NOTIFY changed)
    Q_PROPERTY(QVariantList items READ items NOTIFY changed)  // [{label, detail}]
   public:
    explicit QmlAsk(QObject* parent = nullptr);
    void install();  // liga os ganchos do motor

    bool open() const { return m_open; }
    QString mode() const { return m_mode; }
    QString title() const { return m_title; }
    QString text() const { return m_text; }
    QStringList buttons() const { return m_buttons; }
    QVariantList items() const { return m_items; }

    int ask(const QString& title, const QString& text, const QStringList& buttons);
    bool pick(const QString& title, const QString& text, const QStringList& items, QStringList& chosen);

    Q_INVOKABLE void testPick();  // só com PRISMFORK_TEST_STEPS: abre uma lista de exemplo (prints de teste)
    Q_INVOKABLE void answer(int button);                       // modo ask (-1 = fechou)
    Q_INVOKABLE void answerPick(bool ok, const QVariantList& checkedRows);  // modo pick

   signals:
    void changed();
    void answered();

   private:
    bool m_open = false;
    QString m_mode, m_title, m_text;
    QStringList m_buttons, m_rawItems;
    QVariantList m_items;
    int m_answer = -1;
    bool m_pickOk = false;
    QStringList m_chosen;
};
