#include "iconprovider.h"

#include <QColor>
#include <QFile>
#include <QPainter>
#include <QSvgRenderer>
#include <QUrl>
#include <QUrlQuery>

SvgIconProvider::SvgIconProvider()
    : QQuickImageProvider(QQuickImageProvider::Image) {}

QImage SvgIconProvider::requestImage(const QString &id, QSize *size, const QSize &requestedSize) {
    const int queryStart = id.indexOf(QLatin1Char('?'));
    const QString name = id.left(queryStart < 0 ? id.size() : queryStart);
    const QStringList allowed{
        "back", "bookmark", "bookmarks", "chapters", "check", "chevronDown", "close",
        "forward10", "forward30", "minus", "more", "next", "pause", "play", "plus",
        "previous", "rewind10", "rewind30", "settings", "sleep", "speed"
    };
    if (!allowed.contains(name))
        return {};

    const QUrlQuery query(QUrl(QStringLiteral("image://icons/") + id));
    const QColor color(query.queryItemValue("color"));
    if (!color.isValid())
        return {};

    QFile file(QStringLiteral(":/icons/") + name + QStringLiteral(".svg"));
    if (!file.open(QIODevice::ReadOnly))
        return {};
    QSvgRenderer renderer(file.readAll());
    if (!renderer.isValid())
        return {};

    QSize imageSize = requestedSize.isValid() ? requestedSize : QSize(24, 24);
    if (size)
        *size = imageSize;
    QImage image(imageSize, QImage::Format_ARGB32_Premultiplied);
    image.fill(Qt::transparent);
    QPainter painter(&image);
    renderer.render(&painter);
    painter.setCompositionMode(QPainter::CompositionMode_SourceIn);
    painter.fillRect(image.rect(), color);
    return image;
}
