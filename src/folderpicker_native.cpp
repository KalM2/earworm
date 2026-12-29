#include "folderpicker.h"

#include <QDir>
#include <QFileDialog>

FolderPicker::FolderPicker(QObject *parent) : QObject(parent) {}

void FolderPicker::openFolder(const QString &title) {
    const QString folder = QFileDialog::getExistingDirectory(
        nullptr, title, QDir::homePath(), QFileDialog::ShowDirsOnly);
    if (folder.isEmpty())
        emit cancelled();
    else
        emit folderSelected(folder);
}
