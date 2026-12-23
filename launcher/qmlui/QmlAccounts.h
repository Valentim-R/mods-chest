// SPDX-License-Identifier: GPL-3.0-only
// Interface nova (QML): contas e skins.
//  - QmlAccounts (objeto "Accounts"): lista de contas do AccountList do motor, conta padrão, remover,
//    conta offline e o login Microsoft (navegador + código de dispositivo, igual ao MSALoginDialog).
//  - SkinsData (tipo QML PrismFork.SkinsData): skins guardadas (SkinList do motor), capas, modelo
//    clássico/slim, enviar skin/capa (SkinUpload/CapeChange) e voltar pra skin padrão (SkinDelete).
//  - Provedores de imagem: image://accountface/<id>/<rev>, image://skinview/..., image://cape/..., image://qr/...
#pragma once

#include <QAbstractListModel>
#include <QHash>
#include <QImage>
#include <QPointer>
#include <QTemporaryDir>
#include <QQuickImageProvider>
#include <memory>

#include "minecraft/auth/AuthFlow.h"
#include "minecraft/auth/MinecraftAccount.h"

class SkinList;

class QmlAccounts : public QAbstractListModel {
    Q_OBJECT
    Q_PROPERTY(int count READ count NOTIFY countChanged)
    Q_PROPERTY(QString defaultId READ defaultId NOTIFY defaultChanged)
    Q_PROPERTY(bool anyValid READ anyValid NOTIFY countChanged)
    Q_PROPERTY(bool msaSupported READ msaSupported CONSTANT)
    Q_PROPERTY(int revision READ revision NOTIFY revisionChanged)  // muda quando a skin de alguém muda (recarrega rostos)
    // login Microsoft
    Q_PROPERTY(bool loginActive READ loginActive NOTIFY loginChanged)
    Q_PROPERTY(QString loginCode READ loginCode NOTIFY loginChanged)
    Q_PROPERTY(QString loginLink READ loginLink NOTIFY loginChanged)        // https://www.microsoft.com/link
    Q_PROPERTY(QString loginLinkFull READ loginLinkFull NOTIFY loginChanged)  // com ?otc=<código> (QR)
    Q_PROPERTY(QString loginBrowserUrl READ loginBrowserUrl NOTIFY loginChanged)
    Q_PROPERTY(QString loginQr READ loginQr NOTIFY loginChanged)  // image://qr/... do link com o código
    Q_PROPERTY(QString loginStatus READ loginStatus NOTIFY loginChanged)
    Q_PROPERTY(QString loginError READ loginError NOTIFY loginChanged)
   public:
    enum Roles { IdRole = Qt::UserRole + 1, NameRole, KindRole, StatusRole, StatusOkRole, DefaultRole, BusyRole, FaceRole, ErrorRole };
    explicit QmlAccounts(QObject* parent = nullptr);
    ~QmlAccounts() override;

    int rowCount(const QModelIndex& parent = QModelIndex()) const override;
    QVariant data(const QModelIndex& index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    int count() const { return rowCount(); }
    QString defaultId() const;
    bool anyValid() const;
    bool msaSupported() const;
    int revision() const { return m_revision; }

    bool loginActive() const { return m_loginActive; }
    QString loginCode() const { return m_loginCode; }
    QString loginLink() const { return m_loginLink; }
    QString loginLinkFull() const;
    QString loginBrowserUrl() const { return m_loginBrowserUrl.toString(); }
    QString loginQr() const;
    QString loginStatus() const { return m_loginStatus; }
    QString loginError() const { return m_loginError; }

    Q_INVOKABLE QVariantMap get(int row) const;
    Q_INVOKABLE int indexOfId(const QString& id) const;
    Q_INVOKABLE void setDefault(const QString& id);
    Q_INVOKABLE void remove(const QString& id);
    Q_INVOKABLE void refresh(const QString& id);
    Q_INVOKABLE void move(const QString& id, int delta);
    Q_INVOKABLE QString addOffline(const QString& name);  // "" = deu certo, senão o motivo
    Q_INVOKABLE void startLogin();
    Q_INVOKABLE void cancelLogin();
    Q_INVOKABLE void openLoginPage();     // abre microsoft.com/link (com o código) no navegador
    Q_INVOKABLE void openBrowserLogin();  // fluxo pelo navegador (volta pro app em 127.0.0.1)
    Q_INVOKABLE void copyText(const QString& text);

    MinecraftAccountPtr accountById(const QString& id) const;

   signals:
    void countChanged();
    void defaultChanged();
    void revisionChanged();
    void loginChanged();
    void loginFinished(bool ok, const QString& name);
    void message(const QString& text);

   private:
    void reset();
    void loginFailed(const QString& reason);
    void loginSucceeded();
    QList<MinecraftAccountPtr> m_list;
    int m_revision = 0;

    MinecraftAccountPtr m_loginAccount;
    shared_qobject_ptr<AuthFlow> m_browserFlow;
    shared_qobject_ptr<AuthFlow> m_deviceFlow;
    bool m_loginActive = false;
    QString m_loginCode, m_loginLink, m_loginStatus, m_loginError;
    QUrl m_loginBrowserUrl;
};

// Skins de uma conta (a padrão, se accountId ficar vazio).
class SkinsData : public QAbstractListModel {
    Q_OBJECT
    Q_PROPERTY(QString accountId READ accountId WRITE setAccountId NOTIFY accountChanged)
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
    Q_PROPERTY(bool ready READ ready NOTIFY accountChanged)        // conta Microsoft com perfil (dá pra mexer em skin)
    Q_PROPERTY(QString accountName READ accountName NOTIFY accountChanged)
    Q_PROPERTY(QString currentKey READ currentKey NOTIFY listChanged)  // skin em uso agora na conta
    Q_PROPERTY(QString currentCape READ currentCape NOTIFY accountChanged)
    Q_PROPERTY(QString currentModel READ currentModel NOTIFY accountChanged)  // "classic" / "slim"
    Q_PROPERTY(QVariantList capes READ capes NOTIFY capesChanged)
    Q_PROPERTY(int count READ count NOTIFY listChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(QString busyText READ busyText NOTIFY busyChanged)
   public:
    enum Roles { KeyRole = Qt::UserRole + 1, PathRole, ModelRole, CapeRole, CurrentRole, RevRole };
    explicit SkinsData(QObject* parent = nullptr);
    ~SkinsData() override;

    int rowCount(const QModelIndex& parent = QModelIndex()) const override;
    QVariant data(const QModelIndex& index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    QString accountId() const { return m_accountId; }
    void setAccountId(const QString& id);
    bool active() const { return m_active; }
    void setActive(bool a);
    bool ready() const;
    QString accountName() const;
    QString currentKey() const;
    QString currentCape() const;
    QString currentModel() const;
    QVariantList capes() const { return m_capes; }
    int count() const { return rowCount(); }
    bool busy() const { return m_busy; }
    QString busyText() const { return m_busyText; }

    Q_INVOKABLE QVariantMap get(int row) const;
    Q_INVOKABLE int indexOfKey(const QString& key) const;
    // URL de imagem da prévia (frente/costas) pra QML: skin no tamanho real, quem amplia é a tela sem suavizar
    Q_INVOKABLE QString viewUrl(const QString& key, const QString& side, const QString& model, const QString& capeId) const;
    Q_INVOKABLE QUrl localUrl(const QString& path) const { return QUrl::fromLocalFile(path); }
    Q_INVOKABLE QString browseFile();                    // escolhe PNG e copia pra pasta de skins; devolve a chave
    Q_INVOKABLE void importUrl(const QString& url);       // baixa PNG de um link
    Q_INVOKABLE void importUser(const QString& name);
    Q_INVOKABLE void confirmUser();
    Q_INVOKABLE void importOrbis(const QString& name, const QString& model);
    Q_INVOKABLE bool removeSkin(const QString& key);
    Q_INVOKABLE bool renameSkin(const QString& key, const QString& name);
    Q_INVOKABLE void apply(const QString& key, const QString& model, const QString& capeId);
    Q_INVOKABLE void resetSkin();
    Q_INVOKABLE void openFolder();
    Q_INVOKABLE void reload();

   signals:
    void accountChanged();
    void activeChanged();
    void listChanged();
    void capesChanged();
    void busyChanged();
    void message(const QString& text);
    void applied();
    void found(const QString& name, const QString& path, const QString& model);
    void imported(const QString& key);

   private:
    MinecraftAccountPtr account() const;
    void rebuild();
    void loadCapes();
    void setBusy(bool b, const QString& text = {});
    QTemporaryDir m_temp;
    QString m_user, m_variant;
    QString addImage(const QImage& img, const QString& base, const QString& variant = {});
    QString skinsDir() const;
    QString m_accountId;
    bool m_active = false;
    std::unique_ptr<SkinList> m_list;
    QVariantList m_capes;
    bool m_busy = false;
    QString m_busyText;
    int m_rev = 0;
};

class AccountFaceProvider : public QQuickImageProvider {
   public:
    AccountFaceProvider() : QQuickImageProvider(QQuickImageProvider::Image) {}
    QImage requestImage(const QString& id, QSize* size, const QSize& requested) override;
};

// image://skinview/<front|back>/<classic|slim>/<caminho da skin b64>/<caminho da capa b64 ou ->
class SkinViewProvider : public QQuickImageProvider {
   public:
    SkinViewProvider() : QQuickImageProvider(QQuickImageProvider::Image) {}
    QImage requestImage(const QString& id, QSize* size, const QSize& requested) override;
    static QImage render(const QImage& skin, bool back, bool slim, const QImage& cape);
};

// image://cape/<caminho b64>: frente da capa (10x16)
class CapeProvider : public QQuickImageProvider {
   public:
    CapeProvider() : QQuickImageProvider(QQuickImageProvider::Image) {}
    QImage requestImage(const QString& id, QSize* size, const QSize& requested) override;
};

// image://qr/<texto>: QR code, 1 pixel por módulo (a tela amplia sem suavizar)
class QrProvider : public QQuickImageProvider {
   public:
    QrProvider() : QQuickImageProvider(QQuickImageProvider::Image) {}
    QImage requestImage(const QString& id, QSize* size, const QSize& requested) override;
};
