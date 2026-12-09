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
    Q_PROPERTY(QString paletteId READ paletteId NOTIFY changed)
    Q_PROPERTY(QString paletteName READ paletteName NOTIFY changed)
    Q_PROPERTY(QString background READ background NOTIFY changed)
    Q_PROPERTY(QString surface READ surface NOTIFY changed)
    Q_PROPERTY(QString foreground READ foreground NOTIFY changed)
    Q_PROPERTY(QString muted READ muted NOTIFY changed)
    Q_PROPERTY(QString overlayColor READ overlayColor NOTIFY changed)
    Q_PROPERTY(QString interactionBackground READ interactionBackground NOTIFY changed)
    Q_PROPERTY(QString interactionForeground READ interactionForeground NOTIFY changed)
    Q_PROPERTY(QString uiFontFamily READ uiFontFamily NOTIFY changed)
    Q_PROPERTY(QString displayFontFamily READ displayFontFamily NOTIFY changed)
    Q_PROPERTY(QString monoFontFamily READ monoFontFamily NOTIFY changed)
    Q_PROPERTY(bool uppercaseLabels READ uppercaseLabels NOTIFY changed)
    Q_PROPERTY(qreal labelLetterSpacing READ labelLetterSpacing NOTIFY changed)
    Q_PROPERTY(bool brutalist READ brutalist NOTIFY changed)
    Q_PROPERTY(QString bg READ background NOTIFY changed)
    Q_PROPERTY(QString text READ foreground NOTIFY changed)
    Q_PROPERTY(QString textMuted READ muted NOTIFY changed)
    Q_PROPERTY(QString border READ foreground NOTIFY changed)
    Q_PROPERTY(bool light READ light NOTIFY changed)
    Q_PROPERTY(QVariantList palettes READ palettes NOTIFY changed)
    Q_PROPERTY(int radius READ radius NOTIFY changed)
    Q_PROPERTY(int smallRadius READ smallRadius NOTIFY changed)
    Q_PROPERTY(int largeRadius READ largeRadius NOTIFY changed)
    Q_PROPERTY(int borderWidth READ borderWidth NOTIFY changed)
    Q_PROPERTY(int buttonBorderWidth READ buttonBorderWidth CONSTANT)
    Q_PROPERTY(int strongBorderWidth READ strongBorderWidth NOTIFY changed)
    Q_PROPERTY(int thinBorderWidth READ thinBorderWidth NOTIFY changed)
    Q_PROPERTY(int shadowOffset READ shadowOffset NOTIFY changed)
    Q_PROPERTY(int hoverShadowOffset READ hoverShadowOffset NOTIFY changed)
    Q_PROPERTY(int primaryShadowOffset READ primaryShadowOffset NOTIFY changed)
    Q_PROPERTY(int primaryHoverShadowOffset READ primaryHoverShadowOffset NOTIFY changed)
    Q_PROPERTY(QString coverArtMode READ coverArtMode NOTIFY changed)
    Q_PROPERTY(QString chapterTimeMode READ chapterTimeMode NOTIFY changed)
    Q_PROPERTY(int space4 READ space4 CONSTANT)
    Q_PROPERTY(int space8 READ space8 CONSTANT)
    Q_PROPERTY(int space16 READ space16 CONSTANT)
    Q_PROPERTY(int space24 READ space24 CONSTANT)
    Q_PROPERTY(int space32 READ space32 CONSTANT)
    Q_PROPERTY(int space48 READ space48 CONSTANT)

public:
    explicit Theme(const QString &currentDirectory = {}, QObject *parent = nullptr, const QString &hyprctl = {});
    ~Theme() override;

    QString accent() const;
    QString accentForeground() const;
    QString paletteId() const { return m_paletteId; }
    QString paletteName() const;
    QString background() const;
    QString surface() const;
    QString foreground() const;
    QString muted() const;
    QString overlayColor() const;
    QString interactionBackground() const;
    QString interactionForeground() const;
    QString uiFontFamily() const;
    QString displayFontFamily() const;
    QString monoFontFamily() const;
    bool uppercaseLabels() const;
    qreal labelLetterSpacing() const;
    bool brutalist() const;
    bool light() const;
    QVariantList palettes() const;
    int radius() const;
    int smallRadius() const { return radius() < 4 ? radius() : 4; }
    int largeRadius() const { return radius() < 8 ? radius() : 8; }
    int borderWidth() const;
    int buttonBorderWidth() const { return 2; }
    int strongBorderWidth() const;
    int thinBorderWidth() const;
    int shadowOffset() const;
    int hoverShadowOffset() const;
    int primaryShadowOffset() const;
    int primaryHoverShadowOffset() const;
    QString coverArtMode() const { return m_coverArtMode; }
    QString chapterTimeMode() const { return m_chapterTimeMode; }
    int space4() const { return 4; }
    int space8() const { return 8; }
    int space16() const { return 16; }
    int space24() const { return 24; }
    int space32() const { return 32; }
    int space48() const { return 48; }

    static QString readAccent(const QString &path);

    Q_INVOKABLE bool setPalette(const QString &id);
    Q_INVOKABLE bool previewPalette(const QString &id);
    Q_INVOKABLE bool setCoverArtMode(const QString &mode);
    Q_INVOKABLE bool setChapterTimeMode(const QString &mode);

signals:
    void changed();

private:
    void reload();
    void refreshRounding();

    QString m_directory;
    QString m_accent = "#FFD60A";
    QString m_paletteId = "neo-brutalism";
    QString m_savedPaletteId = "neo-brutalism";
    QString m_coverArtMode = "fill";
    QString m_chapterTimeMode = "length";
    QFileSystemWatcher m_watcher;
    QTimer m_debounce;
    QString m_hyprctl;
    int m_radius = 0;
    QProcess m_roundingProcess;
    QTimer m_roundingPoll, m_roundingTimeout;
};
