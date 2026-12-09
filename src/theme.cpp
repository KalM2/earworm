// Theme watching follows Omacut (MIT, David Heinemeier Hansson).
#include "theme.h"

#include <QColor>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSettings>
#include <QRegularExpression>
#include <QStandardPaths>
#include <algorithm>
#include <cmath>

namespace {

struct PaletteDefinition {
    const char *id;
    const char *name;
    const char *background;
    const char *accent;
    bool light;
};

const QList<PaletteDefinition> &paletteDefinitions() {
    static const QList<PaletteDefinition> definitions{
        {"brutalism", "Brutalism", "#F4F0E6", "#FFD400", true},
        {"brutalism-dark", "Brutalism Dark", "#111111", "#FFD400", false},
        {"catppuccin", "Catppuccin", "#1e1e2e", "#89b4fa", false},
        {"nord", "Nord", "#2e3440", "#8aa8c5", false},
        {"gruvbox", "Gruvbox", "#282828", "#7daea3", false}
    };
    return definitions;
}

bool hasPalette(const QString &id) {
    return id == "neo-brutalism"
        || std::any_of(paletteDefinitions().cbegin(), paletteDefinitions().cend(),
                       [&id](const PaletteDefinition &palette) { return id == QLatin1String(palette.id); });
}

const PaletteDefinition *findPalette(const QString &id) {
    const auto &definitions = paletteDefinitions();
    const auto it = std::find_if(definitions.cbegin(), definitions.cend(),
                                 [&id](const PaletteDefinition &palette) {
                                     return id == QLatin1String(palette.id);
                                 });
    return it == definitions.cend() ? nullptr : &*it;
}

QString paletteSettingsFile() {
    return QStandardPaths::writableLocation(QStandardPaths::AppConfigLocation) + "/appearance.ini";
}

}

Theme::Theme(const QString &directory, QObject *parent, const QString &hyprctl)
    : QObject(parent),
      m_directory(directory.isEmpty() ? QDir::homePath() + "/.local/state/omarchy/current" : directory) {
    QSettings settings(paletteSettingsFile(), QSettings::IniFormat);
    const QString selectedPalette = settings.value("appearance/palette", m_paletteId).toString();
    if (hasPalette(selectedPalette)) {
        m_paletteId = selectedPalette;
        m_savedPaletteId = selectedPalette;
    }
    const QString coverArtMode = settings.value("appearance/coverArtMode", m_coverArtMode).toString();
    if (coverArtMode == "fill" || coverArtMode == "fit")
        m_coverArtMode = coverArtMode;
    const QString chapterTimeMode = settings.value("appearance/chapterTimeMode", m_chapterTimeMode).toString();
    if (chapterTimeMode == "length" || chapterTimeMode == "position")
        m_chapterTimeMode = chapterTimeMode;

    m_debounce.setSingleShot(true);
    m_debounce.setInterval(80);
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, [this] { m_debounce.start(); });
    connect(&m_watcher, &QFileSystemWatcher::fileChanged, this, [this] { m_debounce.start(); });
    connect(&m_debounce, &QTimer::timeout, this, &Theme::reload);

    // Corners follow Hyprland's effective rounding, which themes and personal
    // overrides can both set, so ask hyprctl rather than reading its config.
    // Without Hyprland the corners stay sharp, like Omarchy's default.
    m_hyprctl = !hyprctl.isEmpty() ? hyprctl
              : directory.isEmpty() && !qEnvironmentVariableIsEmpty("HYPRLAND_INSTANCE_SIGNATURE")
                  ? QStandardPaths::findExecutable("hyprctl") : QString();
    m_roundingTimeout.setSingleShot(true);
    m_roundingTimeout.setInterval(500);
    connect(&m_roundingTimeout, &QTimer::timeout, &m_roundingProcess, &QProcess::kill);
    connect(&m_roundingProcess, &QProcess::errorOccurred, this, [this] { m_roundingTimeout.stop(); });
    connect(&m_roundingProcess, &QProcess::finished, this, [this](int code, QProcess::ExitStatus status) {
        m_roundingTimeout.stop();
        const auto value = QJsonDocument::fromJson(m_roundingProcess.readAllStandardOutput()).object().value("int");
        if (code != 0 || status != QProcess::NormalExit || !value.isDouble() || value.toInt(-1) < 0)
            return;
        if (value.toInt() != m_radius) {
            m_radius = value.toInt();
            emit changed();
        }
    });
    m_roundingPoll.setInterval(1000);
    connect(&m_roundingPoll, &QTimer::timeout, this, &Theme::refreshRounding);
    if (!m_hyprctl.isEmpty())
        m_roundingPoll.start();
    reload();
}

Theme::~Theme() {
    if (m_roundingProcess.state() != QProcess::NotRunning) {
        m_roundingProcess.kill();
        m_roundingProcess.waitForFinished(1000);
    }
}

void Theme::refreshRounding() {
    if (m_hyprctl.isEmpty() || m_roundingProcess.state() != QProcess::NotRunning)
        return;
    m_roundingProcess.start(m_hyprctl, {"-j", "getoption", "decoration:rounding"});
    m_roundingTimeout.start();
}

QString Theme::accent() const {
    if (m_paletteId == "neo-brutalism")
        return m_accent;
    const auto *palette = findPalette(m_paletteId);
    return palette ? QLatin1String(palette->accent) : m_accent;
}

bool Theme::brutalist() const {
    return m_paletteId == "brutalism" || m_paletteId == "brutalism-dark";
}

QString Theme::readAccent(const QString &path) {
    QFile file(path);
    if (file.open(QIODevice::ReadOnly)) {
        const QRegularExpression expression(R"re(^\s*accent\s*=\s*["'](#[0-9a-fA-F]{6})["'])re",
                                            QRegularExpression::MultilineOption);
        const auto match = expression.match(QString::fromUtf8(file.readAll()));
        if (match.hasMatch())
            return match.captured(1);
    }
    return "#FFD60A";
}

QString Theme::paletteName() const {
    if (m_paletteId == "neo-brutalism")
        return "Neo Brutalism";
    const auto *palette = findPalette(m_paletteId);
    return palette ? QString::fromLatin1(palette->name) : QStringLiteral("Neo Brutalism");
}

QString Theme::background() const {
    if (m_paletteId == "neo-brutalism")
        return "#f5efde";
    const auto *palette = findPalette(m_paletteId);
    return palette ? QString::fromLatin1(palette->background) : QStringLiteral("#f5efde");
}

QString Theme::surface() const {
    if (m_paletteId == "neo-brutalism")
        return "#fffaf0";
    if (m_paletteId == "brutalism")
        return "#FBF8F0";
    if (m_paletteId == "brutalism-dark")
        return "#1D1D1D";
    const auto *palette = findPalette(m_paletteId);
    if (!palette)
        return "#fffaf0";
    const QColor color(QLatin1String(palette->background));
    return (palette->light ? color.darker(103) : color.lighter(115)).name();
}

QString Theme::foreground() const {
    if (m_paletteId == "neo-brutalism")
        return "#191919";
    if (m_paletteId == "brutalism")
        return "#111111";
    if (m_paletteId == "brutalism-dark")
        return "#F4F0E6";
    return light() ? "#19191b" : "#e5e7eb";
}

QString Theme::muted() const {
    if (m_paletteId == "neo-brutalism")
        return "#665f52";
    if (m_paletteId == "brutalism")
        return "#514F49";
    if (m_paletteId == "brutalism-dark")
        return "#C8C5BC";
    return light() ? "#65656a" : "#a9abb0";
}

QString Theme::overlayColor() const {
    return m_paletteId == "brutalism" ? "#00000066" : "#00000080";
}

QString Theme::interactionBackground() const {
    if (m_paletteId == "brutalism")
        return "#111111";
    if (m_paletteId == "brutalism-dark")
        return "#F4F0E6";
    return accent();
}

QString Theme::interactionForeground() const {
    if (m_paletteId == "brutalism")
        return "#F4F0E6";
    if (m_paletteId == "brutalism-dark")
        return "#111111";
    return accentForeground();
}

QString Theme::uiFontFamily() const {
    return brutalist() ? "JetBrainsMono Nerd Font" : "Inter";
}

QString Theme::displayFontFamily() const {
    return "Syne";
}

QString Theme::monoFontFamily() const {
    return "JetBrainsMono Nerd Font";
}

bool Theme::uppercaseLabels() const {
    return brutalist();
}

qreal Theme::labelLetterSpacing() const {
    return brutalist() ? 0.6 : 0.0;
}

bool Theme::light() const {
    if (m_paletteId == "neo-brutalism")
        return true;
    const auto *palette = findPalette(m_paletteId);
    return palette && palette->light;
}

int Theme::radius() const {
    return brutalist() ? 0 : m_radius;
}

int Theme::borderWidth() const {
    return brutalist() ? 2 : 3;
}

int Theme::strongBorderWidth() const {
    return brutalist() ? 2 : 4;
}

int Theme::thinBorderWidth() const {
    return brutalist() ? 2 : 1;
}

int Theme::shadowOffset() const {
    return brutalist() ? 0 : 8;
}

int Theme::hoverShadowOffset() const {
    return brutalist() ? 0 : 12;
}

int Theme::primaryShadowOffset() const {
    return brutalist() ? 0 : 4;
}

int Theme::primaryHoverShadowOffset() const {
    return brutalist() ? 0 : 8;
}

QVariantList Theme::palettes() const {
    QVariantList result;
    const auto appendDefinition = [&result](const PaletteDefinition &palette) {
        const QColor backgroundColor(QLatin1String(palette.background));
        const QString surfaceColor = palette.id == QLatin1String("brutalism")
            ? QStringLiteral("#FBF8F0")
            : palette.id == QLatin1String("brutalism-dark")
                ? QStringLiteral("#1D1D1D")
                : (palette.light ? backgroundColor.darker(103) : backgroundColor.lighter(115)).name();
        const QString foregroundColor = palette.id == QLatin1String("brutalism")
            ? QStringLiteral("#111111")
            : palette.id == QLatin1String("brutalism-dark")
                ? QStringLiteral("#F4F0E6")
                : palette.light ? QStringLiteral("#19191b") : QStringLiteral("#e5e7eb");
        result.append(QVariantMap{
            {"id", QLatin1String(palette.id)},
            {"name", QLatin1String(palette.name)},
            {"background", QLatin1String(palette.background)},
            {"surface", surfaceColor},
            {"foreground", foregroundColor},
            {"accent", QLatin1String(palette.accent)},
            {"light", palette.light}
        });
    };

    const auto &definitions = paletteDefinitions();
    for (qsizetype i = 0; i < definitions.size(); ++i) {
        if (i == 2) {
            result.append(QVariantMap{
                {"id", "neo-brutalism"},
                {"name", "Neo Brutalism"},
                {"background", "#f5efde"},
                {"surface", "#fffaf0"},
                {"foreground", "#191919"},
                {"accent", m_accent},
                {"light", true}
            });
        }
        appendDefinition(definitions.at(i));
    }
    return result;
}

bool Theme::setPalette(const QString &id) {
    if (!hasPalette(id))
        return false;
    if (m_paletteId == id && m_savedPaletteId == id)
        return true;

    if (m_savedPaletteId != id) {
        const QString configDirectory = QStandardPaths::writableLocation(QStandardPaths::AppConfigLocation);
        if (!QDir().mkpath(configDirectory))
            return false;

        QSettings settings(paletteSettingsFile(), QSettings::IniFormat);
        settings.setValue("appearance/palette", id);
        settings.sync();
        if (settings.status() != QSettings::NoError)
            return false;
        m_savedPaletteId = id;
    }

    if (m_paletteId != id) {
        m_paletteId = id;
        emit changed();
    }
    return true;
}

bool Theme::previewPalette(const QString &id) {
    if (!hasPalette(id))
        return false;
    if (m_paletteId == id)
        return true;

    m_paletteId = id;
    emit changed();
    return true;
}

bool Theme::setCoverArtMode(const QString &mode) {
    if (mode != "fill" && mode != "fit")
        return false;
    if (m_coverArtMode == mode)
        return true;

    const QString configDirectory = QStandardPaths::writableLocation(QStandardPaths::AppConfigLocation);
    if (!QDir().mkpath(configDirectory))
        return false;

    QSettings settings(paletteSettingsFile(), QSettings::IniFormat);
    settings.setValue("appearance/coverArtMode", mode);
    settings.sync();
    if (settings.status() != QSettings::NoError)
        return false;

    m_coverArtMode = mode;
    emit changed();
    return true;
}

bool Theme::setChapterTimeMode(const QString &mode) {
    if (mode != "length" && mode != "position")
        return false;
    if (m_chapterTimeMode == mode)
        return true;

    const QString configDirectory = QStandardPaths::writableLocation(QStandardPaths::AppConfigLocation);
    if (!QDir().mkpath(configDirectory))
        return false;

    QSettings settings(paletteSettingsFile(), QSettings::IniFormat);
    settings.setValue("appearance/chapterTimeMode", mode);
    settings.sync();
    if (settings.status() != QSettings::NoError)
        return false;

    m_chapterTimeMode = mode;
    emit changed();
    return true;
}

// Black or white, whichever reads on the accent (WCAG relative luminance).
QString Theme::accentForeground() const {
    const QColor c(accent());
    auto linear = [](double v) { return v <= .04045 ? v / 12.92 : std::pow((v + .055) / 1.055, 2.4); };
    const double luminance = .2126 * linear(c.redF()) + .7152 * linear(c.greenF()) + .0722 * linear(c.blueF());
    return luminance > .179 ? "black" : "white";
}

void Theme::reload() {
    refreshRounding();
    const auto paths = m_watcher.files() + m_watcher.directories();
    if (!paths.isEmpty())
        m_watcher.removePaths(paths);

    // A theme switch replaces symlinks and files, so watch the parents too and
    // re-arm after every change. Watching the nearest existing ancestor means
    // installing Omarchy later works without restarting the app.
    QString ancestor = m_directory;
    while (!QFileInfo::exists(ancestor) && ancestor != "/")
        ancestor = QFileInfo(ancestor).absolutePath();
    QStringList candidates{ancestor, QFileInfo(ancestor).absolutePath(), m_directory,
                           m_directory + "/theme", m_directory + "/theme/colors.toml"};
    candidates.removeDuplicates();
    for (const auto &path : candidates)
        if (QFileInfo::exists(path))
            m_watcher.addPath(path);

    const auto accent = readAccent(m_directory + "/theme/colors.toml");
    if (accent != m_accent) {
        m_accent = accent;
        emit changed();
    }
}
