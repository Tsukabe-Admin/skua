import QtQuick
import "../singletons"

// Pending Arch/Pacman/AUR package updates pill. Hidden when 0 updates are
// available or when neither checkupdates nor pacman is installed. Left-click
// opens a terminal to run the system upgrade; right-click re-checks now.
// While that upgrade runs, further clicks do nothing (Updates.runUpdate): the
// pill steps back to the faint colour for as long, so that is not a surprise.
BarItem {
    id: root

    text: "󰏗 " + Updates.count
    fg: Updates.upgrading ? Theme.t3 : Theme.accent

    onRightClicked: Updates.refresh()
}
