import QtQuick
import org.kde.plasma.plasmoid
import org.kde.taskmanager as TaskManager

WallpaperItem {
    id: root
    property bool covered: false
    Component.onCompleted: console.warn("Black Hole wallpaper 1.7.1 loaded")

    Rectangle { anchors.fill: parent; color: "black" }
    BlackHole {
        id: hole
        anchors.fill: parent
        spin: root.configuration.Spin
        inclination: root.configuration.Inclination
        roll: root.configuration.Roll
        temperature: root.configuration.Temperature
        speed: root.configuration.Speed
        exposure: root.configuration.Exposure
        oledMode: root.configuration.OledMode
        oledSoft: root.configuration.OledSoft
        lowMemory: root.configuration.LowMemory
        starVisit: root.configuration.StarVisit
        shiftX: root.configuration.ShiftX
        shiftY: root.configuration.ShiftY
        fps: root.configuration.Fps
        quality: root.configuration.Quality
        hold: root.asking
        running: !(root.covered && root.configuration.PauseWhenCovered)
    }

    // First start: ask before drawing. Only on the desktop: the lock screen uses the suggested quality.
    property bool dismissed: false
    property bool waited: false
    readonly property bool asking: root.configuration.Quality === 0 && !dismissed && Qt.application.name === "plasmashell"
    Timer { id: patience; interval: 5000; running: root.asking; onTriggered: root.waited = true }      // ask anyway if the speed test never answers
    Loader {
        active: root.asking && (hole.suggested > 0 || root.waited)
        source: "QualityPicker.qml"
        onLoaded: {
            item.monitor = root.Screen.name
            item.suggested = Qt.binding(() => hole.suggested)
            item.chosen.connect(q => { root.configuration.Quality = q; root.configuration.writeConfig() })
            item.dismissed.connect(() => { root.dismissed = true })
            item.show()
        }
    }

    // PauseMode 0: full-screen window on THIS screen. 1: maximized or full-screen window on THIS screen.
    // 2: as 1, and also whenever any window on any screen has focus. In 0 and 1 other monitors keep moving.
    readonly property int pauseMode: root.configuration.PauseMode
    onPauseModeChanged: check.restart()
    TaskManager.VirtualDesktopInfo { id: desktops }
    TaskManager.ActivityInfo { id: activities }
    TaskManager.TasksModel {
        id: tasks
        virtualDesktop: desktops.currentDesktop
        activity: activities.currentActivity
        filterByVirtualDesktop: true
        filterByActivity: true
        filterMinimized: true
        groupMode: TaskManager.TasksModel.GroupDisabled
        onDataChanged: check.restart()
        onCountChanged: check.restart()
        onVirtualDesktopChanged: check.restart()
        onActivityChanged: check.restart()
    }
    Loader { id: peek; source: "ShowDesktop.qml" }
    readonly property bool showingDesktop: peek.item ? peek.item.showing : false
    onShowingDesktopChanged: check.restart()
    Timer {
        id: check
        interval: 250; running: true
        onTriggered: {
            const M = TaskManager.AbstractTasksModel
            // must be root.Screen: a Timer is not an Item, so a bare Screen here has no monitor
            const here = Qt.point(root.Screen.virtualX + root.Screen.width / 2, root.Screen.virtualY + root.Screen.height / 2)
            let c = false
            for (let i = 0; i < tasks.count && !c && !root.showingDesktop; i++) {
                const ix = tasks.makeModelIndex(i)
                if (!tasks.data(ix, M.IsWindow) || tasks.data(ix, M.IsMinimized) || tasks.data(ix, M.IsHidden)) continue
                const s = tasks.data(ix, M.ScreenGeometry)
                if (root.pauseMode === 2 && tasks.data(ix, M.IsActive)) { c = true; break }
                const hides = tasks.data(ix, M.IsFullScreen) || (root.pauseMode !== 0 && tasks.data(ix, M.IsMaximized))
                c = hides && here.x >= s.x && here.x < s.x + s.width && here.y >= s.y && here.y < s.y + s.height
            }
            root.covered = c
        }
    }
}
