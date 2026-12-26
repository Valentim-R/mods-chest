// SPDX-License-Identifier: GPL-3.0-only
#include "QmlUi.h"

#include <cmath>

#include <QKeyEvent>
#include <QKeySequence>
#include <QMouseEvent>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QFontDatabase>
#include <QJsonDocument>
#include <QJsonObject>
#include <QQmlApplicationEngine>
#include <QDialog>
#include <QQmlContext>
#include <QQmlExpression>
#include <QQmlEngine>
#include <QQuickImageProvider>
#include <QQuickWindow>
#include <QStandardPaths>
#include <QSurfaceFormat>
#include <QTimer>

#include "Application.h"
#include "BaseInstance.h"
#include "DesktopServices.h"
#include "FileSystem.h"
#include "InstanceList.h"
#include "InstanceData.h"
#include "Discover.h"
#include "LibraryModel.h"
#include "QmlAccounts.h"
#include "SkinView3D.h"
#include "QmlNewInstance.h"
#include "QmlPrefs.h"
#include "QmlInstanceExtras.h"
#include "QmlTasks.h"
#include "QmlAsk.h"
#include "SmoothGradient.h"
#include "MMCTime.h"
#include "icons/IconList.h"
#include "minecraft/auth/AccountList.h"
#include "minecraft/auth/MinecraftAccount.h"
#include "settings/SettingsObject.h"

#ifndef QMLUI_APP_NAME
#define QMLUI_APP_NAME "Orbis"
#endif

// ---------------------------------------------------------------- tema

namespace {
// Orbis · Violeta. "primary" é o destaque lilás de texto e foco.
// O violeta mais escuro de "action" dá contraste ao texto branco dos botões.
const QList<QPair<const char*, const char*>> kPixel = {
    { "background", "#000000" },
    { "surfaceContainerLowest", "#000000" },
    { "surfaceContainerLow", "#100E19" },
    { "surfaceContainer", "#191625" },
    { "surfaceContainerHigh", "#231F31" },
    { "surfaceContainerHighest", "#302941" },
    { "surfaceBright", "#655098" },
    { "onSurface", "#F4F1FA" },
    { "onSurfaceVariant", "#BAB6CC" },
    { "outline", "#ADA5C1" },
    { "outlineVariant", "#393052" },
    { "edge", "#0C0816" },
    { "field", "#100E1B" },
    { "fieldEdge", "#2A253C" },
    { "checkEdge", "#544C63" },
    { "checkFill", "#574088" },
    { "selectionEdge", "#64508D" },
    { "primary", "#BB99FF" },
    { "onPrimary", "#100D1C" },
    { "primaryContainer", "#3A2C62" },
    { "onPrimaryContainer", "#F4F1FA" },
    { "secondary", "#BAB6CC" },
    { "secondaryContainer", "#28203F" },
    { "onSecondaryContainer", "#F4F1FA" },
    { "tertiary", "#FFDA92" },
    { "tertiaryContainer", "#574088" },
    { "onTertiaryContainer", "#F4F1FA" },
    { "success", "#58E1CB" },
    { "successContainer", "#183334" },
    { "error", "#FF798B" },
    { "errorContainer", "#402033" },
    { "onError", "#100D1C" },
    { "onErrorContainer", "#FFD9E2" },

    { "action", "#7040D9" },
    { "actionHover", "#7D50E2" },
    { "actionPressed", "#5528AC" },
    { "onAction", "#FFFFFF" },
    { "onControl", "#FFFFFF" },
    // texto sobre as artes (sempre escurecidas), nos dois temas
    { "onArt", "#F4F1FA" },
    { "onArtVariant", "#BAB6CC" },
    { "controlHover", "#4D3B7A" },
    { "controlPressed", "#2B2049" },
    { "successHover", "#88F0DE" },
    { "successPressed", "#35B8A7" },
    { "errorHover", "#FF99A8" },
    { "errorPressed", "#E85B71" },
    { "disabled", "#272433" },
    { "onDisabled", "#B6AFCB" },
};

// ---- cores do sistema: o mesmo arquivo de cores (formato do KDE) que pinta os outros programas Qt

using SchemeFile = QHash<QString, QColor>;  // "Colors:Window/BackgroundNormal" -> cor

SchemeFile readScheme(const QString& path)
{
    SchemeFile out;
    QFile f(path);
    if (path.isEmpty() || !f.open(QIODevice::ReadOnly))
        return out;
    QString group;
    const auto lines = QString::fromUtf8(f.readAll()).split('\n');
    for (const auto& raw : lines) {
        const auto line = raw.trimmed();
        if (line.startsWith('[')) {
            group = line.mid(1, line.size() - 2);
            continue;
        }
        const auto eq = line.indexOf('=');
        if (eq <= 0 || line.startsWith('#') || !group.startsWith("Colors:"))
            continue;
        const auto value = line.mid(eq + 1).trimmed();
        QColor c;
        if (value.startsWith('#')) {
            c = QColor(value);
        } else {  // o KDE grava "r,g,b"
            const auto rgb = value.split(',');
            if (rgb.size() >= 3)
                c = QColor(rgb[0].toInt(), rgb[1].toInt(), rgb[2].toInt());
        }
        if (c.isValid())
            out.insert(group + '/' + line.left(eq).trimmed(), c);
    }
    return out;
}

QColor mix(const QColor& a, const QColor& b, double t)
{
    return QColor::fromRgbF(float(a.redF() + (b.redF() - a.redF()) * t), float(a.greenF() + (b.greenF() - a.greenF()) * t),
                            float(a.blueF() + (b.blueF() - a.blueF()) * t));
}

double luminance(const QColor& c)
{
    auto lin = [](double v) { return v <= 0.04045 ? v / 12.92 : std::pow((v + 0.055) / 1.055, 2.4); };
    return 0.2126 * lin(c.redF()) + 0.7152 * lin(c.greenF()) + 0.0722 * lin(c.blueF());
}

double contrast(const QColor& a, const QColor& b)
{
    const double x = luminance(a), y = luminance(b);
    return (qMax(x, y) + 0.05) / (qMin(x, y) + 0.05);
}

// aproxima a cor de "towards" até dar leitura sobre o fundo
QColor readable(QColor c, const QColor& on, const QColor& towards)
{
    for (int i = 0; i < 20 && contrast(c, on) < 4.5; i++)
        c = mix(c, towards, 0.12);
    return c;
}

// Monta todas as cores da interface a partir das poucas do esquema. Vazio = o arquivo não serve.
QVariantMap systemPalette(const SchemeFile& f)
{
    const auto bg = f.value("Colors:View/BackgroundNormal"), win = f.value("Colors:Window/BackgroundNormal"),
               btn = f.value("Colors:Button/BackgroundNormal"), fg = f.value("Colors:View/ForegroundNormal"),
               focus = f.value("Colors:View/DecorationFocus"), sel = f.value("Colors:Selection/BackgroundNormal"),
               selText = f.value("Colors:Selection/ForegroundNormal");
    for (const auto& c : { bg, win, btn, fg, focus, sel, selText })
        if (!c.isValid())
            return {};
    const QColor black(Qt::black), white(Qt::white);
    const bool dark = luminance(win) < luminance(fg);
    const QColor accent = readable(focus, win, fg);
    // verde, vermelho e amarelo continuam os do Orbis: têm significado, não são decoração
    const QColor good(dark ? "#58E1CB" : "#0B6E61"), bad(dark ? "#FF798B" : "#B82842"), warn(dark ? "#FFDA92" : "#7A5200");
    const QColor ink = dark ? QColor("#100D1C") : white;
    const QColor muted = readable(mix(fg, bg, 0.30), win, fg);
    const QColor control = mix(btn, accent, 0.22);

    QVariantMap m;
    m["background"] = m["surfaceContainerLowest"] = bg;
    m["surfaceContainerLow"] = mix(bg, win, 0.5);
    m["surfaceContainer"] = win;
    m["surfaceContainerHigh"] = btn;
    m["surfaceContainerHighest"] = mix(btn, fg, 0.06);
    m["surfaceBright"] = m["selectionEdge"] = mix(win, accent, 0.5);
    m["onSurface"] = m["onPrimaryContainer"] = m["onSecondaryContainer"] = m["onTertiaryContainer"] = m["onControl"] = fg;
    m["onSurfaceVariant"] = m["secondary"] = muted;
    m["outline"] = mix(bg, fg, 0.62);
    m["outlineVariant"] = mix(win, fg, 0.16);
    m["edge"] = dark ? mix(bg, black, 0.45) : mix(win, black, 0.42);
    m["field"] = mix(bg, win, 0.4);
    m["fieldEdge"] = mix(win, fg, 0.12);
    m["checkEdge"] = mix(win, fg, 0.35);
    m["checkFill"] = m["tertiaryContainer"] = mix(win, accent, 0.35);
    m["primary"] = accent;
    m["onPrimary"] = m["onError"] = ink;
    m["primaryContainer"] = control;
    m["controlHover"] = mix(btn, accent, 0.34);
    m["controlPressed"] = mix(btn, accent, 0.12);
    m["secondaryContainer"] = mix(win, accent, 0.15);
    m["tertiary"] = warn;
    m["success"] = good;
    m["successHover"] = mix(good, white, 0.25);
    m["successPressed"] = mix(good, black, 0.2);
    m["successContainer"] = mix(win, good, 0.18);
    m["error"] = bad;
    m["errorHover"] = mix(bad, white, 0.2);
    m["errorPressed"] = mix(bad, black, 0.15);
    m["errorContainer"] = mix(win, bad, 0.2);
    m["onErrorContainer"] = readable(mix(bad, fg, 0.6), mix(win, bad, 0.2), fg);
    m["action"] = sel;
    m["actionHover"] = mix(sel, white, 0.15);
    m["actionPressed"] = mix(sel, black, 0.18);
    m["onAction"] = contrast(selText, sel) >= 4.5 ? selText : contrast(black, sel) > contrast(white, sel) ? black : white;
    m["disabled"] = mix(win, fg, 0.07);
    m["onDisabled"] = mix(win, fg, 0.55);
    return m;
}

QString configHome()
{
    const auto dir = qEnvironmentVariable("XDG_CONFIG_HOME");
    return dir.isEmpty() ? QDir::homePath() + "/.config" : dir;
}
}  // namespace

QmlTheme::QmlTheme(QObject* parent) : QObject(parent)
{
    // fontes do design system, sempre embutidas: Inter no texto, Prism Bits nos títulos de seção
    auto load = [](const char* file) {
        int id = QFontDatabase::addApplicationFont(QString(":/qmlui/fonts/%1.ttf").arg(file));
        auto families = id >= 0 ? QFontDatabase::applicationFontFamilies(id) : QStringList();
        return families.isEmpty() ? QFontDatabase::systemFont(QFontDatabase::GeneralFont).family() : families.first();
    };
    m_font = load("Inter");
    m_pixelFont = load("PrismBits");

    // quem troca de tema costuma mexer em vários arquivos seguidos: espera assentar e lê uma vez só
    m_settle.setSingleShot(true);
    m_settle.setInterval(150);
    connect(&m_settle, &QTimer::timeout, this, &QmlTheme::reload);
    connect(&m_watcher, &QFileSystemWatcher::fileChanged, &m_settle, qOverload<>(&QTimer::start));
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, &m_settle, qOverload<>(&QTimer::start));
    reload();
}

// De onde vêm as cores do sistema: qtengine (Caelestia e outros) ou, sem ele, o próprio KDE.
// Lemos o arquivo em vez da paleta do Qt porque o AppImage usa um Qt próprio, sem os plugins de tema do sistema.
QString QmlTheme::schemePath()
{
#if defined(Q_OS_WIN) || defined(Q_OS_MACOS)
    return qEnvironmentVariable("PRISMFORK_SCHEME");
#else
    const auto env = qEnvironmentVariable("PRISMFORK_SCHEME");
    if (!env.isEmpty())
        return env;
    QFile config(configHome() + "/qtengine/config.json");
    if (config.open(QIODevice::ReadOnly)) {
        auto path = QJsonDocument::fromJson(config.readAll()).object().value("theme").toObject().value("colorScheme").toString();
        if (path.startsWith("~/"))
            path = QDir::homePath() + path.mid(1);
        if (QFileInfo::exists(path))
            return path;
    }
    return configHome() + "/kdeglobals";
#endif
}

void QmlTheme::rewatch(const QString& scheme)
{
    QStringList want;
    for (const auto& path : { scheme, configHome() + "/qtengine/config.json" }) {
        const QFileInfo fi(path);
        if (path.isEmpty())
            continue;
        if (fi.exists())
            want << path;  // regravado no lugar
        if (fi.dir().exists() && fi.absolutePath() != configHome())
            want << fi.absolutePath();  // trocado por um arquivo novo
    }
    want.removeDuplicates();
    const auto have = m_watcher.files() + m_watcher.directories();
    for (const auto& path : have)
        if (!want.contains(path))
            m_watcher.removePath(path);
    for (const auto& path : want)
        if (!have.contains(path))
            m_watcher.addPath(path);
}

void QmlTheme::reload()
{
    const auto path = schemePath();
    rewatch(path);
    const auto system = systemPalette(readScheme(path));
    const bool wanted = APPLICATION->settings()->get("QmlPalette").toString() == "system";
    // arquivo pego no meio da gravação: fica com as cores atuais, o vigia avisa de novo quando terminar
    if (system.isEmpty() && wanted && m_fromSystem && QFileInfo::exists(path))
        return;

    QVariantMap out;
    for (const auto& [k, v] : kPixel)
        out.insert(k, QColor(v));
    const bool fromSystem = wanted && !system.isEmpty();
    if (fromSystem)
        out.insert(system);
    if (out == m_colors && fromSystem == m_fromSystem && m_hasSystem == !system.isEmpty())
        return;
    m_colors = out;
    m_fromSystem = fromSystem;
    m_hasSystem = !system.isEmpty();
    emit changed();
}

// ---------------------------------------------------------------- ícones das instâncias

// Mantém a máscara original dos ícones pixelados também nos botões claros.
class TintedIconProvider : public QQuickImageProvider {
   public:
    TintedIconProvider() : QQuickImageProvider(QQuickImageProvider::Image) {}
    QImage requestImage(const QString& id, QSize* size, const QSize&) override
    {
        const auto parts = id.split('/');
        if (parts.size() != 2)
            return {};
        const QColor tint("#" + parts.first());
        QImage icon(":/qmlui/pixel/" + parts.last() + ".png");
        if (icon.isNull() || !tint.isValid())
            return {};
        // Converte os tons da versão branca em opacidade para preservar o relevo.
        icon = icon.convertToFormat(QImage::Format_ARGB32);
        for (int y = 0; y < icon.height(); ++y) {
            auto* row = reinterpret_cast<QRgb*>(icon.scanLine(y));
            for (int x = 0; x < icon.width(); ++x) {
                const int alpha = qAlpha(row[x]) * qGray(row[x]) / 255;
                row[x] = qRgba(tint.red(), tint.green(), tint.blue(), alpha);
            }
        }
        if (size)
            *size = icon.size();
        return icon;
    }
};

class InstanceIconProvider : public QQuickImageProvider {
   public:
    InstanceIconProvider() : QQuickImageProvider(QQuickImageProvider::Pixmap) {}
    QPixmap requestPixmap(const QString& id, QSize* size, const QSize& requested) override
    {
        // devolve o tamanho nativo do ícone; quem amplia é o QML (com smooth:false, pixel art fica nítida)
        Q_UNUSED(requested);
        auto icon = APPLICATION->icons()->getIcon(id);
        QSize best(128, 128);
        const auto sizes = icon.availableSizes();
        if (!sizes.isEmpty()) {
            best = sizes.first();
            for (const auto& sz : sizes)
                if (sz.width() > best.width())
                    best = sz;
        }
        auto pix = icon.pixmap(best);
        if (size)
            *size = pix.size();
        return pix;
    }
};

// ---------------------------------------------------------------- ponte

QmlBridge::QmlBridge(QObject* parent) : QObject(parent)
{
    auto accounts = APPLICATION->accounts();
    connect(accounts, &AccountList::defaultAccountChanged, this, &QmlBridge::accountChanged);
    connect(accounts, &QAbstractItemModel::dataChanged, this, &QmlBridge::accountChanged);
    connect(accounts, &QAbstractItemModel::rowsRemoved, this, &QmlBridge::accountChanged);
    connect(accounts, &QAbstractItemModel::modelReset, this, &QmlBridge::accountChanged);
    connect(APPLICATION->instances(), &QAbstractItemModel::dataChanged, this, &QmlBridge::totalPlayedChanged);
}

QString QmlBridge::appName() const
{
    return QStringLiteral(QMLUI_APP_NAME);
}

QString QmlBridge::accountName() const
{
    auto acc = APPLICATION->accounts()->defaultAccount();
    return acc ? acc->profileName() : QString();
}

QString QmlBridge::accountKind() const
{
    auto acc = APPLICATION->accounts()->defaultAccount();
    if (!acc)
        return tr("Nenhuma conta");
    return acc->accountType() == AccountType::Offline ? tr("Conta offline") : tr("Conta Microsoft");
}

QString QmlBridge::totalPlayed() const
{
    auto secs = APPLICATION->instances()->getTotalPlayTime();
    return secs > 0 ? Time::prettifyDuration(secs, true) : QString();
}

QString QmlBridge::selectedId() const
{
    return APPLICATION->settings()->get("SelectedInstance").toString();
}

void QmlBridge::setSelectedId(const QString& id)
{
    if (id == selectedId())
        return;
    APPLICATION->settings()->set("SelectedInstance", id);
    emit selectedIdChanged();
}

bool QmlBridge::play(const QString& id)
{
    auto inst = APPLICATION->instances()->getInstanceById(id);
    if (!inst)
        return false;
    setSelectedId(id);
    // mesmo caminho do botão "Launch" da interface antiga: usa a conta padrão já configurada
    return APPLICATION->launch(inst);
}

bool QmlBridge::stop(const QString& id)
{
    auto inst = APPLICATION->instances()->getInstanceById(id);
    return inst && inst->isRunning() && APPLICATION->kill(inst);
}

void QmlBridge::openInstance(const QString& id, const QString& page)
{
    if (auto inst = APPLICATION->instances()->getInstanceById(id))
        APPLICATION->showInstanceWindow(inst, page);
}

void QmlBridge::openFolder(const QString& id)
{
    if (auto inst = APPLICATION->instances()->getInstanceById(id))
        DesktopServices::openPath(inst->instanceRoot(), true);
}

void QmlBridge::openClassic()
{
    APPLICATION->showMainWindow();
}

void QmlBridge::openSettings(const QString& page)
{
    APPLICATION->ShowGlobalSettings(nullptr, page);
}

void QmlBridge::openAccounts()
{
    APPLICATION->ShowGlobalSettings(nullptr, "accounts");
}

// ---------------------------------------------------------------- diálogos antigos (Widgets)

// Os diálogos do Prism (Aguarde..., download, login, configurações) são criados sem pai quando a janela
// principal é QML. Sem pai, o Hyprland/Windows tratam como janela normal (lado a lado). Aqui, antes de
// cada diálogo aparecer, ligamos ele à janela QML como "filho" (transient) e modal: aí flutua e centraliza.
class DialogParenter : public QObject {
   public:
    DialogParenter(QQuickWindow* main, QObject* parent) : QObject(parent), m_main(main) {}
    bool eventFilter(QObject* obj, QEvent* ev) override
    {
        if (ev->type() == QEvent::Show && m_main && m_main->isVisible()) {
            auto w = qobject_cast<QWidget*>(obj);
            if (w && w->isWindow() && !w->parentWidget() && (qobject_cast<QDialog*>(w) || w->windowType() == Qt::Dialog)) {
                if (auto handle = w->windowHandle()) {
                    if (!handle->transientParent())
                        handle->setTransientParent(m_main);
                    if (handle->modality() == Qt::NonModal)
                        handle->setModality(Qt::WindowModal);
                }
            }
        }
        return QObject::eventFilter(obj, ev);
    }

   private:
    QPointer<QQuickWindow> m_main;
};

// ---------------------------------------------------------------- janela

// o qrc está dentro da biblioteca estática Launcher_logic, então precisa ser iniciado na mão (igual ao main.cpp faz com os outros)
static void initQmlUiResources()
{
    Q_INIT_RESOURCE(qmlui);
}

QmlUi::QmlUi(QObject* parent) : QObject(parent) {}

QmlUi::~QmlUi()
{
    delete m_engine;
}

bool QmlUi::enabled()
{
    return qEnvironmentVariable("PRISM_CLASSIC_UI") != "1";
}

bool QmlUi::isVisible() const
{
    return m_window && m_window->isVisible();
}

bool QmlUi::show()
{
    if (!m_engine) {
        initQmlUiResources();
        qmlRegisterType<SmoothGradient>("PrismFork", 1, 0, "SmoothGradient");
        qmlRegisterType<InstanceData>("PrismFork", 1, 0, "InstanceData");
        qmlRegisterUncreatableType<ResourceListModel>("PrismFork", 1, 0, "ResourceListModel", "vem do InstanceData");
        // [descobrir] busca/instalação de modpacks e mods
        qmlRegisterType<SearchModel>("PrismFork", 1, 0, "SearchModel");
        qmlRegisterType<DownloadQueue>("PrismFork", 1, 0, "DownloadQueue");
        qmlRegisterUncreatableType<ProjectInfo>("PrismFork", 1, 0, "ProjectInfo", "vem do SearchModel.open()");
        qmlRegisterUncreatableType<TaskWatcher>("PrismFork", 1, 0, "TaskWatcher", "vem das tarefas");
        m_engine = new QQmlApplicationEngine(this);
        // imagens da internet (logos, galerias) com cache em disco na pasta de dados
        m_engine->setNetworkAccessManagerFactory(new CachedNetworkFactory(FS::PathCombine(APPLICATION->dataRoot(), "cache", "qmlui-net")));
        m_engine->addImageProvider("instanceicon", new InstanceIconProvider);
        m_engine->addImageProvider("tintedicon", new TintedIconProvider);
        m_engine->addImageProvider("packicon", new PackIconProvider);
        auto ctx = m_engine->rootContext();
        QmlPrefs::registerUiSettings();
        auto theme = new QmlTheme(this);
        ctx->setContextProperty("Theme", theme);
        auto bridge = new QmlBridge(this);
        ctx->setContextProperty("Launcher", bridge);
        auto library = new LibraryModel(this);
        ctx->setContextProperty("Library", library);
        ctx->setContextProperty("Installs", InstallCenter::instance());
        // [etapa contas/nova/config] contas e skins, tarefas com progresso, ações da instância, configurações gerais
        qmlRegisterType<SkinsData>("PrismFork", 1, 0, "SkinsData");
        qmlRegisterType<SkinView3D>("PrismFork", 1, 0, "SkinView3D");
        qmlRegisterType<NewInstanceData>("PrismFork", 1, 0, "NewInstanceData");
        qmlRegisterType<InstanceExtras>("PrismFork", 1, 0, "InstanceExtras");
        m_engine->addImageProvider("accountface", new AccountFaceProvider);
        m_engine->addImageProvider("skinview", new SkinViewProvider);
        m_engine->addImageProvider("cape", new CapeProvider);
        m_engine->addImageProvider("qr", new QrProvider);
        ctx->setContextProperty("Accounts", new QmlAccounts(this));
        ctx->setContextProperty("Tasks", new QmlTasks(this));
        auto actions = new QmlActions(this);
        connect(actions, &QmlActions::coverChanged, library, &LibraryModel::refreshArt);
        ctx->setContextProperty("Actions", actions);
        auto prefs = new QmlPrefs(this);
        connect(prefs, &QmlPrefs::uiChanged, theme, &QmlTheme::reload);
        ctx->setContextProperty("Prefs", prefs);
        // [prism-fork] perguntas do motor (atualizar modpack?, mods opcionais...) viram caixinha na tela nova
        auto ask = new QmlAsk(this);
        ask->install();
        ctx->setContextProperty("Ask", ask);
        // instância nova/copiada/importada: o motor pede pra selecionar; a biblioteca nova obedece
        connect(APPLICATION->instances(), &InstanceList::instanceSelectRequest, bridge, [bridge](QString id) { bridge->setSelectedId(id); });
        m_engine->load(QUrl("qrc:/qmlui/Main.qml"));
        if (m_engine->rootObjects().isEmpty()) {
            qCritical() << "QML UI: falhou ao carregar Main.qml, voltando pra interface antiga";
            return false;
        }
        m_window = qobject_cast<QQuickWindow*>(m_engine->rootObjects().first());
        // Ganchos de teste (só agem se a variável existir):
        //   PRISMFORK_SNAPSHOT=/tmp/x.png  -> salva um print da janela após 3 s
        //   PRISMFORK_TEST_PLAY=<id>        -> aperta "Jogar" nessa instância após 2 s
        //   PRISMFORK_TEST_PAGE=<aba>        -> abre a página da instância selecionada nessa aba (mods, shaders,
        //                                      resourcepacks, worlds, shots, settings) após 1 s
        //   PRISMFORK_TEST_VIEW=<n>           -> com a aba shots, abre o print n em tela cheia
        //   PRISMFORK_SNAPSHOT_DELAY=<ms>     -> espera do print (padrão 3000)
        if (auto tab = qEnvironmentVariable("PRISMFORK_TEST_PAGE"); !tab.isEmpty()) {
            QTimer::singleShot(1000, this, [this, bridge, tab] {
                if (!m_window)
                    return;
                QMetaObject::invokeMethod(m_window, "openPage", Q_ARG(QVariant, bridge->selectedId()), Q_ARG(QVariant, tab));
                bool ok = false;
                int view = qEnvironmentVariableIntValue("PRISMFORK_TEST_VIEW", &ok);
                if (ok)
                    if (auto page = m_window->findChild<QObject*>("instPage"))
                        page->setProperty("viewing", view);
            });
        }
        //   PRISMFORK_TEST_JS=<expressão>      -> roda uma expressão JS no contexto da janela após 2,5 s (testes)
        if (auto js = qEnvironmentVariable("PRISMFORK_TEST_JS"); !js.isEmpty()) {
            QTimer::singleShot(2500, this, [this, js] {
                if (!m_window)
                    return;
                QQmlExpression expr(qmlContext(m_window), m_window, js);
                auto result = expr.evaluate();
                qDebug() << "QML UI test js:" << js << "->" << result << (expr.hasError() ? expr.error().toString() : QString());
            });
        }
        //   PRISMFORK_TEST_STEPS=<arquivo>     -> roteiro: cada linha "<ms>|<expressão JS>" ou "<ms>|SNAP <png>"
        //                                         (ms contados desde a abertura; "#" = comentário). Vários prints numa abertura só.
        if (auto steps = qEnvironmentVariable("PRISMFORK_TEST_STEPS"); !steps.isEmpty()) {
            QFile f(steps);
            if (f.open(QIODevice::ReadOnly | QIODevice::Text)) {
                const auto lines = QString::fromUtf8(f.readAll()).split('\n');
                for (const auto& line : lines) {
                    if (line.trimmed().isEmpty() || line.trimmed().startsWith('#'))
                        continue;
                    int bar = line.indexOf('|');
                    if (bar < 0)
                        continue;
                    int ms = line.left(bar).trimmed().toInt();
                    QString what = line.mid(bar + 1).trimmed();
                    QTimer::singleShot(ms, this, [this, what] {
                        if (!m_window)
                            return;
                        if (what.startsWith("SNAP ")) {
                            m_window->grabWindow().save(what.mid(5).trimmed());
                            qDebug() << "QML UI test snap" << what.mid(5);
                            return;
                        }
                        // "KEY <tecla>" (ex.: KEY Down) e "CLICK x y" / "DBL x y" / "MOVE x y": entrada de verdade
                        if (what.startsWith("KEY ")) {
                            const int key = QKeySequence(what.mid(4).trimmed())[0].key();
                            for (auto type : { QEvent::KeyPress, QEvent::KeyRelease }) {
                                QKeyEvent ev(type, key, Qt::NoModifier);
                                QCoreApplication::sendEvent(m_window, &ev);
                            }
                            return;
                        }
                        const auto words = what.split(' ');
                        if (words.size() == 3 && (words[0] == "CLICK" || words[0] == "DBL" || words[0] == "MOVE")) {
                            const QPointF pos(words[1].toDouble(), words[2].toDouble());
                            auto mouse = [this, pos](QEvent::Type type, Qt::MouseButton button, Qt::MouseButtons buttons) {
                                QMouseEvent ev(type, pos, m_window->mapToGlobal(pos), button, buttons, Qt::NoModifier);
                                QCoreApplication::sendEvent(m_window, &ev);
                            };
                            mouse(QEvent::MouseMove, Qt::NoButton, Qt::NoButton);
                            if (words[0] == "MOVE")
                                return;
                            mouse(QEvent::MouseButtonPress, Qt::LeftButton, Qt::LeftButton);
                            mouse(QEvent::MouseButtonRelease, Qt::LeftButton, Qt::NoButton);
                            if (words[0] == "DBL") {
                                mouse(QEvent::MouseButtonPress, Qt::LeftButton, Qt::LeftButton);
                                mouse(QEvent::MouseButtonDblClick, Qt::LeftButton, Qt::LeftButton);
                                mouse(QEvent::MouseButtonRelease, Qt::LeftButton, Qt::NoButton);
                            }
                            return;
                        }
                        // "DRAG x1 y1 x2 y2": arrasta em 12 passos de 16 ms e solta em movimento
                        if (words.size() == 5 && words[0] == "DRAG") {
                            const QPointF from(words[1].toDouble(), words[2].toDouble()), to(words[3].toDouble(), words[4].toDouble());
                            for (int i = 0; i <= 13; ++i) {
                                QTimer::singleShot(i * 16, this, [this, from, to, i] {
                                    const QPointF pos = from + (to - from) * (qMin(i, 12) / 12.0);
                                    const auto type = i == 0 ? QEvent::MouseButtonPress : i == 13 ? QEvent::MouseButtonRelease : QEvent::MouseMove;
                                    QMouseEvent ev(type, pos, m_window->mapToGlobal(pos), i == 0 || i == 13 ? Qt::LeftButton : Qt::NoButton,
                                                   i == 13 ? Qt::NoButton : Qt::LeftButton, Qt::NoModifier);
                                    QCoreApplication::sendEvent(m_window, &ev);
                                });
                            }
                            return;
                        }
                        QQmlExpression expr(qmlContext(m_window), m_window, what);
                        auto result = expr.evaluate();
                        qDebug() << "QML UI test step:" << what << "->" << result << (expr.hasError() ? expr.error().toString() : QString());
                    });
                }
            }
        }
        if (auto shot = qEnvironmentVariable("PRISMFORK_SNAPSHOT"); !shot.isEmpty()) {
            bool okDelay = false;
            int delay = qEnvironmentVariableIntValue("PRISMFORK_SNAPSHOT_DELAY", &okDelay);
            QTimer::singleShot(okDelay ? delay : 3000, this, [this, shot] {
                if (m_window)
                    m_window->grabWindow().save(shot);
            });
        }
        //   PRISMFORK_TEST_DIALOG=1          -> abre as configurações (diálogo antigo) após 4 s
        if (qEnvironmentVariable("PRISMFORK_TEST_DIALOG") == "1") {
            QTimer::singleShot(4000, bridge, [bridge] { bridge->openSettings(); });
        }
        if (auto id = qEnvironmentVariable("PRISMFORK_TEST_PLAY"); !id.isEmpty()) {
            QTimer::singleShot(2000, bridge, [bridge, id] { qDebug() << "QML UI test play" << id << bridge->play(id); });
        }
        if (m_window) {
            // Minimizar no Windows mantém a janela viva. Libere a cena e o dispositivo
            // gráfico depois da animação, sem reconstruí-los em trocas rápidas de janela.
            m_window->setPersistentSceneGraph(false);
            m_window->setPersistentGraphics(false);
            auto releaseTimer = new QTimer(m_window);
            releaseTimer->setSingleShot(true);
            releaseTimer->setInterval(500);
            connect(m_window, &QWindow::visibilityChanged, releaseTimer, [releaseTimer](QWindow::Visibility visibility) {
                if (visibility == QWindow::Minimized || visibility == QWindow::Hidden)
                    releaseTimer->start();
                else
                    releaseTimer->stop();
            });
            connect(releaseTimer, &QTimer::timeout, this, [this] {
                if (!m_window || m_window->isExposed())
                    return;
                m_window->releaseResources();
                m_engine->collectGarbage();
                m_engine->trimComponentCache();
            });
            // 8 bits por cor: sem isso o driver pode escolher 16 bits (RGB565) e todo degradê vira faixa
            QSurfaceFormat fmt = m_window->requestedFormat();
            fmt.setRedBufferSize(8);
            fmt.setGreenBufferSize(8);
            fmt.setBlueBufferSize(8);
            fmt.setAlphaBufferSize(8);
            m_window->setFormat(fmt);
            m_window->setIcon(APPLICATION->logo());
            qApp->installEventFilter(new DialogParenter(m_window, this));
            connect(m_window, &QWindow::visibleChanged, this, [this](bool visible) {
                if (visible)
                    emit opened();
                else
                    emit closed();
            });
        }
    }
    if (!m_window)
        return false;
    m_window->show();
    m_window->raise();
    m_window->requestActivate();
    return true;
}
