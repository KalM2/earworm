#pragma once

#include <QFileSystemWatcher>
#include <QObject>
#include <QProcess>
#include <QTimer>
#include <QVariantList>

class Theme : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString accent READ accent NOTIFY changed)
    Q_PROPERTY(QString accentForeground READ accentForeground NOTIFY changed)
    Q_PROPERTY(QString accentPreset READ accentPreset NOTIFY changed)
    Q_PROPERTY(QVariantList accentOptions READ accentOptions CONSTANT)
    Q_PROPERTY(bool omarchyAvailable READ omarchyAvailable CONSTANT)
    Q_PROPERTY(bool followOmarchyAccent READ followOmarchyAccent NOTIFY changed)
    Q_PROPERTY(QString themeMode READ themeMode NOTIFY changed)
    Q_PROPERTY(QString background READ background NOTIFY changed)
    Q_PROPERTY(QString surface READ surface NOTIFY changed)
    Q_PROPERTY(QString foreground READ foreground NOTIFY changed)
    Q_PROPERTY(QString muted READ muted NOTIFY changed)
    Q_PROPERTY(QString border READ border NOTIFY changed)
    Q_PROPERTY(QString scrim READ scrim NOTIFY changed)
    Q_PROPERTY(QString uiFontFamily READ uiFontFamily CONSTANT)
    Q_PROPERTY(QString displayFontFamily READ displayFontFamily CONSTANT)
    Q_PROPERTY(QString monoFontFamily READ monoFontFamily CONSTANT)
    Q_PROPERTY(QString bg READ background NOTIFY changed)
    Q_PROPERTY(QString text READ foreground NOTIFY changed)
    Q_PROPERTY(QString textMuted READ muted NOTIFY changed)
    Q_PROPERTY(bool light READ light NOTIFY changed)
    Q_PROPERTY(int radius READ radius NOTIFY changed)
    Q_PROPERTY(int smallRadius READ smallRadius NOTIFY changed)
    Q_PROPERTY(int largeRadius READ largeRadius NOTIFY changed)
    Q_PROPERTY(int spaceXS READ spaceXS CONSTANT)
    Q_PROPERTY(int spaceSM READ spaceSM CONSTANT)
    Q_PROPERTY(int spaceMD READ spaceMD CONSTANT)
    Q_PROPERTY(int spaceLG READ spaceLG CONSTANT)
    Q_PROPERTY(int spaceXL READ spaceXL CONSTANT)
    Q_PROPERTY(int space2XL READ space2XL CONSTANT)
    Q_PROPERTY(int textSmall READ textSmall CONSTANT)
    Q_PROPERTY(int textMicro READ textMicro CONSTANT)
    Q_PROPERTY(int textCaption READ textCaption CONSTANT)
    Q_PROPERTY(int textBody READ textBody CONSTANT)
    Q_PROPERTY(int textSection READ textSection CONSTANT)
    Q_PROPERTY(int textTitle READ textTitle CONSTANT)
    Q_PROPERTY(int contentMaxWidth READ contentMaxWidth CONSTANT)
    Q_PROPERTY(QString coverArtMode READ coverArtMode NOTIFY changed)
    Q_PROPERTY(QString chapterTimeMode READ chapterTimeMode NOTIFY changed)

public:
    explicit Theme(const QString &currentDirectory = {}, QObject *parent = nullptr,
                   const QString &hyprctl = {});
    ~Theme() override;

    QString accent() const { return m_accent; }
    QString accentForeground() const;
    QString accentPreset() const { return m_accentPreset; }
    QVariantList accentOptions() const;
    bool omarchyAvailable() const;
    bool followOmarchyAccent() const { return m_followOmarchyAccent; }
    QString themeMode() const { return m_themeMode; }
    QString background() const;
    QString surface() const;
    QString foreground() const;
    QString muted() const;
    QString border() const;
    QString scrim() const { return "#66000000"; }
    QString uiFontFamily() const { return "Inter"; }
    QString displayFontFamily() const { return "Syne"; }
    QString monoFontFamily() const { return "Inter"; }
    bool light() const;
    int radius() const { return m_radius; }
    int smallRadius() const { return qMax(6, m_radius - 4); }
    int largeRadius() const { return m_radius + 8; }
    int spaceXS() const { return 4; }
    int spaceSM() const { return 8; }
    int spaceMD() const { return 12; }
    int spaceLG() const { return 16; }
    int spaceXL() const { return 24; }
    int space2XL() const { return 32; }
    int textSmall() const { return 12; }
    int textMicro() const { return 10; }
    int textCaption() const { return 11; }
    int textBody() const { return 14; }
    int textSection() const { return 16; }
    int textTitle() const { return 25; }
    int contentMaxWidth() const { return 720; }
    QString coverArtMode() const { return m_coverArtMode; }
    QString chapterTimeMode() const { return m_chapterTimeMode; }

    static QString readAccent(const QString &path);

    Q_INVOKABLE bool setThemeMode(const QString &mode);
    Q_INVOKABLE bool setAccentPreset(const QString &preset);
    Q_INVOKABLE bool setFollowOmarchyAccent(bool enabled);
    Q_INVOKABLE bool setCoverArtMode(const QString &mode);
    Q_INVOKABLE bool setChapterTimeMode(const QString &mode);
    void updateSystemDark(bool dark);

signals:
    void changed();

private:
    void reload();
    void refreshRounding();
    bool savePreference(const QString &key, const QString &value);
    bool isValidAccentPreset(const QString &preset) const;
    QString presetAccent(const QString &preset) const;

    QString m_directory;
    QString m_accent = "#A6634E";
    QString m_accentPreset = "terracotta";
    QString m_themeMode = "system";
    QString m_coverArtMode = "fill";
    QString m_chapterTimeMode = "length";
    QFileSystemWatcher m_watcher;
    QTimer m_debounce;
    QString m_hyprctl;
    int m_radius = 12;
    bool m_followOmarchyAccent = false;
    bool m_systemDark = false;
    QProcess m_roundingProcess;
    QTimer m_roundingPoll, m_roundingTimeout;
};
