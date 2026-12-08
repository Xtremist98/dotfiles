import QtQuick
import Quickshell
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Bar power button that opens the omarchy system menu as a panel: a hero,
// a rotating Linux quote, and the session actions (screensaver, lock, suspend,
// hibernate, logout, reboot, shutdown) plus About — the same commands the
// SUPER+ESCAPE system menu runs.
Panel {
  id: root
  moduleName: "omarchy.system"
  ipcTarget: "omarchy.system"

  // The shell briefly injects the stock bar's plugin facade while
  // local.bar is discovered; it has no panelForeground, which would
  // make color bindings undefined.
  readonly property color panelColor: bar && bar.panelForeground !== undefined
    ? bar.panelForeground : Commons.Color.foreground

  readonly property color glyphColor: bar && bar.widgetGlyphColor
    ? bar.widgetGlyphColor(settings, panelColor)
    : (bar ? panelColor : Commons.Color.foreground)

  readonly property int actionColumns: 2
  // The session actions fill the grid; About and Shutdown are the two
  // full-width rows beneath it.
  readonly property int gridActionCount: Math.max(0, actions.length - 2)
  // Destructive actions use the theme's bright_red: the Solitude palette maps
  // its grey `red` onto the `urgent` role, so bar.urgent renders grey here.
  readonly property color destructiveColor: "#de6145"
  property int cursorIndex: 0
  property bool cursorActive: false
  property int quoteIndex: -1

  property var actions: [
    { icon: "󱄄", label: "Screensaver", command: ["omarchy-launch-screensaver", "force"] },
    { icon: "", label: "Lock", command: ["omarchy-system-lock"] },
    { icon: "󰒲", label: "Suspend", command: ["systemctl", "suspend"] },
    { icon: "󰤁", label: "Hibernate", command: ["systemctl", "hibernate"] },
    { icon: "󰍃", label: "Logout", command: ["omarchy-system", "logout"] },
    { icon: "󰜉", label: "Reboot", command: ["omarchy-system", "reboot"] },
    { icon: "󰐥", label: "Shutdown", command: ["omarchy-system", "shutdown"], urgent: true },
    { icon: "\uea74", label: "About", command: ["omarchy-launch-about"] }
  ]

  property var quotes: [
    "The best way to predict the future is to invent it",
    "I use Arch, btw",
    "So long, and thanks for all the fish",
    "Talk is cheap. Show me the code",
    "Trust, but verify",
    "End of line",
    "Unix is user friendly. It's just very selective about who its friends are",
    "Software is like sex: it's better when it's free",
    "I'm sorry, Dave. I'm afraid I can't do that",
    "Keep it simple, stupid",
    "In a world without walls and fences, who needs Windows and Gates?",
    "Good night, and good luck",
    "Arch is what you make it",
    "A computer is like air conditioning — it becomes useless when you open Windows",
    "Every exit is an entry somewhere else",
    "Simplicity. Modernity. Pragmatism. User centrality. Versatility",
    "Simplicity is the ultimate sophistication",
    "There's no place like 127.0.0.1",
    "UNIX is basically a simple operating system, but you have to be a genius to understand the simplicity",
    "Pacman is its own man",
    "Those who can imagine anything, can create the impossible",
    "The number of UNIX installations has multiplied to such an extent that almost everything you do involves UNIX in some way",
    "If debugging is the process of removing software bugs, then programming must be the process of putting them in",
    "One of my most productive days was throwing away 1,000 lines of code",
    "Computers are useless. They can only give you answers",
    "First, solve the problem. Then, write the code",
    "Unix was not designed to stop its users from doing stupid things, because that would also stop them from doing clever things"
  ]

  readonly property var currentQuote: {
    if (quoteIndex >= 0 && quoteIndex < quotes.length) return quotes[quoteIndex]
    return quotes[0]
  }

  function pickQuote() {
    var n = root.quotes.length
    if (n === 0) return
    var next
    do { next = Math.floor(Math.random() * n) } while (next === root.quoteIndex && n > 1)
    root.quoteIndex = next
  }

  function runAction(action) {
    if (!action) return
    // Same path the Omarchy menu takes: launch detached from the shell with a
    // scrubbed environment, rather than as a child of the long-lived shell
    // process. A child of the shell breaks TUIs such as About, which closes
    // the moment its terminal sees any input or hangup.
    Util.execArgv(action.command)
    root.close()
  }

  function activateCursor() {
    if (cursorIndex >= 0 && cursorIndex < root.actions.length) runAction(root.actions[cursorIndex])
  }

  function moveCursor(dx, dy) {
    var count = root.actions.length
    var gridCount = root.gridActionCount
    if (dy > 0) {
      if (root.cursorIndex >= gridCount) {
        // About → Shutdown; Shutdown stays put.
        root.cursorIndex = Math.min(count - 1, root.cursorIndex + 1)
      } else {
        // The last grid row steps onto About rather than skipping it.
        var next = root.cursorIndex + root.actionColumns
        root.cursorIndex = next >= gridCount ? gridCount : next
      }
    } else if (dy < 0) {
      if (root.cursorIndex === count - 1) {
        root.cursorIndex = count - 2
      } else if (root.cursorIndex === count - 2) {
        root.cursorIndex = gridCount - 1
      } else {
        root.cursorIndex = Math.max(0, root.cursorIndex - root.actionColumns)
      }
    } else if (dx !== 0) {
      if (root.cursorIndex >= gridCount) return
      var rowStart = Math.floor(root.cursorIndex / root.actionColumns) * root.actionColumns
      var rowEnd = Math.min(rowStart + root.actionColumns - 1, gridCount - 1)
      root.cursorIndex = Math.max(rowStart, Math.min(rowEnd, root.cursorIndex + dx))
    }
  }

  onOpenedChanged: {
    if (opened) {
      cursorActive = false
      cursorIndex = 0
      pickQuote()
    }
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  // Rotate the quote while the panel is open. The text swap is wrapped in a
  // fade so the changeover reads as one organism rather than a hard cut.
  Timer {
    id: quoteTimer
    interval: 8000
    running: root.opened
    repeat: true
    triggeredOnStart: false
    onTriggered: quoteSwap.restart()
  }

  SequentialAnimation {
    id: quoteSwap
    PropertyAnimation {
      target: quoteBlock; property: "opacity"
      to: 0.0; duration: 180; easing.type: Easing.OutQuad
    }
    ScriptAction { script: root.pickQuote() }
    PropertyAnimation {
      target: quoteBlock; property: "opacity"
      to: 1.0; duration: 260; easing.type: Easing.InQuad
    }
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    foreground: root.glyphColor
    slotSize: Style.bar.iconCanvas - 1 + Style.spaceReal(6) * 2
    opticalSize: Style.bar.iconCanvas - 1
    fontSize: Style.bar.iconFont - 1
    text: ""
    tooltipText: ""
    onPressed: function(b) { root.toggle() }
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: keyCatcher
    contentWidth: panel.fittedContentWidth(Style.space(360))
    contentHeight: panel.fittedContentHeight(column.implicitHeight)

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      onMoveRequested: function(dx, dy) {
        if (!root.cursorActive) { root.cursorActive = true; return }
        root.moveCursor(dx, dy)
      }
      onActivateRequested: if (root.cursorActive) root.activateCursor()
      onCloseRequested: root.close()
      onTabRequested: function(direction) { root.switchPanel(direction) }

      Column {
        id: column
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: Style.space(12)

        // ---------- Hero: power icon · title ----------
        Item {
          width: parent.width
          implicitHeight: Math.max(heroIcon.implicitHeight, heroLabels.implicitHeight)

          Text {
            id: heroIcon
    text: ""
            color: root.panelColor
            font.family: root.bar.fontFamily
            font.pixelSize: Style.font.display
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
          }

          Column {
            id: heroLabels
            anchors.left: heroIcon.right
            anchors.leftMargin: Style.space(14)
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(2)

            Text {
              text: "System"
              color: root.panelColor
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.title
              font.bold: true
              elide: Text.ElideRight
              width: parent.width
            }

            Text {
              text: "POWER & SESSION"
              color: Qt.darker(root.panelColor, 1.4)
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.caption
              font.bold: true
              font.letterSpacing: 1.2
              elide: Text.ElideRight
              width: parent.width
            }
          }
        }

        // ---------- Rotating Linux quote ----------
        Item {
          id: quoteBlock
          width: parent.width
          // Reserve two lines so a shorter quote does not shrink the panel
          // mid-rotation; the fade then swaps text without a resize jump.
          implicitHeight: Math.max(quoteText.implicitHeight, quoteProbe.implicitHeight)

          Text {
            id: quoteProbe
            visible: false
            text: "X\nX"
            wrapMode: Text.NoWrap
            font.family: root.bar.fontFamily
            font.pixelSize: Style.font.body
            font.italic: true
          }

          Text {
            id: quoteText
            width: parent.width
            wrapMode: Text.WrapAtWordBoundaryOrAnywhere
            maximumLineCount: 2
            elide: Text.ElideRight
            text: root.currentQuote
            color: Qt.darker(root.panelColor, 1.35)
            font.family: root.bar.fontFamily
            font.pixelSize: Style.font.body
            font.italic: true
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
          }
        }

        // ---------- Session actions ----------
        PanelSeparator {
          foreground: root.panelColor
        }

        Column {
          width: parent.width
          spacing: Style.space(6)

          // The action rows and their box rules. The vertical rules are
          // overlaid on the full block so they meet the horizontal ones and
          // each pair of actions reads as a table cell.
          Item {
            id: actionGridBlock
            width: parent.width
            implicitHeight: actionRowsColumn.implicitHeight

            Column {
              id: actionRowsColumn
              width: parent.width
              spacing: Style.space(6)

              Repeater {
                id: actionRows
                model: Math.ceil(root.gridActionCount / root.actionColumns)

                Column {
                  id: actionRow
                  required property int index
                  width: parent.width
                  spacing: Style.space(6)

                  Row {
                    id: actionRowRow
                    width: parent.width
                    spacing: Style.space(6)

                    readonly property real cellWidth: (width - spacing * (root.actionColumns - 1)) / root.actionColumns

                    Repeater {
                      model: root.actionColumns

                      Button {
                        required property int index
                        readonly property int actionIndex: actionRow.index * root.actionColumns + index

                        visible: actionIndex < root.gridActionCount
                        width: actionRowRow.cellWidth
                        iconText: root.actions[actionIndex].icon
                        iconSize: Style.font.title
                        text: root.actions[actionIndex].label
                        fontSize: Style.font.body
                        foreground: root.actions[actionIndex].urgent ? root.destructiveColor : root.panelColor
                        fontFamily: root.bar.fontFamily
                        horizontalPadding: Style.space(8)
                        verticalPadding: Style.space(7)
                        bordered: false
                        // Both columns center inside their cells so the
                        // table reads evenly on either side of the rule.
                        leftAlign: false
                        hasCursor: root.cursorActive && root.cursorIndex === actionIndex
                        onClicked: root.runAction(root.actions[actionIndex])
                        onHovered: function(h) {
                          if (h) {
                            root.cursorActive = true
                            root.cursorIndex = actionIndex
                          }
                        }
                      }
                    }
                  }

                  PanelSeparator {
                    foreground: root.panelColor
                  }
                }
              }
            }

            Repeater {
              model: root.actionColumns - 1

              Rectangle {
                required property int index
                readonly property real cellWidth: (actionGridBlock.width - Style.space(6) * (root.actionColumns - 1)) / root.actionColumns

                // Reach up through the gap so the rule meets the separator
                // above and closes each row into a box.
                x: Math.round(cellWidth * (index + 1) + Style.space(6) * index + Style.space(6) / 2 - width / 2)
                y: -Style.space(6)
                width: 1
                height: parent.height + Style.space(6)
                color: Qt.rgba(root.panelColor.r, root.panelColor.g, root.panelColor.b, 0.12)
              }
            }
          }

          Button {
            width: parent.width
            iconText: root.actions[root.actions.length - 2].icon
            iconSize: Style.font.title
            text: root.actions[root.actions.length - 2].label
            fontSize: Style.font.body
            foreground: root.actions[root.actions.length - 2].urgent ? root.destructiveColor : root.panelColor
            fontFamily: root.bar.fontFamily
            horizontalPadding: Style.space(8)
            verticalPadding: Style.space(7)
            bordered: false
            leftAlign: false
            hasCursor: root.cursorActive && root.cursorIndex === root.actions.length - 2
            onClicked: root.runAction(root.actions[root.actions.length - 2])
            onHovered: function(h) {
              if (h) {
                root.cursorActive = true
                root.cursorIndex = root.actions.length - 2
              }
            }
          }

          PanelSeparator {
            foreground: root.panelColor
          }

          Button {
            width: parent.width
            iconText: root.actions[root.actions.length - 1].icon
            iconSize: Style.font.title
            text: root.actions[root.actions.length - 1].label
            fontSize: Style.font.body
            foreground: root.actions[root.actions.length - 1].urgent ? root.destructiveColor : root.panelColor
            fontFamily: root.bar.fontFamily
            horizontalPadding: Style.space(8)
            verticalPadding: Style.space(7)
            bordered: false
            leftAlign: false
            hasCursor: root.cursorActive && root.cursorIndex === root.actions.length - 1
            onClicked: root.runAction(root.actions[root.actions.length - 1])
            onHovered: function(h) {
              if (h) {
                root.cursorActive = true
                root.cursorIndex = root.actions.length - 1
              }
            }
          }
        }
      }
    }
  }
}
