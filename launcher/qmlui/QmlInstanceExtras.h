// SPDX-License-Identifier: GPL-3.0-only
// Interface nova (QML): notas e log ao vivo da instância (tipo QML PrismFork.InstanceExtras).
// Notas = BaseInstance::notes(); log = LogModel do LaunchTask (o mesmo que a LogPage antiga mostra).
#pragma once

#include <QIdentityProxyModel>
#include <QPointer>

#include "QObjectPtr.h"

class BaseInstance;
class LaunchTask;
class LogModel;

class LogLines : public QIdentityProxyModel {
    Q_OBJECT
   public:
    using QIdentityProxyModel::QIdentityProxyModel;
    QVariant data(const QModelIndex& index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;
};

class InstanceExtras : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString instanceId READ instanceId WRITE setInstanceId NOTIFY instanceChanged)
    Q_PROPERTY(QString notes READ notes NOTIFY instanceChanged)
    Q_PROPERTY(QObject* log READ log CONSTANT)
    Q_PROPERTY(bool hasLog READ hasLog NOTIFY logChanged)
    Q_PROPERTY(bool following READ following WRITE setFollowing NOTIFY logChanged)
   public:
    explicit InstanceExtras(QObject* parent = nullptr);
    QString instanceId() const { return m_id; }
    void setInstanceId(const QString& id);
    QString notes() const;
    QObject* log() const { return m_lines; }
    bool hasLog() const { return m_lines->sourceModel() != nullptr; }
    bool following() const { return m_following; }
    void setFollowing(bool f);

    Q_INVOKABLE bool saveNotes(const QString& text);
    Q_INVOKABLE void copyLog();
    Q_INVOKABLE void clearLog();
    Q_INVOKABLE void openLogsFolder();

   signals:
    void instanceChanged();
    void logChanged();

   private:
    void hookLaunch(LaunchTask* task);
    BaseInstance* inst() const;
    QString m_id;
    QPointer<BaseInstance> m_hooked;
    shared_qobject_ptr<LogModel> m_model;
    LogLines* m_lines;
    bool m_following = true;
};
