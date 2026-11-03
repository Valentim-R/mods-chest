// SPDX-License-Identifier: GPL-3.0-only
// Interface nova (QML): mostra o progresso de UMA tarefa longa do motor (criar/importar instância,
// copiar, exportar, enviar skin, baixar Java...). Objeto "Tasks" no QML; a tela desenha um cartão
// com barra de progresso em vez do "ProgressDialog" antigo.
#pragma once

#include <QObject>
#include <QPointer>
#include <functional>

#include "tasks/Task.h"

class QmlTasks : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool running READ running NOTIFY changed)
    Q_PROPERTY(bool visible READ visible NOTIFY changed)
    Q_PROPERTY(QString title READ title NOTIFY changed)
    Q_PROPERTY(QString status READ status NOTIFY changed)
    Q_PROPERTY(QString details READ details NOTIFY changed)
    Q_PROPERTY(double progress READ progress NOTIFY changed)  // 0..1, ou -1 = sem total conhecido
    Q_PROPERTY(QString result READ result NOTIFY changed)      // "", "ok", "erro", "cancelado"
    Q_PROPERTY(QString message READ message NOTIFY changed)    // motivo do erro ou aviso final
    Q_PROPERTY(bool canAbort READ canAbort NOTIFY changed)
   public:
    explicit QmlTasks(QObject* parent = nullptr);
    static QmlTasks* instance();

    bool running() const { return m_task != nullptr; }
    bool visible() const { return m_visible; }
    QString title() const { return m_title; }
    QString status() const { return m_status; }
    QString details() const { return m_details; }
    double progress() const { return m_progress; }
    QString result() const { return m_result; }
    QString message() const { return m_message; }
    bool canAbort() const { return m_task && m_task->canAbort(); }

    // Começa a tarefa e mostra o cartão. onDone(ok) roda no fim (antes do cartão mudar pra "pronto").
    // Devolve false se já houver outra tarefa rodando.
    bool run(Task::Ptr task, const QString& title, std::function<void(bool)> onDone = {}, const QString& okMessage = {});

    Q_INVOKABLE void abort();
    Q_INVOKABLE void dismiss();  // fecha o cartão depois de terminado

   signals:
    void changed();
    void finished(bool ok);

   private:
    void end(const QString& result, const QString& message);
    Task::Ptr m_task;
    std::function<void(bool)> m_onDone;
    bool m_visible = false;
    class FriendlyStatus* m_friendly = nullptr;
    QString m_title, m_status, m_details, m_result, m_message, m_okMessage;
    double m_progress = -1;
};
