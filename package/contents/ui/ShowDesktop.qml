import QtQuick
import org.kde.kwindowsystem

// Meta+D / "Peek at Desktop": windows are out of the way but still count as open and maximized.
// In its own file so the wallpaper still loads if this KDE module is missing.
QtObject { readonly property bool showing: KWindowSystem.showingDesktop }
