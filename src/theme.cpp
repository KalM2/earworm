#include "theme.h"

#include <QColor>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QJsonDocument>
#include <QJsonObject>
#include <QPalette>
#include <QRegularExpression>
#include <QSettings>
#include <QStandardPaths>
#include <QStyleHints>
#include <QtGlobal>
#include <cmath>

namespace {

QString preferencesFile() {
    return QStandardPaths::writableLocation(QStandardPaths::AppConfigLocation) + "/appearance.ini";
}

QStringList accentPresetIds() {
    return {"terracotta", "ocean", "sage", "plum"};
}

double luminance(const QColor &color) {
    const auto linear = [](double value) {
        return value <= .04045 ? value / 12.92 : std::pow((value + .055) / 1.055, 2.4);
    };
    return .2126 * linear(color.redF()) + .7152 * linear(color.greenF())
         + .0722 * linear(color.blueF());
}

double contrastRatio(const QColor &first, const QColor &second) {
    const double lighter = qMax(luminance(first), luminance(second));
    const double darker = qMin(luminance(first), luminance(second));
    return (lighter + .05) / (darker + .05);
}

QString foregroundForAccent(const QString &accent) {
    const QColor color(accent);
    const QColor dark("#292A27");
    const QColor white("#FFFFFF");
    return (contrastRatio(color, dark) >= contrastRatio(color, white)
        ? dark.name() : white.name()).toUpper();
}

bool paletteIsDark(const QPalette &palette) {
    return luminance(palette.color(QPalette::Window)) > luminance(QColor("#777777"));
}

}

Theme::Theme(const QString &directory, QObject *parent, const QString &hyprctl)
    : QObject(parent) {
#ifdef Q_OS_LINUX
    m_directory = directory.isEmpty()
        ? QDir::homePath() + "/.local/state/omarchy/current" : directory;
    m_followOmarchyAccent = true;
#else
    m_directory = directory;
#endif

    QSettings settings(preferencesFile(), QSettings::IniFormat);
    const QString mode = settings.value("appearance/themeMode", m_themeMode).toString();
    if (mode == "light" || mode == "dark" || mode == "system")
        m_themeMode = mode;
    const QString preset = settings.value("appearance/accentPreset", m_accentPreset).toString();
    if (isValidAccentPreset(preset))
        m_accentPreset = preset;
#ifdef Q_OS_LINUX
    m_followOmarchyAccent = settings.value("appearance/followOmarchyAccent", true).toBool();
#endif
    const QString coverArtMode = settings.value("appearance/coverArtMode", m_coverArtMode).toString();
    if (coverArtMode == "fill" || coverArtMode == "fit")
        m_coverArtMode = coverArtMode;
    const QString chapterTimeMode = settings.value("appearance/chapterTimeMode", m_chapterTimeMode).toString();
    if (chapterTimeMode == "length" || chapterTimeMode == "position")
        m_chapterTimeMode = chapterTimeMode;

    if (QGuiApplication::instance()) {
#if QT_VERSION >= QT_VERSION_CHECK(6, 5, 0)
        const auto scheme = QGuiApplication::styleHints()->colorScheme();
        m_systemDark = scheme == Qt::ColorScheme::Dark
            || (scheme == Qt::ColorScheme::Unknown
                && paletteIsDark(QGuiApplication::palette()));
        connect(QGuiApplication::styleHints(), &QStyleHints::colorSchemeChanged,
                this, [this](Qt::ColorScheme scheme) {
                    updateSystemDark(scheme == Qt::ColorScheme::Dark
                        || (scheme == Qt::ColorScheme::Unknown
                            && paletteIsDark(QGuiApplication::palette())));
                });
#else
        m_systemDark = paletteIsDark(QGuiApplication::palette());
        connect(qGuiApp, &QGuiApplication::paletteChanged, this,
                [this](const QPalette &palette) { updateSystemDark(paletteIsDark(palette)); });
#endif
    }

#ifdef Q_OS_LINUX
    m_debounce.setSingleShot(true);
    m_debounce.setInterval(80);
    connect(&m_watcher, &QFileSystemWatcher::directoryChanged, this, [this] { m_debounce.start(); });
    connect(&m_watcher, &QFileSystemWatcher::fileChanged, this, [this] { m_debounce.start(); });
    connect(&m_debounce, &QTimer::timeout, this, &Theme::reload);

    m_hyprctl = !hyprctl.isEmpty() ? hyprctl
              : directory.isEmpty() && !qEnvironmentVariableIsEmpty("HYPRLAND_INSTANCE_SIGNATURE")
                  ? QStandardPaths::findExecutable("hyprctl") : QString();
    m_roundingTimeout.setSingleShot(true);
    m_roundingTimeout.setInterval(500);
    connect(&m_roundingTimeout, &QTimer::timeout, &m_roundingProcess, &QProcess::kill);
    connect(&m_roundingProcess, &QProcess::errorOccurred, this, [this] { m_roundingTimeout.stop(); });
    connect(&m_roundingProcess, &QProcess::finished, this, [this](int code, QProcess::ExitStatus status) {
        m_roundingTimeout.stop();
        const auto value = QJsonDocument::fromJson(m_roundingProcess.readAllStandardOutput())
                               .object().value("int");
        if (code != 0 || status != QProcess::NormalExit || !value.isDouble() || value.toInt(-1) < 0)
            return;
        const int radius = qBound(6, value.toInt(), 24);
        if (radius != m_radius) {
            m_radius = radius;
            emit changed();
        }
    });
    m_roundingPoll.setInterval(1000);
    connect(&m_roundingPoll, &QTimer::timeout, this, &Theme::refreshRounding);
    if (!m_hyprctl.isEmpty())
        m_roundingPoll.start();
    reload();
#else
    m_accent = presetAccent(m_accentPreset);
#endif
}

Theme::~Theme() {
#ifdef Q_OS_LINUX
    if (m_roundingProcess.state() != QProcess::NotRunning) {
        m_roundingProcess.kill();
        m_roundingProcess.waitForFinished(1000);
    }
#endif
}

bool Theme::omarchyAvailable() const {
#ifdef Q_OS_LINUX
    return true;
#else
    return false;
#endif
}

bool Theme::isValidAccentPreset(const QString &preset) const {
    return accentPresetIds().contains(preset);
}

QString Theme::presetAccent(const QString &preset) const {
    if (preset == "ocean")
        return "#286C8C";
    if (preset == "sage")
        return "#527B55";
    if (preset == "plum")
        return "#76518F";
    return "#A6634E";
}

QVariantList Theme::accentOptions() const {
    return {
        QVariantMap{{"id", "terracotta"}, {"color", "#A6634E"},
                    {"foreground", foregroundForAccent("#A6634E")}},
        QVariantMap{{"id", "ocean"}, {"color", "#286C8C"},
                    {"foreground", foregroundForAccent("#286C8C")}},
        QVariantMap{{"id", "sage"}, {"color", "#527B55"},
                    {"foreground", foregroundForAccent("#527B55")}},
        QVariantMap{{"id", "plum"}, {"color", "#76518F"},
                    {"foreground", foregroundForAccent("#76518F")}}
    };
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
    return "#A6634E";
}

QString Theme::accentForeground() const {
    return foregroundForAccent(accent());
}

bool Theme::light() const {
    return m_themeMode == "light" || (m_themeMode == "system" && !m_systemDark);
}

QString Theme::background() const {
    return light() ? "#F5F3EE" : "#171916";
}

QString Theme::surface() const {
    return light() ? "#FFFEFB" : "#222521";
}

QString Theme::foreground() const {
    return light() ? "#292A27" : "#ECEDE7";
}

QString Theme::muted() const {
    return light() ? "#777873" : "#A8ABA2";
}

QString Theme::border() const {
    return light() ? "#E7E4DC" : "#383C36";
}

void Theme::updateSystemDark(bool dark) {
    if (m_systemDark == dark)
        return;
    m_systemDark = dark;
    if (m_themeMode == "system")
        emit changed();
}

bool Theme::savePreference(const QString &key, const QString &value) {
    const QString configDirectory = QStandardPaths::writableLocation(QStandardPaths::AppConfigLocation);
    if (!QDir().mkpath(configDirectory))
        return false;

    QSettings settings(preferencesFile(), QSettings::IniFormat);
    settings.setValue(key, value);
    settings.sync();
    return settings.status() == QSettings::NoError;
}

bool Theme::setThemeMode(const QString &mode) {
    if (mode != "light" && mode != "dark" && mode != "system")
        return false;
    if (m_themeMode == mode)
        return true;
    if (!savePreference("appearance/themeMode", mode))
        return false;
    m_themeMode = mode;
    emit changed();
    return true;
}

bool Theme::setAccentPreset(const QString &preset) {
    if (!isValidAccentPreset(preset))
        return false;
    if (m_accentPreset == preset)
        return true;
    if (!savePreference("appearance/accentPreset", preset))
        return false;
    m_accentPreset = preset;
#ifdef Q_OS_LINUX
    if (!m_followOmarchyAccent)
        m_accent = presetAccent(preset);
#else
    m_accent = presetAccent(preset);
#endif
    emit changed();
    return true;
}

bool Theme::setFollowOmarchyAccent(bool enabled) {
#ifndef Q_OS_LINUX
    Q_UNUSED(enabled);
    return false;
#else
    if (m_followOmarchyAccent == enabled)
        return true;
    if (!savePreference("appearance/followOmarchyAccent", enabled ? "true" : "false"))
        return false;
    m_followOmarchyAccent = enabled;
    if (enabled)
        reload();
    else
        m_accent = presetAccent(m_accentPreset);
    emit changed();
    return true;
#endif
}

bool Theme::setCoverArtMode(const QString &mode) {
    if (mode != "fill" && mode != "fit")
        return false;
    if (m_coverArtMode == mode || !savePreference("appearance/coverArtMode", mode))
        return m_coverArtMode == mode;
    m_coverArtMode = mode;
    emit changed();
    return true;
}

bool Theme::setChapterTimeMode(const QString &mode) {
    if (mode != "length" && mode != "position")
        return false;
    if (m_chapterTimeMode == mode || !savePreference("appearance/chapterTimeMode", mode))
        return m_chapterTimeMode == mode;
    m_chapterTimeMode = mode;
    emit changed();
    return true;
}

void Theme::refreshRounding() {
#ifdef Q_OS_LINUX
    if (m_hyprctl.isEmpty() || m_roundingProcess.state() != QProcess::NotRunning)
        return;
    m_roundingProcess.start(m_hyprctl, {"-j", "getoption", "decoration:rounding"});
    m_roundingTimeout.start();
#endif
}

void Theme::reload() {
#ifdef Q_OS_LINUX
    refreshRounding();
    const auto paths = m_watcher.files() + m_watcher.directories();
    if (!paths.isEmpty())
        m_watcher.removePaths(paths);

    QString ancestor = m_directory;
    while (!QFileInfo::exists(ancestor) && ancestor != "/")
        ancestor = QFileInfo(ancestor).absolutePath();
    QStringList candidates{ancestor, QFileInfo(ancestor).absolutePath(), m_directory,
                           m_directory + "/theme", m_directory + "/theme/colors.toml"};
    candidates.removeDuplicates();
    for (const auto &path : candidates)
        if (QFileInfo::exists(path))
            m_watcher.addPath(path);

    if (!m_followOmarchyAccent) {
        const QString selectedAccent = presetAccent(m_accentPreset);
        if (m_accent != selectedAccent) {
            m_accent = selectedAccent;
            emit changed();
        }
        return;
    }
    const QString accentPath = m_directory + "/theme/colors.toml";
    const auto accent = QFileInfo::exists(accentPath)
        ? readAccent(accentPath) : presetAccent(m_accentPreset);
    if (accent != m_accent) {
        m_accent = accent;
        emit changed();
    }
#endif
}
