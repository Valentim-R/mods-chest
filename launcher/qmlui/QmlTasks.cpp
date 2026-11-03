// SPDX-License-Identifier: GPL-3.0-only
#include "QmlTasks.h"
#include "FriendlyStatus.h"

static QmlTasks* s_instance = nullptr;

QmlTasks::QmlTasks(QObject* parent) : QObject(parent)
{
    s_instance = this;
}

QmlTasks* QmlTasks::instance()
{
    return s_instance;
}

bool QmlTasks::run(Task::Ptr task, const QString& title, std::function<void(bool)> onDone, const QString& okMessage)
{
    if (!task || m_task)
        return false;
    m_task = task;
    m_onDone = std::move(onDone);
    m_okMessage = okMessage;
    m_visible = true;
    m_title = title;
    m_status = tr("Começando...");
    m_details.clear();
    m_result.clear();
    m_message.clear();
    m_progress = -1;

    auto t = task.get();
    // [prism-fork] frase clara em vez de "Executando tarefa 5 de 5"
    if (!m_friendly) {
        m_friendly = new FriendlyStatus(this);
        connect(m_friendly, &FriendlyStatus::changed, this, [this](const QString& s) {
            if (!m_task || s.isEmpty())
                return;
            m_status = s;
            emit changed();
        });
    }
    m_friendly->watch(t);
    connect(t, &Task::details, this, [this](QString s) {
        m_details = s;
        emit changed();
    });
    connect(t, &Task::progress, this, [this](qint64 cur, qint64 total) {
        m_progress = total > 0 ? qBound(0.0, double(cur) / double(total), 1.0) : -1;
        emit changed();
    });
    connect(t, &Task::abortStatusChanged, this, &QmlTasks::changed);
    connect(t, &Task::succeeded, this, [this, t] {
        auto w = t->warnings();
        end("ok", w.isEmpty() ? m_okMessage : w.join('\n'));
    });
    connect(t, &Task::failed, this, [this](QString reason) { end("erro", reason); });
    connect(t, &Task::aborted, this, [this] { end("cancelado", tr("Cancelado.")); });
    emit changed();
    if (!t->isRunning())
        QMetaObject::invokeMethod(t, &Task::start, Qt::QueuedConnection);
    return true;
}

void QmlTasks::end(const QString& result, const QString& message)
{
    if (!m_task)
        return;
    auto keep = m_task;  // segura até o fim deste método
    m_task->disconnect(this);
    m_task.reset();
    m_result = result;
    m_message = message;
    m_progress = result == "ok" ? 1 : m_progress;
    auto cb = std::move(m_onDone);
    m_onDone = {};
    if (cb)
        cb(result == "ok");
    emit changed();
    emit finished(result == "ok");
}

void QmlTasks::abort()
{
    if (m_task && m_task->canAbort())
        m_task->abort();
}

void QmlTasks::dismiss()
{
    if (m_task)
        return;
    m_visible = false;
    emit changed();
}
