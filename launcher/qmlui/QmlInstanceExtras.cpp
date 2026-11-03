// SPDX-License-Identifier: GPL-3.0-only
#include "QmlInstanceExtras.h"

#include <QClipboard>
#include <QDir>
#include <QGuiApplication>

#include "Application.h"
#include "BaseInstance.h"
#include "DesktopServices.h"
#include "FileSystem.h"
#include "InstanceList.h"
#include "MessageLevel.h"
#include "launch/LaunchTask.h"
#include "launch/LogModel.h"

QVariant LogLines::data(const QModelIndex& index, int role) const
{
    if (role == Qt::UserRole + 50) {
        auto lvl = static_cast<MessageLevel::Enum>(QIdentityProxyModel::data(index, LogModel::LevelRole).toInt());
        switch (lvl) {
            case MessageLevel::Error:
            case MessageLevel::Fatal:
            case MessageLevel::StdErr:
                return "error";
            case MessageLevel::Warning:
                return "warn";
            case MessageLevel::Launcher:
                return "launcher";
            default:
                return "info";
        }
    }
    return QIdentityProxyModel::data(index, role);
}

QHash<int, QByteArray> LogLines::roleNames() const
{
    return { { Qt::DisplayRole, "line" }, { Qt::UserRole + 50, "level" } };
}

InstanceExtras::InstanceExtras(QObject* parent) : QObject(parent), m_lines(new LogLines(this)) {}

BaseInstance* InstanceExtras::inst() const
{
    return m_id.isEmpty() ? nullptr : APPLICATION->instances()->getInstanceById(m_id);
}

void InstanceExtras::setInstanceId(const QString& id)
{
    if (id == m_id)
        return;
    m_id = id;
    if (m_hooked)
        m_hooked->disconnect(this);
    auto i = inst();
    m_hooked = i;
    if (i) {
        connect(i, &BaseInstance::launchTaskChanged, this, [this](LaunchTask* t) { hookLaunch(t); });
        hookLaunch(i->getLaunchTask());
    } else {
        hookLaunch(nullptr);
    }
    emit instanceChanged();
}

void InstanceExtras::hookLaunch(LaunchTask* task)
{
    // o log continua visível depois que o jogo fecha (até o próximo "Jogar"), igual à tela antiga
    if (!task) {
        if (!m_model) {
            m_lines->setSourceModel(nullptr);
            emit logChanged();
        }
        return;
    }
    m_model = task->getLogModel();
    m_model->suspend(!m_following);
    m_lines->setSourceModel(m_model.get());
    emit logChanged();
}

void InstanceExtras::setFollowing(bool f)
{
    if (f == m_following)
        return;
    m_following = f;
    if (m_model)
        m_model->suspend(!f);
    emit logChanged();
}

QString InstanceExtras::notes() const
{
    auto i = inst();
    return i ? i->notes() : QString();
}

bool InstanceExtras::saveNotes(const QString& text)
{
    auto i = inst();
    if (!i)
        return false;
    i->setNotes(text);
    emit instanceChanged();
    return true;
}

void InstanceExtras::copyLog()
{
    if (m_model)
        QGuiApplication::clipboard()->setText(m_model->toPlainText());
}

void InstanceExtras::clearLog()
{
    if (m_model)
        m_model->clear();
}

void InstanceExtras::openLogsFolder()
{
    if (auto i = inst())
        DesktopServices::openPath(FS::PathCombine(i->gameRoot(), "logs"), true);
}
