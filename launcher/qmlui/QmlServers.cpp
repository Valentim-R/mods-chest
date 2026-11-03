// SPDX-License-Identifier: GPL-3.0-only
#include "QmlServers.h"

#include <io/stream_reader.h>
#include <io/stream_writer.h>
#include <tag_compound.h>
#include <tag_list.h>
#include <tag_primitive.h>
#include <tag_string.h>
#include <sstream>

#include "Application.h"
#include "BaseInstance.h"
#include "FileSystem.h"
#include "minecraft/launch/MinecraftTarget.h"
#include "ui/pages/instance/ServerPingTask.h"

QmlServersModel::QmlServersModel(QObject* parent) : QAbstractListModel(parent)
{
    connect(this, &QAbstractItemModel::rowsInserted, this, &QmlServersModel::countChanged);
    connect(this, &QAbstractItemModel::rowsRemoved, this, &QmlServersModel::countChanged);
    connect(this, &QAbstractItemModel::modelReset, this, &QmlServersModel::countChanged);
}

void QmlServersModel::setInstance(BaseInstance* inst)
{
    if (m_inst)
        disconnect(m_inst, nullptr, this, nullptr);
    m_inst = inst;
    if (inst)
        connect(inst, &BaseInstance::runningStatusChanged, this, [this](bool running) {
            emit lockedChanged();
            if (!running)
                reload();  // o jogo pode ter mudado a lista
        });
    reload();
    emit lockedChanged();
}

void QmlServersModel::setActive(bool on)
{
    if (on == m_active)
        return;
    m_active = on;
    if (on)
        reload();
}

bool QmlServersModel::locked() const
{
    return m_inst && m_inst->isRunning();
}

QString QmlServersModel::path() const
{
    return m_inst ? FS::PathCombine(m_inst->gameRoot(), "servers.dat") : QString();
}

void QmlServersModel::reload()
{
    if (m_ping) {
        m_ping->abort();
        m_ping.reset();
    }
    beginResetModel();
    m_servers.clear();
    if (m_inst && QFile::exists(path())) {
        try {
            QByteArray input = FS::read(path());
            std::istringstream in(std::string(input.constData(), input.size()));
            auto pair = nbt::io::read_compound(in);
            if (pair.second && pair.second->has_key("servers", nbt::tag_type::List)) {
                auto& list = pair.second->at("servers").as<nbt::tag_list>();
                for (auto& it : list) {
                    auto& tag = it.as<nbt::tag_compound>();
                    Server s;
                    if (tag.has_key("ip", nbt::tag_type::String))
                        s.address = QString::fromStdString(static_cast<std::string>(tag["ip"]));
                    if (tag.has_key("name", nbt::tag_type::String))
                        s.name = QString::fromStdString(static_cast<std::string>(tag["name"]));
                    if (tag.has_key("icon", nbt::tag_type::String))
                        s.icon = QByteArray::fromBase64(QByteArray::fromStdString(static_cast<std::string>(tag["icon"])));
                    if (tag.has_key("acceptTextures", nbt::tag_type::Byte))
                        s.acceptTextures = tag["acceptTextures"].as<nbt::tag_byte>().get() ? 1 : 0;
                    m_servers << s;
                }
            }
        } catch (...) {
            qWarning() << "QML UI: servers.dat ilegível" << path();
        }
    }
    endResetModel();
}

bool QmlServersModel::save()
{
    if (!m_inst)
        return false;
    try {
        nbt::tag_compound out;
        nbt::tag_list list;
        for (const auto& s : m_servers) {
            nbt::tag_compound tag;
            tag.insert("name", s.name.trimmed().toUtf8().toStdString());
            tag.insert("ip", s.address.trimmed().toUtf8().toStdString());
            if (!s.icon.isEmpty())
                tag.insert("icon", s.icon.toBase64().toStdString());
            if (s.acceptTextures >= 0)
                tag.insert("acceptTextures", nbt::tag_byte(s.acceptTextures == 1));
            list.push_back(std::move(tag));
        }
        out.insert("servers", nbt::value(std::move(list)));
        std::ostringstream os;
        nbt::io::write_tag("", out, os);
        if (!FS::ensureFilePathExists(path()))
            return false;
        FS::write(path(), QByteArray(os.str().data(), static_cast<int>(os.str().size())));
        return true;
    } catch (...) {
        emit message(tr("Não deu pra salvar a lista de servidores."));
        return false;
    }
}

int QmlServersModel::rowCount(const QModelIndex& parent) const
{
    return parent.isValid() ? 0 : static_cast<int>(m_servers.size());
}

QVariant QmlServersModel::data(const QModelIndex& index, int role) const
{
    if (!index.isValid() || index.row() >= m_servers.size())
        return {};
    const auto& s = m_servers.at(index.row());
    switch (role) {
        case NameRole:
            return s.name;
        case AddressRole:
            return s.address;
        case IconRole:
            return s.icon.isEmpty() ? QString() : QString("data:image/png;base64," + QString::fromLatin1(s.icon.toBase64()));
        case PlayersRole:
            return s.players;
        case PingingRole:
            return s.pinging;
        default:
            return {};
    }
}

QHash<int, QByteArray> QmlServersModel::roleNames() const
{
    return { { NameRole, "name" }, { AddressRole, "address" }, { IconRole, "icon" }, { PlayersRole, "players" }, { PingingRole, "pinging" } };
}

bool QmlServersModel::add(const QString& name, const QString& address)
{
    if (locked() || address.trimmed().isEmpty())
        return false;
    beginInsertRows({}, count(), count());
    m_servers << Server{ name.trimmed().isEmpty() ? address.trimmed() : name.trimmed(), address.trimmed() };
    endInsertRows();
    return save();
}

bool QmlServersModel::edit(int row, const QString& name, const QString& address)
{
    if (locked() || row < 0 || row >= count() || address.trimmed().isEmpty())
        return false;
    auto& s = m_servers[row];
    s.name = name.trimmed().isEmpty() ? address.trimmed() : name.trimmed();
    if (s.address != address.trimmed()) {
        s.address = address.trimmed();
        s.players = -2;
    }
    emit dataChanged(index(row), index(row));
    return save();
}

bool QmlServersModel::remove(int row)
{
    if (locked() || row < 0 || row >= count())
        return false;
    beginRemoveRows({}, row, row);
    m_servers.removeAt(row);
    endRemoveRows();
    return save();
}

bool QmlServersModel::move(int row, int delta)
{
    int to = row + delta;
    if (locked() || row < 0 || row >= count() || to < 0 || to >= count() || delta == 0)
        return false;
    beginMoveRows({}, row, row, {}, delta > 0 ? to + 1 : to);
    m_servers.move(row, to);
    endMoveRows();
    return save();
}

void QmlServersModel::ping()
{
    if (m_ping)
        m_ping->abort();
    m_ping = ConcurrentTask::Ptr(new ConcurrentTask("Ping servers", APPLICATION->settings()->get("NumberOfConcurrentTasks").toInt()));
    for (int row = 0; row < count(); row++) {
        auto& s = m_servers[row];
        s.pinging = true;
        auto target = MinecraftTarget::parse(s.address, false);
        auto* task = new ServerPingTask(target.address, target.port);
        m_ping->addTask(Task::Ptr(task));
        QString addr = s.address;
        // a lista pode mudar de ordem enquanto pergunta: acha o servidor pelo endereço
        connect(task, &Task::finished, this, [this, task, addr] {
            for (int r = 0; r < count(); r++) {
                if (m_servers[r].address != addr || !m_servers[r].pinging)
                    continue;
                m_servers[r].players = task->m_outputOnlinePlayers;
                m_servers[r].pinging = false;
                emit dataChanged(index(r), index(r));
            }
        });
    }
    if (count() > 0)
        emit dataChanged(index(0), index(count() - 1));
    m_ping->start();
}

bool QmlServersModel::join(int row)
{
    if (!m_inst || row < 0 || row >= count())
        return false;
    return APPLICATION->launch(m_inst, LaunchMode::Normal,
                               std::make_shared<MinecraftTarget>(MinecraftTarget::parse(m_servers[row].address, false)));
}
