// SPDX-License-Identifier: GPL-3.0-only
// [prism-fork] Mensagens de progresso claras pra interface nova.
//
// As tarefas compostas do motor (SequentialTask/ConcurrentTask/NetJob) mostram textos genéricos
// ("Executando tarefa 5 de 5"). O texto útil vem nos sub-passos (sinal stepProgress). Esta classe
// acompanha uma tarefa e entrega sempre a frase mais clara que tiver, em português.
#pragma once

#include <QObject>
#include <QPointer>
#include <QString>

#include "tasks/Task.h"

class FriendlyStatus : public QObject {
    Q_OBJECT
   public:
    explicit FriendlyStatus(QObject* parent = nullptr) : QObject(parent) {}
    // começa a acompanhar (desliga da anterior). Emite changed(texto) quando a frase muda.
    void watch(Task* task);
    QString text() const { return m_text; }

    // tradução direta de uma frase do motor (sem contexto de sub-passos); devolve vazio se for genérica
    static QString translate(const QString& raw, bool* generic = nullptr, QString* counter = nullptr);

   signals:
    void changed(const QString& text);

   private:
    void onStatus(const QString& raw);
    void onStep(const TaskStepProgress& step);
    void publish();

    QPointer<Task> m_task;
    QString m_text;
    QString m_lastStep;  // última frase específica vinda de um sub-passo
    QString m_counter;   // "3 de 8" das tarefas genéricas
    bool m_generic = false;
    bool m_counterIsCount = false;  // "12 de 48 prontos" (vale mostrar) x "etapa 2 de 3" (não)
};
