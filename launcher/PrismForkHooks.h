// SPDX-License-Identifier: GPL-3.0-only
// [prism-fork] Ganchos pra interface nova (QML) responder perguntas que o motor fazia com janelas antigas.
// Sem a interface nova (ou PRISM_CLASSIC_UI=1) os ganchos ficam vazios e tudo segue com os diálogos de sempre.
#pragma once

#include <QStringList>
#include <functional>

class QWidget;

namespace PrismForkHooks {
// Pergunta com botões. Devolve o índice do botão escolhido (-1 = fechou sem escolher).
using AskFn = std::function<int(const QString& title, const QString& text, const QStringList& buttons)>;
// Lista de marcar. Devolve false se cancelou; em "chosen" vêm os itens marcados.
using PickFn = std::function<bool(const QString& title, const QString& text, const QStringList& items, QStringList& chosen)>;

extern AskFn ask;
extern PickFn pick;

// Mods opcionais de um modpack (antes: OptionalModDialog). false = cancelou.
bool pickOptionalMods(QWidget* parent, const QStringList& files, QStringList& chosen);
}  // namespace PrismForkHooks
