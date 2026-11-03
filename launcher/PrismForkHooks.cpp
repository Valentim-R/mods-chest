// SPDX-License-Identifier: GPL-3.0-only
#include "PrismForkHooks.h"

#include <QDialog>

#include "ui/pages/modplatform/OptionalModDialog.h"

namespace PrismForkHooks {
AskFn ask;
PickFn pick;

bool pickOptionalMods(QWidget* parent, const QStringList& files, QStringList& chosen)
{
    if (pick)
        return pick(QObject::tr("Mods opcionais"),
                    QObject::tr("Este modpack tem mods opcionais. Marque os que quer instalar (os outros ficam desligados e dá pra ligar depois)."),
                    files, chosen);
    OptionalModDialog dialog(parent, files);
    if (dialog.exec() == QDialog::Rejected)
        return false;
    chosen = dialog.getResult();
    return true;
}
}  // namespace PrismForkHooks
