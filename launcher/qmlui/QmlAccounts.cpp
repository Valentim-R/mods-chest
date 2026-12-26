// SPDX-License-Identifier: GPL-3.0-only
#include "QmlAccounts.h"

#include <QClipboard>
#include <QDir>
#include <QFileDialog>
#include <QFileInfo>
#include <QGuiApplication>
#include <QJsonDocument>
#include <QJsonObject>
#include <QMimeDatabase>
#include <QNetworkReply>
#include <QPainter>
#include <QUrl>

#include "Application.h"
#include "DesktopServices.h"
#include "FileSystem.h"
#include "QmlTasks.h"
#include "minecraft/auth/AccountList.h"
#include "minecraft/auth/Parsers.h"
#include "minecraft/skins/CapeChange.h"
#include "minecraft/skins/SkinDelete.h"
#include "minecraft/skins/SkinList.h"
#include "minecraft/skins/SkinModel.h"
#include "minecraft/skins/SkinUpload.h"
#include "net/Download.h"
#include "net/NetJob.h"
#include "settings/SettingsObject.h"

#include "qrencode.h"

namespace {
QString b64(const QString& s)
{
    return QString::fromLatin1(s.toUtf8().toBase64(QByteArray::Base64UrlEncoding | QByteArray::OmitTrailingEquals));
}
QString unb64(const QString& s)
{
    return QString::fromUtf8(QByteArray::fromBase64(s.toLatin1(), QByteArray::Base64UrlEncoding));
}
QString statusText(AccountState s)
{
    switch (s) {
        case AccountState::Unchecked:
            return QObject::tr("Não verificada");
        case AccountState::Offline:
            return QObject::tr("Sem internet");
        case AccountState::Online:
            return QObject::tr("Conectada");
        case AccountState::Working:
            return QObject::tr("Verificando...");
        case AccountState::Errored:
            return QObject::tr("Erro");
        case AccountState::Expired:
            return QObject::tr("Login vencido");
        case AccountState::Disabled:
            return QObject::tr("Desativada");
        case AccountState::Gone:
            return QObject::tr("Não existe mais");
    }
    return {};
}
QNetworkRequest req(const QUrl& url)
{
    QNetworkRequest r(url);
    r.setRawHeader("User-Agent", APPLICATION->getUserAgent().toUtf8());
    r.setAttribute(QNetworkRequest::RedirectPolicyAttribute, QNetworkRequest::NoLessSafeRedirectPolicy);
    return r;
}
}  // namespace

// ================================================================ contas

QmlAccounts::QmlAccounts(QObject* parent) : QAbstractListModel(parent)
{
    auto list = APPLICATION->accounts();
    connect(list, &AccountList::listChanged, this, &QmlAccounts::reset);
    connect(list, &AccountList::listActivityChanged, this, &QmlAccounts::reset);
    connect(list, &QAbstractItemModel::dataChanged, this, &QmlAccounts::reset);
    connect(list, &QAbstractItemModel::modelReset, this, &QmlAccounts::reset);
    connect(list, &QAbstractItemModel::rowsRemoved, this, &QmlAccounts::reset);
    connect(list, &AccountList::defaultAccountChanged, this, [this] {
        reset();
        emit defaultChanged();
    });
    reset();
}

QmlAccounts::~QmlAccounts()
{
    // Fechando o app com login pela metade: só solta o login, sem abort().
    // Nessa hora a parte de rede já foi destruída e o abort() derrubava o app (SIGSEGV).
    for (auto flow : { m_browserFlow, m_deviceFlow })
        if (flow)
            flow->disconnect(this);
}

void QmlAccounts::reset()
{
    beginResetModel();
    m_list.clear();
    auto list = APPLICATION->accounts();
    for (int i = 0; i < list->count(); i++)
        m_list << list->at(i);
    endResetModel();
    m_revision++;
    emit revisionChanged();
    emit countChanged();
}

int QmlAccounts::rowCount(const QModelIndex& parent) const
{
    return parent.isValid() ? 0 : m_list.size();
}

QVariant QmlAccounts::data(const QModelIndex& index, int role) const
{
    if (!index.isValid() || index.row() < 0 || index.row() >= m_list.size())
        return {};
    auto acc = m_list.at(index.row());
    switch (role) {
        case IdRole:
            return acc->internalId();
        case NameRole:
            return acc->profileName().isEmpty() ? tr("(sem perfil)") : acc->profileName();
        case KindRole:
            return acc->accountType() == AccountType::Offline ? "offline" : "msa";
        case StatusRole:
            return acc->accountType() == AccountType::Offline ? tr("Offline") : statusText(acc->accountState());
        case StatusOkRole:
            return acc->accountType() == AccountType::Offline || acc->accountState() == AccountState::Online;
        case DefaultRole:
            return APPLICATION->accounts()->defaultAccount() == acc;
        case BusyRole:
            return acc->isActive();
        case FaceRole:
            return QString("image://accountface/%1/%2").arg(acc->internalId()).arg(m_revision);
        case ErrorRole:
            return acc->lastError();
    }
    return {};
}

QHash<int, QByteArray> QmlAccounts::roleNames() const
{
    return { { IdRole, "accountId" },   { NameRole, "name" },        { KindRole, "kind" }, { StatusRole, "status" },
             { StatusOkRole, "statusOk" }, { DefaultRole, "isDefault" }, { BusyRole, "busy" }, { FaceRole, "face" },
             { ErrorRole, "error" } };
}

QVariantMap QmlAccounts::get(int row) const
{
    QVariantMap out;
    if (row < 0 || row >= m_list.size())
        return out;
    auto names = roleNames();
    for (auto it = names.begin(); it != names.end(); ++it)
        out.insert(QString::fromLatin1(it.value()), data(index(row), it.key()));
    return out;
}

int QmlAccounts::indexOfId(const QString& id) const
{
    for (int i = 0; i < m_list.size(); i++)
        if (m_list.at(i)->internalId() == id)
            return i;
    return -1;
}

MinecraftAccountPtr QmlAccounts::accountById(const QString& id) const
{
    auto list = APPLICATION->accounts();
    for (int i = 0; i < list->count(); i++)
        if (list->at(i)->internalId() == id)
            return list->at(i);
    return nullptr;
}

QString QmlAccounts::defaultId() const
{
    auto acc = APPLICATION->accounts()->defaultAccount();
    return acc ? acc->internalId() : QString();
}

bool QmlAccounts::anyValid() const
{
    return APPLICATION->accounts()->anyAccountIsValid();
}

bool QmlAccounts::msaSupported() const
{
    return APPLICATION->capabilities() & Application::SupportsMSA;
}

void QmlAccounts::setDefault(const QString& id)
{
    if (auto acc = accountById(id))
        APPLICATION->accounts()->setDefaultAccount(acc);
}

void QmlAccounts::remove(const QString& id)
{
    auto list = APPLICATION->accounts();
    for (int i = 0; i < list->count(); i++) {
        if (list->at(i)->internalId() == id) {
            if (list->at(i)->isActive()) {
                emit message(tr("Espere a conta terminar de verificar."));
                return;
            }
            list->removeAccount(list->index(i, 0));
            return;
        }
    }
}

void QmlAccounts::refresh(const QString& id)
{
    auto acc = accountById(id);
    if (acc && acc->accountType() != AccountType::Offline && !acc->isActive())
        APPLICATION->accounts()->requestRefresh(id);
}

void QmlAccounts::move(const QString& id, int delta)
{
    auto list = APPLICATION->accounts();
    for (int i = 0; i < list->count(); i++)
        if (list->at(i)->internalId() == id) {
            list->moveAccount(list->index(i, 0), delta);
            return;
        }
}

QString QmlAccounts::addOffline(const QString& rawName)
{
    auto name = rawName.trimmed();
    // mesmas regras do ChooseOfflineNameDialog do Prism: 3 a 16 letras/números/_
    static const QRegularExpression valid("^[a-zA-Z0-9_]{3,16}$");
    if (!valid.match(name).hasMatch())
        return tr("Nome inválido: use de 3 a 16 letras, números ou _ (sem espaço nem acento).");
    if (APPLICATION->accounts()->getAccountByProfileName(name))
        return tr("Já existe uma conta com esse nome.");
    auto acc = MinecraftAccount::createOffline(name);
    if (!acc)
        return tr("Não deu pra criar a conta.");
    acc->login()->start();  // offline termina na hora
    APPLICATION->accounts()->addAccount(acc);
    if (APPLICATION->accounts()->count() == 1)
        APPLICATION->accounts()->setDefaultAccount(acc);
    return {};
}

// ---------------------------------------------------------------- login Microsoft

QString QmlAccounts::loginLinkFull() const
{
    // Sem "?otc=código": com o código já no link a Microsoft dá erro
    // "first party application ... invalid_request". A pessoa digita o código na página.
    return m_loginLink;
}

QString QmlAccounts::loginQr() const
{
    auto link = loginLinkFull();
    return link.isEmpty() ? QString() : "image://qr/" + b64(link);
}

void QmlAccounts::startLogin()
{
    if (m_loginActive)
        return;
    if (!msaSupported()) {
        m_loginError = tr("Este build não tem o ID de login da Microsoft.");
        emit loginChanged();
        return;
    }
    m_loginActive = true;
    m_loginCode.clear();
    m_loginLink.clear();
    m_loginBrowserUrl.clear();
    m_loginError.clear();
    m_loginStatus = tr("Pedindo um código pra Microsoft...");

    // igual ao MSALoginDialog: dois caminhos ao mesmo tempo (navegador e código), o que terminar primeiro vale
    m_loginAccount = MinecraftAccount::createBlankMSA();
    m_browserFlow = m_loginAccount->login(false);
    m_deviceFlow.reset(new AuthFlow(m_loginAccount->accountData(), AuthFlow::Action::DeviceCode));

    for (auto flow : { m_browserFlow, m_deviceFlow }) {
        connect(flow.get(), &Task::succeeded, this, &QmlAccounts::loginSucceeded);
        connect(flow.get(), &Task::failed, this, &QmlAccounts::loginFailed);
    }
    connect(m_browserFlow.get(), &AuthFlow::authorizeWithBrowser, this, [this](const QUrl& url) {
        m_loginBrowserUrl = url;
        emit loginChanged();
    });
    connect(m_deviceFlow.get(), &AuthFlow::authorizeWithBrowserWithExtra, this, [this](QString url, QString code, int) {
        m_loginLink = url;
        m_loginCode = code;
        m_loginStatus = tr("Esperando você entrar na conta...");
        emit loginChanged();
    });
    connect(m_deviceFlow.get(), &Task::status, this, [this](QString s) {
        // depois que a pessoa entra, o motor passa pelos passos Xbox/Minecraft: mostra o que está fazendo
        if (!m_loginCode.isEmpty() && !s.isEmpty()) {
            m_loginStatus = s;
            emit loginChanged();
        }
    });
    connect(m_browserFlow.get(), &Task::status, this, [this](QString s) {
        if (!s.isEmpty() && !m_loginCode.isEmpty() && m_loginStatus != s) {
            m_loginStatus = s;
            emit loginChanged();
        }
    });
    emit loginChanged();
    QMetaObject::invokeMethod(m_browserFlow.get(), &Task::start, Qt::QueuedConnection);
    QMetaObject::invokeMethod(m_deviceFlow.get(), &Task::start, Qt::QueuedConnection);
}

void QmlAccounts::loginSucceeded()
{
    if (!m_loginActive)
        return;
    auto acc = m_loginAccount;
    for (auto flow : { m_browserFlow, m_deviceFlow })
        if (flow) {
            flow->disconnect(this);
            if (flow->isRunning())
                flow->abort();
        }
    m_browserFlow.reset();
    m_deviceFlow.reset();
    m_loginAccount.reset();
    m_loginActive = false;
    m_loginStatus.clear();
    auto list = APPLICATION->accounts();
    // já existia? (mesmo perfil) - o Prism troca pela nova
    int existing = list->findAccountByProfileId(acc->profileId());
    if (existing >= 0)
        list->removeAccount(list->index(existing, 0));
    list->addAccount(acc);
    if (list->count() == 1 || !list->defaultAccount())
        list->setDefaultAccount(acc);
    emit loginChanged();
    emit loginFinished(true, acc->profileName());
}

void QmlAccounts::loginFailed(const QString& reason)
{
    if (!m_loginActive)
        return;
    // um dos caminhos falhou; se o outro ainda estiver rodando e não for erro definitivo, espera ele
    auto senderFlow = qobject_cast<AuthFlow*>(sender());
    auto other = senderFlow == m_browserFlow.get() ? m_deviceFlow : m_browserFlow;
    if (other && other->isRunning() && senderFlow == m_browserFlow.get())
        return;  // o navegador pode falhar (porta, etc.) e o código continuar valendo
    for (auto flow : { m_browserFlow, m_deviceFlow })
        if (flow) {
            flow->disconnect(this);
            if (flow->isRunning())
                flow->abort();
        }
    m_browserFlow.reset();
    m_deviceFlow.reset();
    m_loginAccount.reset();
    m_loginActive = false;
    m_loginError = reason.trimmed().isEmpty() ? tr("O login falhou.") : reason.trimmed();
    emit loginChanged();
    emit loginFinished(false, {});
}

void QmlAccounts::cancelLogin()
{
    if (!m_loginActive)
        return;
    for (auto flow : { m_browserFlow, m_deviceFlow })
        if (flow) {
            flow->disconnect(this);
            if (flow->isRunning())
                flow->abort();
        }
    m_browserFlow.reset();
    m_deviceFlow.reset();
    m_loginAccount.reset();
    m_loginActive = false;
    m_loginStatus.clear();
    m_loginError.clear();
    emit loginChanged();
}

void QmlAccounts::openLoginPage()
{
    auto url = loginLinkFull();
    if (!url.isEmpty() && !DesktopServices::openUrl(QUrl(url)))
        copyText(url);
}

void QmlAccounts::openBrowserLogin()
{
    if (m_loginBrowserUrl.isValid() && !DesktopServices::openUrl(m_loginBrowserUrl))
        copyText(m_loginBrowserUrl.toString());
}

void QmlAccounts::copyText(const QString& text)
{
    QGuiApplication::clipboard()->setText(text);
}

// ================================================================ imagens

QImage AccountFaceProvider::requestImage(const QString& id, QSize* size, const QSize&)
{
    // id = <internalId>/<rev>; rosto 8x8 + camada do chapéu, tamanho real
    auto accId = id.section('/', 0, 0);
    QImage face;
    auto list = APPLICATION->accounts();
    for (int i = 0; i < list->count(); i++) {
        auto acc = list->at(i);
        if (acc->internalId() != accId)
            continue;
        QImage skin;
        skin.loadFromData(acc->accountData()->minecraftProfile.skin.data, "PNG");
        if (skin.isNull() && acc->accountType() == AccountType::Offline) {
            // Avatar local estável para distinguir perfis sem textura. Não altera a skin do jogo.
            static const QStringList portraits{ "Astra", "Cedro", "Kairo", "Brasa", "Neve", "Eco", "Vesper", "Coral", "Ravi", "Sakura" };
            const auto& name = portraits.at(qHash(acc->profileName(), 0) % portraits.size());
            skin.load(QStringLiteral(":/qmlui/pixel/skins/%1.png").arg(name));
        }
        if (skin.width() >= 64) {
            int k = skin.width() / 64;  // skins HD
            face = QImage(8 * k, 8 * k, QImage::Format_ARGB32);
            face.fill(Qt::transparent);
            QPainter p(&face);
            p.drawImage(0, 0, skin.copy(8 * k, 8 * k, 8 * k, 8 * k));
            p.drawImage(0, 0, skin.copy(40 * k, 8 * k, 8 * k, 8 * k));
        }
        break;
    }
    if (face.isNull()) {
        face = QImage(1, 1, QImage::Format_ARGB32);
        face.fill(Qt::transparent);
    }
    if (size)
        *size = face.size();
    return face;
}

QImage SkinViewProvider::render(const QImage& rawSkin, bool back, bool slim, const QImage& cape)
{
    // Vista chapada de frente ou de costas, 16x32 "pixels de skin", com a segunda camada por cima.
    QImage skin = rawSkin.convertToFormat(QImage::Format_ARGB32);
    int k = qMax(1, skin.width() / 64);
    bool legacy = skin.height() == skin.width() / 2;  // 64x32: braço/perna esquerdos = espelho dos direitos
    QImage out(16 * k, 32 * k, QImage::Format_ARGB32);
    out.fill(Qt::transparent);
    QPainter p(&out);
    auto part = [&](int u, int v, int w, int h, int x, int y, bool mirror = false) {
        QImage img = skin.copy(u * k, v * k, w * k, h * k);
        if (mirror)
            img = img.mirrored(true, false);
        p.drawImage(x * k, y * k, img);
    };
    int aw = slim ? 3 : 4;
    if (!back) {
        part(8, 8, 8, 8, 4, 0);    // cabeça
        part(20, 20, 8, 12, 4, 8); // corpo
        part(44, 20, aw, 12, 4 - aw, 8);  // braço direito (lado esquerdo da tela)
        part(4, 20, 4, 12, 4, 20);        // perna direita
        if (legacy) {
            part(44, 20, aw, 12, 12, 8, true);
            part(4, 20, 4, 12, 8, 20, true);
        } else {
            part(36, 52, aw, 12, 12, 8);  // braço esquerdo
            part(20, 52, 4, 12, 8, 20);   // perna esquerda
            part(20, 36, 8, 12, 4, 8);    // jaqueta
            part(44, 36, aw, 12, 4 - aw, 8);
            part(52, 52, aw, 12, 12, 8);
            part(4, 36, 4, 12, 4, 20);
            part(4, 52, 4, 12, 8, 20);
        }
        part(40, 8, 8, 8, 4, 0);  // chapéu
    } else {
        part(24, 8, 8, 8, 4, 0);
        part(32, 20, 8, 12, 4, 8);
        part(48 + aw, 20, aw, 12, 12, 8);  // braço direito fica à direita vendo de costas
        part(12, 20, 4, 12, 8, 20);
        if (legacy) {
            part(48 + aw, 20, aw, 12, 4 - aw, 8, true);
            part(12, 20, 4, 12, 4, 20, true);
        } else {
            part(40 + aw, 52, aw, 12, 4 - aw, 8);
            part(28, 52, 4, 12, 4, 20);
            part(32, 36, 8, 12, 4, 8);
            part(48 + aw, 36, aw, 12, 12, 8);
            part(56 + aw, 52, aw, 12, 4 - aw, 8);
            part(12, 36, 4, 12, 8, 20);
            part(12, 52, 4, 12, 4, 20);
        }
        part(56, 8, 8, 8, 4, 0);
        if (!cape.isNull() && cape.width() >= 22) {
            int ck = qMax(1, cape.width() / 64);
            QImage c = cape.copy(1 * ck, 1 * ck, 10 * ck, 16 * ck).scaled(10 * k, 16 * k);  // costas da capa
            p.drawImage(3 * k, 8 * k, c);
        }
    }
    p.end();
    return out;
}

QImage SkinViewProvider::requestImage(const QString& id, QSize* size, const QSize&)
{
    // <front|back>/<classic|slim>/<skin b64>/<capa b64 ou ->/<rev>
    auto parts = id.split('/');
    QImage out;
    if (parts.size() >= 4) {
        QImage skin(unb64(parts[2]));
        QImage cape;
        if (parts[3] != "-")
            cape = QImage(unb64(parts[3]));
        if (!skin.isNull() && skin.width() >= 64)
            out = render(skin, parts[0] == "back", parts[1] == "slim", cape);
    }
    if (out.isNull()) {
        out = QImage(16, 32, QImage::Format_ARGB32);
        out.fill(Qt::transparent);
    }
    if (size)
        *size = out.size();
    return out;
}

QImage CapeProvider::requestImage(const QString& id, QSize* size, const QSize&)
{
    QImage cape(unb64(id.section('/', 0, 0)));
    QImage out;
    if (!cape.isNull() && cape.width() >= 22) {
        int k = qMax(1, cape.width() / 64);
        out = cape.copy(1 * k, 1 * k, 10 * k, 16 * k);  // a parte de fora (a que aparece nas costas)
    } else {
        out = QImage(10, 16, QImage::Format_ARGB32);
        out.fill(Qt::transparent);
    }
    if (size)
        *size = out.size();
    return out;
}

QImage QrProvider::requestImage(const QString& id, QSize* size, const QSize&)
{
    auto text = unb64(id);
    QImage out;
    if (auto qr = QRcode_encodeString(text.toUtf8().constData(), 0, QR_ECLEVEL_M, QR_MODE_8, 1)) {
        int n = qr->width, quiet = 2;
        out = QImage(n + quiet * 2, n + quiet * 2, QImage::Format_RGB32);
        out.fill(Qt::white);
        for (int y = 0; y < n; y++)
            for (int x = 0; x < n; x++)
                if (qr->data[y * n + x] & 1)
                    out.setPixel(x + quiet, y + quiet, qRgb(0, 0, 0));
        QRcode_free(qr);
    } else {
        out = QImage(1, 1, QImage::Format_RGB32);
        out.fill(Qt::white);
    }
    if (size)
        *size = out.size();
    return out;
}

// ================================================================ skins

SkinsData::SkinsData(QObject* parent) : QAbstractListModel(parent)
{
    auto list = APPLICATION->accounts();
    connect(list, &AccountList::defaultAccountChanged, this, [this] {
        if (m_accountId.isEmpty())
            rebuild();
    });
    connect(list, &AccountList::listChanged, this, [this] {
        if (!account() || (m_list && !m_active))
            rebuild();
        else
            emit accountChanged();
    });
}

SkinsData::~SkinsData() = default;

MinecraftAccountPtr SkinsData::account() const
{
    auto list = APPLICATION->accounts();
    if (m_accountId.isEmpty())
        return list->defaultAccount();
    for (int i = 0; i < list->count(); i++)
        if (list->at(i)->internalId() == m_accountId)
            return list->at(i);
    return nullptr;
}

QString SkinsData::skinsDir() const
{
    return APPLICATION->settings()->get("SkinsDir").toString();
}

void SkinsData::setAccountId(const QString& id)
{
    if (id == m_accountId)
        return;
    m_accountId = id;
    rebuild();
}

void SkinsData::setActive(bool a)
{
    if (a == m_active)
        return;
    m_active = a;
    emit activeChanged();
    if (a)
        rebuild();
    else if (m_list)
        m_list->stopWatching();
}

void SkinsData::reload()
{
    rebuild();
}

void SkinsData::rebuild()
{
    beginResetModel();
    if (m_list) {
        m_list->stopWatching();
        m_list.reset();
    }
    auto acc = account();
    if (acc && m_active) {
        m_list = std::make_unique<SkinList>(nullptr, skinsDir(), acc);
        connect(m_list.get(), &QAbstractItemModel::modelReset, this, [this] {
            beginResetModel();
            endResetModel();
            emit listChanged();
        });
        connect(m_list.get(), &QAbstractItemModel::rowsInserted, this, [this] {
            beginResetModel();
            endResetModel();
            emit listChanged();
        });
        connect(m_list.get(), &QAbstractItemModel::rowsRemoved, this, [this] {
            beginResetModel();
            endResetModel();
            emit listChanged();
        });
        connect(m_list.get(), &QAbstractItemModel::dataChanged, this, [this] {
            m_rev++;
            emit dataChanged(index(0), index(rowCount() - 1));
            emit listChanged();
        });
        m_list->startWatching();
    }
    m_rev++;
    endResetModel();
    emit accountChanged();
    emit listChanged();
    loadCapes();
}

bool SkinsData::ready() const
{
    auto acc = account();
    return acc && acc->accountType() != AccountType::Offline && acc->hasProfile();
}

QString SkinsData::accountName() const
{
    auto acc = account();
    return acc ? acc->profileName() : QString();
}

QString SkinsData::currentKey() const
{
    if (!m_list || !ready())
        return {};
    int i = m_list->getSelectedAccountSkin();
    return i >= 0 ? m_list->data(m_list->index(i), Qt::UserRole).toString() : QString();
}

QString SkinsData::currentCape() const
{
    auto acc = account();
    return acc ? acc->accountData()->minecraftProfile.currentCape : QString();
}

QString SkinsData::currentModel() const
{
    auto acc = account();
    return acc && acc->accountData()->minecraftProfile.skin.variant.toUpper() == "SLIM" ? "slim" : "classic";
}

int SkinsData::rowCount(const QModelIndex& parent) const
{
    return parent.isValid() || !m_list ? 0 : m_list->rowCount();
}

QVariant SkinsData::data(const QModelIndex& index, int role) const
{
    if (!m_list || !index.isValid() || index.row() >= m_list->rowCount())
        return {};
    auto key = m_list->data(m_list->index(index.row()), Qt::UserRole).toString();
    auto skin = m_list->skin(key);
    if (!skin)
        return {};
    switch (role) {
        case KeyRole:
            return key;
        case PathRole:
            return skin->getPath();
        case ModelRole:
            return skin->getModel() == SkinModel::SLIM ? "slim" : "classic";
        case CapeRole:
            return skin->getCapeId();
        case CurrentRole:
            return index.row() == m_list->getSelectedAccountSkin();
        case RevRole:
            return m_rev;
    }
    return {};
}

QHash<int, QByteArray> SkinsData::roleNames() const
{
    return { { KeyRole, "key" }, { PathRole, "path" }, { ModelRole, "model" }, { CapeRole, "capeId" }, { CurrentRole, "isCurrent" }, { RevRole, "rev" } };
}

QVariantMap SkinsData::get(int row) const
{
    QVariantMap out;
    auto names = roleNames();
    for (auto it = names.begin(); it != names.end(); ++it)
        out.insert(QString::fromLatin1(it.value()), data(index(row), it.key()));
    return out;
}

int SkinsData::indexOfKey(const QString& key) const
{
    return m_list ? m_list->getSkinIndex(key) : -1;
}

QString SkinsData::viewUrl(const QString& key, const QString& side, const QString& model, const QString& capeId) const
{
    if (!m_list)
        return {};
    auto skin = m_list->skin(key);
    if (!skin)
        return {};
    QString capePath = "-";
    for (const auto& c : m_capes) {
        auto m = c.toMap();
        if (m.value("id").toString() == capeId && !m.value("path").toString().isEmpty())
            capePath = b64(m.value("path").toString());
    }
    return QString("image://skinview/%1/%2/%3/%4/%5")
        .arg(side, model == "slim" ? "slim" : "classic", b64(skin->getPath()), capePath)
        .arg(m_rev);
}

void SkinsData::loadCapes()
{
    m_capes.clear();
    auto acc = account();
    if (!acc || !ready()) {
        emit capesChanged();
        return;
    }
    auto capesDir = FS::PathCombine(skinsDir(), "capes");
    FS::ensureFolderPathExists(capesDir);
    for (const auto& cape : acc->accountData()->minecraftProfile.capes) {
        auto path = FS::PathCombine(capesDir, cape.id + ".png");
        if (!QFileInfo::exists(path) && !cape.data.isEmpty()) {
            QImage img;
            if (img.loadFromData(cape.data, "PNG"))
                img.save(path);
        }
        bool have = QFileInfo::exists(path);
        m_capes << QVariantMap{ { "id", cape.id },
                                { "alias", cape.alias },
                                { "path", have ? path : QString() },
                                { "image", have ? "image://cape/" + b64(path) : QString() } };
        if (!have && !cape.url.isEmpty()) {
            // baixa em segundo plano e atualiza a lista quando chegar
            auto reply = APPLICATION->network()->get(req(QUrl(cape.url)));
            // A página pode ser descarregada antes de a imagem chegar.
            connect(reply, &QNetworkReply::finished, reply, &QObject::deleteLater);
            connect(reply, &QNetworkReply::finished, this, [this, reply, path] {
                if (reply->error() != QNetworkReply::NoError)
                    return;
                QImage img;
                if (img.loadFromData(reply->readAll(), "PNG") && img.save(path))
                    loadCapes();
            });
        }
    }
    emit capesChanged();
}

void SkinsData::setBusy(bool b, const QString& text)
{
    m_busy = b;
    m_busyText = text;
    emit busyChanged();
}

QString SkinsData::browseFile()
{
    if (!m_list)
        return {};
    auto filter = QMimeDatabase().mimeTypeForName("image/png").filterString();
    auto path = QFileDialog::getOpenFileName(nullptr, tr("Escolher a skin (PNG 64x64)"), QString(), filter);
    if (path.isEmpty())
        return {};
    return addImage(QImage(path, "PNG"), QFileInfo(path).completeBaseName());
}

QString SkinsData::addImage(const QImage& img, const QString& base, const QString& variant)
{
    if (!m_list || img.width() != 64 || (img.height() != 64 && img.height() != 32)) {
        emit message(tr("Use uma skin PNG de 64x64 ou 64x32."));
        return {};
    }
    QString name = base.isEmpty() ? "skin" : base;
    name.replace(QRegularExpression(R"([\\/:*?"<>|])"), "_");
    auto dir = QDir(m_list->getDir());
    auto key = name;
    int n = 2;
    while (dir.exists(key + ".png"))
        key = QString("%1 (%2)").arg(name).arg(n++);
    auto path = dir.filePath(key + ".png");
    if (!img.save(path, "PNG")) {
        emit message(tr("Não deu pra guardar a skin."));
        return {};
    }
    SkinModel skin(path);
    skin.setModel(variant.isEmpty() ? SkinModel::armModel(img)
                                    : (variant == "slim" ? SkinModel::SLIM : SkinModel::CLASSIC));
    m_list->updateSkin(&skin);
    emit imported(key);
    return key;
}

void SkinsData::importUrl(const QString& raw)
{
    if (!m_list || m_busy)
        return;
    QUrl url = QUrl::fromUserInput(raw.trimmed());
    if (!url.isValid() || url.scheme().isEmpty() || !url.scheme().startsWith("http")) {
        emit message(tr("Link inválido."));
        return;
    }
    setBusy(true, tr("Baixando a skin..."));
    auto reply = APPLICATION->network()->get(req(url));
    connect(reply, &QNetworkReply::finished, this, [this, reply, url] {
        reply->deleteLater();
        setBusy(false);
        if (!m_list)
            return;
        QImage img;
        auto bytes = reply->readAll();
        if (reply->error() != QNetworkReply::NoError || !img.loadFromData(bytes, "PNG") || img.width() != 64 ||
            (img.height() != 64 && img.height() != 32)) {
            emit message(reply->error() != QNetworkReply::NoError ? tr("Não deu pra baixar: %1").arg(reply->errorString())
                                                                  : tr("O link não é uma skin (PNG 64x64 ou 64x32)."));
            return;
        }
        auto base = QFileInfo(url.path()).completeBaseName();
        addImage(img, base);
    });
}

void SkinsData::importUser(const QString& rawName)
{
    auto user = rawName.trimmed();
    if (!m_list || m_busy || user.isEmpty())
        return;
    m_user.clear();
    if (!QRegularExpression("^[a-zA-Z0-9_]{1,16}$").match(user).hasMatch()) {
        emit message(tr("Nick inválido. Use até 16 letras, números ou _."));
        return;
    }
    setBusy(true, tr("Procurando %1...").arg(user));
    auto r1 = APPLICATION->network()->get(req(QUrl("https://api.minecraftservices.com/minecraft/profile/lookup/name/" + user)));
    connect(r1, &QNetworkReply::finished, this, [this, r1, user] {
        r1->deleteLater();
        auto id = QJsonDocument::fromJson(r1->readAll()).object().value("id").toString();
        if (r1->error() != QNetworkReply::NoError || id.isEmpty()) {
            setBusy(false);
            emit message(r1->error() == QNetworkReply::ContentNotFoundError || !r1->error()
                             ? tr("Jogador não encontrado. Confira o nick.")
                             : tr("Não deu pra buscar. Confira a conexão."));
            return;
        }
        auto r2 = APPLICATION->network()->get(req(QUrl("https://sessionserver.mojang.com/session/minecraft/profile/" + id)));
        connect(r2, &QNetworkReply::finished, this, [this, r2, user] {
            r2->deleteLater();
            auto bytes = r2->readAll();
            MinecraftProfile prof;
            if (r2->error() != QNetworkReply::NoError || !Parsers::parseMinecraftProfileMojang(bytes, prof) || prof.skin.url.isEmpty()) {
                setBusy(false);
                emit message(tr("Não deu pra ler a skin de %1.").arg(user));
                return;
            }
            bool slim = prof.skin.variant.toUpper() == "SLIM";
            auto r3 = APPLICATION->network()->get(req(QUrl(prof.skin.url)));
            connect(r3, &QNetworkReply::finished, this, [this, r3, user, slim] {
                r3->deleteLater();
                setBusy(false);
                QImage img;
                if (!m_list || r3->error() != QNetworkReply::NoError || !img.loadFromData(r3->readAll())) {
                    emit message(tr("Não deu pra baixar a skin de %1.").arg(user));
                    return;
                }
                auto path = m_temp.filePath(user + ".png");
                if (!m_temp.isValid() || img.width() != 64 || (img.height() != 32 && img.height() != 64) || !img.save(path)) {
                    emit message(tr("Não deu pra ler a skin de %1.").arg(user));
                    return;
                }
                m_user = user;
                m_variant = slim ? "slim" : "classic";
                emit found(user, path, m_variant);
            });
        });
    });
}

void SkinsData::confirmUser()
{
    if (!m_user.isEmpty() && !m_busy)
        addImage(QImage(m_temp.filePath(m_user + ".png")), m_user, m_variant);
}

void SkinsData::importOrbis(const QString& name, const QString& model)
{
    if (!m_list || m_busy || !QRegularExpression("^[a-zA-Z]{1,16}$").match(name).hasMatch())
        return;
    const QImage image(QStringLiteral(":/qmlui/pixel/skins/%1.png").arg(name));
    if (image.isNull()) {
        emit message(tr("Não deu para abrir esta skin do Orbis."));
        return;
    }
    // Reutiliza a cópia da coleção mesmo que já exista uma skin pessoal de mesmo nome.
    const QDir folder(m_list->getDir());
    const QString base = QStringLiteral("Orbis - ") + name;
    for (const auto& file : folder.entryList({ base + "*.png" }, QDir::Files)) {
        const auto key = QFileInfo(file).completeBaseName();
        if (indexOfKey(key) >= 0 && QImage(folder.filePath(file)) == image) {
            emit imported(key);
            return;
        }
    }
    addImage(image, base, model);
}

bool SkinsData::removeSkin(const QString& key)
{
    if (!m_list)
        return false;
    if (key == currentKey()) {
        emit message(tr("Essa é a skin em uso; troque antes de apagar."));
        return false;
    }
    bool ok = m_list->deleteSkin(key, true) || m_list->deleteSkin(key, false);
    if (ok) {
        beginResetModel();
        endResetModel();
        emit listChanged();
    }
    return ok;
}

bool SkinsData::renameSkin(const QString& key, const QString& name)
{
    if (!m_list || name.trimmed().isEmpty() || name.contains(QRegularExpression(R"([\\/:*?"<>|])")))
        return false;
    int i = m_list->getSkinIndex(key);
    if (i < 0 || !m_list->setData(m_list->index(i), name.trimmed(), Qt::EditRole))
        return false;
    emit dataChanged(index(i), index(i));
    emit listChanged();
    return true;
}

void SkinsData::apply(const QString& key, const QString& model, const QString& capeId)
{
    auto acc = account();
    if (m_busy || !m_list || !acc || !ready())
        return;
    auto skin = m_list->skin(key);
    const bool upload = key != currentKey() || (!key.isEmpty() && model != currentModel());
    if (!upload && capeId == currentCape())
        return;
    if (upload && (!skin || !QFile::exists(skin->getPath()))) {
        emit message(tr("O arquivo da skin sumiu."));
        return;
    }
    auto tasks = QmlTasks::instance();
    if (!tasks || tasks->running() || acc->currentTask()) {
        emit message(tr("Espere a tarefa atual terminar."));
        return;
    }
    NetJob::Ptr job{ new NetJob(tr("Trocar skin"), APPLICATION->network(), 1) };
    job->setAskRetry(false);
    if (upload) {
        auto uploadPath = skin->getPath();
        const QImage original(uploadPath);
        const auto target = model == "slim" ? SkinModel::SLIM : SkinModel::CLASSIC;
        if (original.isNull()) {
            emit message(tr("Não deu para ler a skin."));
            return;
        }
        // Keep the original file intact even after multiple model changes.
        if (SkinModel::armModel(original) != target) {
            uploadPath = m_temp.filePath(QStringLiteral("orbis-arms.png"));
            if (!m_temp.isValid() || !SkinModel::textureForModel(original, target).save(uploadPath, "PNG")) {
                emit message(tr("Não deu para preparar os braços da skin."));
                return;
            }
        }
        job->addNetAction(SkinUpload::make(acc->accessToken(), uploadPath, model.toUpper()));
    }
    if (capeId != currentCape())
        job->addNetAction(CapeChange::make(acc->accessToken(), capeId));
    const auto path = skin ? skin->getPath() : QString();
    job->addTask(acc->refresh().staticCast<Task>());
    setBusy(true, upload ? tr("Enviando a skin...") : tr("Trocando a capa..."));
    tasks->run(
        job, tr("Trocando a skin"),
        [this, path, acc, model, capeId](bool ok) {
            setBusy(false);
            if (!ok) {
                emit message(tr("Falha ao aplicar. Confira a conexão e tente de novo."));
                return;
            }
            if (m_list && account() == acc) {
                if (auto cur = m_list->skin(QFileInfo(path).completeBaseName())) {
                    cur->setModel(model == "slim" ? SkinModel::SLIM : SkinModel::CLASSIC);
                    cur->setCapeId(capeId);
                    cur->setURL(acc->accountData()->minecraftProfile.skin.url);
                    m_list->save();
                }
                rebuild();
                emit applied();
            }
        },
        tr("Skin trocada! Vale pra todo lugar onde você joga."));
}

void SkinsData::resetSkin()
{
    auto acc = account();
    auto tasks = QmlTasks::instance();
    if (m_busy || !acc || !ready() || !tasks || tasks->running() || acc->currentTask()) {
        emit message(tr("Espere a tarefa atual terminar."));
        return;
    }
    NetJob::Ptr job{ new NetJob(tr("Voltar skin padrão"), APPLICATION->network(), 1) };
    job->setAskRetry(false);
    job->addNetAction(SkinDelete::make(acc->accessToken()));
    job->addTask(acc->refresh().staticCast<Task>());
    setBusy(true, tr("Voltando pra skin padrão..."));
    tasks->run(
        job, tr("Voltando pra skin padrão"),
        [this, acc](bool ok) {
            setBusy(false);
            if (ok && account() == acc) {
                rebuild();
                emit applied();
            } else if (!ok) {
                emit message(tr("Não deu pra voltar à skin padrão."));
            }
        },
        tr("Pronto: skin padrão da Mojang."));
}

void SkinsData::openFolder()
{
    DesktopServices::openPath(QDir(skinsDir()).absolutePath(), true);
}
