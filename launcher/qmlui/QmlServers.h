// SPDX-License-Identifier: GPL-3.0-only
// [prism-fork] Servidores da instância (servers.dat) pra aba "Servidores" da interface nova.
// Mesmo formato e mesma lógica da ServersPage antiga (NBT do libnbtplusplus, ping pelo ServerPingTask).
#pragma once

#include <QAbstractListModel>
#include <QPointer>

#include "tasks/ConcurrentTask.h"

class BaseInstance;

class QmlServersModel : public QAbstractListModel {
    Q_OBJECT
    Q_PROPERTY(int count READ count NOTIFY countChanged)
    Q_PROPERTY(bool locked READ locked NOTIFY lockedChanged)  // jogo aberto: o Minecraft regrava o arquivo, não editar
   public:
    enum Roles { NameRole = Qt::UserRole + 500, AddressRole, IconRole, PlayersRole, PingingRole };
    explicit QmlServersModel(QObject* parent = nullptr);

    void setInstance(BaseInstance* inst);
    void setActive(bool on);

    int rowCount(const QModelIndex& parent = {}) const override;
    QVariant data(const QModelIndex& index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;
    int count() const { return static_cast<int>(m_servers.size()); }
    bool locked() const;

    Q_INVOKABLE bool add(const QString& name, const QString& address);
    Q_INVOKABLE bool edit(int row, const QString& name, const QString& address);
    Q_INVOKABLE bool remove(int row);
    Q_INVOKABLE bool move(int row, int delta);
    Q_INVOKABLE void ping();          // pergunta a cada servidor quantos jogadores estão online
    Q_INVOKABLE bool join(int row);   // abre o jogo já entrando no servidor
    Q_INVOKABLE void reload();

   signals:
    void countChanged();
    void lockedChanged();
    void message(const QString& text);

   private:
    struct Server {
        QString name;
        QString address;
        QByteArray icon;
        int acceptTextures = -1;  // -1 perguntar, 0 nunca, 1 sempre
        int players = -2;         // -2 não perguntado, -1 sem resposta, >=0 online
        bool pinging = false;
    };
    QString path() const;
    bool save();
    QPointer<BaseInstance> m_inst;
    QList<Server> m_servers;
    bool m_active = false;
    ConcurrentTask::Ptr m_ping;
};
