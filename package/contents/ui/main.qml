import QtQuick
import org.kde.plasma.plasmoid
import org.kde.taskmanager as TaskManager

WallpaperItem {
    id: root
    property bool covered: false
    Component.onCompleted: console.warn("Black Hole wallpaper 1.1 loaded")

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
        shiftX: root.configuration.ShiftX
        shiftY: root.configuration.ShiftY
        fps: root.configuration.Fps
        running: !(root.covered && root.configuration.PauseWhenCovered)
    }

    // Pause only when a maximized or full-screen window hides THIS screen; other monitors keep moving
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
    Timer {
        id: check
        interval: 250; running: true
        onTriggered: {
            const M = TaskManager.AbstractTasksModel
            // must be root.Screen: a Timer is not an Item, so a bare Screen here has no monitor
            const here = Qt.point(root.Screen.virtualX + root.Screen.width / 2, root.Screen.virtualY + root.Screen.height / 2)
            let c = false
            for (let i = 0; i < tasks.count && !c; i++) {
                const ix = tasks.makeModelIndex(i)
                if (!tasks.data(ix, M.IsWindow) || tasks.data(ix, M.IsMinimized) || tasks.data(ix, M.IsHidden)) continue
                const s = tasks.data(ix, M.ScreenGeometry)
                c = (tasks.data(ix, M.IsMaximized) || tasks.data(ix, M.IsFullScreen)) && here.x >= s.x && here.x < s.x + s.width && here.y >= s.y && here.y < s.y + s.height
            }
            root.covered = c
        }
    }
}
