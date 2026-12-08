import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Controls
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Item {
  id: root
  property var manifest: null
  signal closeRequested()

  property var actions: []
  property var selectedAction: null
  property string searchText: ""
  property string keyInput: ""
  property string statusText: "Loading actions…"
  property string errorText: ""
  property var validatedPreview: null
  property string pendingOperation: ""
  property string pendingSubmap: ""
  property string pendingActionId: ""
  property string pendingKey: ""
  property var pendingArgs: []
  readonly property bool busy: cliProcess.running
  property var stdoutParts: []
  property var stderrParts: []

  readonly property string cliPath: {
    var sourceDir = manifest && manifest.__sourceDir ? String(manifest.__sourceDir) : ""
    if (sourceDir !== "") return sourceDir + "/bin/omarchy-vimified"
    return Quickshell.env("HOME") + "/.config/omarchy/plugins/omarchy-vimified/bin/omarchy-vimified"
  }
  readonly property var filteredActions: {
    var needle = searchText.trim().toLowerCase()
    return actions.filter(function(action) {
      var haystack = [action.submap, action.action_id, action.label, action.kind, action.key].join(" ").toLowerCase()
      return needle === "" || haystack.indexOf(needle) !== -1
    })
  }

  function selectAction(action) {
    root.selectedAction = action
    root.keyInput = action && action.key !== undefined ? String(action.key) : ""
    root.clearPreview()
    root.statusText = action ? "Selected " + String(action.label || action.action_id) : "Select an action."
  }

  function clearPreview() {
    root.validatedPreview = null
  }

  function begin(operation, args, submap, actionId, key) {
    if (root.busy) return
    root.pendingOperation = operation
    root.pendingArgs = args
    root.pendingSubmap = submap || ""
    root.pendingActionId = actionId || ""
    root.pendingKey = key || ""
    root.stdoutParts = []
    root.stderrParts = []
    root.errorText = ""
    root.statusText = operation === "list" ? "Refreshing actions…" : "Running preview…"
    cliProcess.running = true
  }

  function refresh() {
    root.clearPreview()
    root.begin("list", ["list", "--json"], "", "", "")
  }

  function previewMove() {
    if (!root.selectedAction || root.selectedAction.kind !== "command") return
    if (root.keyInput.trim() === "") {
      root.errorText = "Enter a key before previewing a move."
      root.clearPreview()
      return
    }
    root.begin("move", ["move", String(root.selectedAction.submap), String(root.selectedAction.action_id), root.keyInput.trim()], String(root.selectedAction.submap), String(root.selectedAction.action_id), root.keyInput.trim())
  }

  function previewRestore() {
    if (!root.selectedAction || root.selectedAction.kind !== "command") return
    root.begin("restore", ["restore", String(root.selectedAction.submap), String(root.selectedAction.action_id)], String(root.selectedAction.submap), String(root.selectedAction.action_id), "")
  }

  function applyPreview() {
    if (!root.validatedPreview) return
    var preview = root.validatedPreview
    var args = preview.operation === "move"
      ? ["move", preview.submap, preview.actionId, preview.key, "--apply"]
      : ["restore", preview.submap, preview.actionId, "--apply"]
    root.clearPreview()
    root.begin("apply", args, preview.submap, preview.actionId, preview.key)
  }

  function handleResult(code) {
    var stdout = root.stdoutParts.join("")
    var stderr = root.stderrParts.join("")
    if (code !== 0) {
      root.errorText = stderr.trim() || stdout.trim() || ("CLI exited with code " + code + ".")
      root.statusText = "The CLI request failed."
      root.clearPreview()
      return
    }
    try {
      var result = JSON.parse(stdout)
      if (root.pendingOperation === "list" || root.pendingOperation === "list-after-apply") {
        var list = Array.isArray(result) ? result : (result.actions || [])
        root.actions = list.filter(function(action) { return action && action.kind === "command" })
        var selectedStillPresent = false
        for (var i = 0; i < root.actions.length; i++) {
          if (root.selectedAction && root.actions[i].submap === root.selectedAction.submap && root.actions[i].action_id === root.selectedAction.action_id) {
            root.selectAction(root.actions[i]); selectedStillPresent = true; break
          }
        }
        if (!selectedStillPresent) root.selectAction(root.actions.length > 0 ? root.actions[0] : null)
        root.statusText = root.pendingOperation === "list-after-apply"
          ? "Saved. Reload Hyprland to activate the change."
          : "Loaded " + root.actions.length + " editable actions."
      } else if (root.pendingOperation === "move" || root.pendingOperation === "restore") {
        if (result.ok !== true || result.preview !== true) throw new Error("CLI did not return a valid preview.")
        root.validatedPreview = {
          operation: root.pendingOperation,
          submap: root.pendingSubmap,
          actionId: root.pendingActionId,
          key: root.pendingKey,
          summary: root.pendingOperation === "move"
            ? String(result.action.from) + " → " + String(result.action.to)
            : "Restore the original key for " + root.pendingActionId + "."
        }
        root.statusText = root.pendingOperation === "move" ? "Move preview validated. Review it, then apply." : "Restore preview validated. Review it, then apply."
      } else {
        if (result.ok !== true || result.preview === true) throw new Error("CLI did not confirm the change.")
        Qt.callLater(function() { root.begin("list-after-apply", ["list", "--json"], "", "", "") })
      }
    } catch (error) {
      root.errorText = String(error) + (stderr.trim() ? "\n" + stderr.trim() : "")
      root.statusText = "Could not read the CLI response."
      root.clearPreview()
    }
  }

  Process {
    id: cliProcess
    command: [root.cliPath].concat(root.pendingArgs)
    stdout: StdioCollector { onStreamFinished: root.stdoutParts = [text] }
    stderr: StdioCollector { onStreamFinished: root.stderrParts = [text] }
    onExited: function(code) { root.handleResult(code) }
  }

  Component.onCompleted: {
    searchField.forceActiveFocus()
    root.refresh()
  }
  Keys.onEscapePressed: function(event) {
    if (!root.busy) root.closeRequested()
    event.accepted = true
  }

  Rectangle {
    anchors.fill: parent
    color: Commons.Color.menu.scrim
  }

  BorderSurface {
    id: surface
    anchors.centerIn: parent
    width: Math.min(parent.width - Commons.Style.gapsOut * 2, Commons.Style.space(920))
    height: Math.min(parent.height - Commons.Style.gapsOut * 2, Commons.Style.space(680))
    color: Commons.Color.menu.background
    borderSpec: Commons.Border.surfaceSpec("menu", "border", Commons.Color.menu.border, 1)
    radius: Commons.Style.cornerRadius
    padding: Commons.Style.spacing.popupPadding

    Column {
      anchors.fill: parent
      anchors.leftMargin: surface.contentLeftInset
      anchors.rightMargin: surface.contentRightInset
      anchors.topMargin: surface.contentTopInset
      anchors.bottomMargin: surface.contentBottomInset
      spacing: Commons.Style.spacing.sm

      Row {
        width: parent.width
        spacing: Commons.Style.spacing.md
        Text {
          text: "Vimified settings"
          textFormat: Text.PlainText
          color: Commons.Color.menu.text
          font.family: Commons.Style.font.family
          font.pixelSize: Commons.Style.font.title
          font.weight: Font.DemiBold
          verticalAlignment: Text.AlignVCenter
          width: parent.width - refreshButton.width - closeButton.width - parent.spacing * 2
        }
        Button { id: refreshButton; text: "Refresh"; enabled: !root.busy; onClicked: root.refresh() }
        Button { id: closeButton; text: "Close"; enabled: !root.busy; onClicked: root.closeRequested() }
      }

      TextField {
        id: searchField
        width: parent.width
        placeholderText: "Search actions"
        Accessible.name: "Search actions"
        font.family: Commons.Style.font.family
        font.pixelSize: Commons.Style.font.body
        onTextChanged: root.searchText = text
      }

      Row {
        width: parent.width
        height: Math.max(0, parent.height - 160)
        spacing: Commons.Style.spacing.md

        Rectangle {
          width: parent.width * 0.55
          height: parent.height
          color: Commons.Style.normalFill
          radius: Commons.Style.cornerRadius

          ListView {
            id: actionList
            anchors.fill: parent
            anchors.margins: Commons.Style.spacing.sm
            clip: true
            model: root.filteredActions
            delegate: ItemDelegate {
              id: actionRow
              required property var modelData
              width: actionList.width
              height: Commons.Style.space(42)
              highlighted: root.selectedAction && root.selectedAction.submap === modelData.submap && root.selectedAction.action_id === modelData.action_id
              enabled: !root.busy
              onClicked: root.selectAction(modelData)
              background: Rectangle {
                radius: Commons.Style.cornerRadius
                color: actionRow.highlighted ? Commons.Color.menu.selectedBackground
                  : actionRow.hovered ? Commons.Style.hoverFill : "transparent"
              }
              contentItem: Column {
                spacing: Commons.Style.spacing.xxs
                Text {
                  width: parent.width
                  text: String(modelData.label || modelData.action_id || "Action")
                  textFormat: Text.PlainText
                  color: actionRow.highlighted ? Commons.Color.menu.selectedText : Commons.Color.menu.text
                  font.family: Commons.Style.font.family
                  font.pixelSize: Commons.Style.font.body
                  elide: Text.ElideRight
                }
                Text {
                  width: parent.width
                  text: String(modelData.submap || "") + " · " + String(modelData.key || "")
                  textFormat: Text.PlainText
                  color: Commons.Color.muted
                  font.family: Commons.Style.font.family
                  font.pixelSize: Commons.Style.font.bodySmall
                  elide: Text.ElideRight
                }
              }
            }
            ScrollBar.vertical: ScrollBar {}
          }
        }

        Column {
          width: parent.width - parent.width * 0.55 - parent.spacing
          height: parent.height
          spacing: Commons.Style.spacing.sm
          Text {
            width: parent.width
            text: root.selectedAction ? String(root.selectedAction.label || root.selectedAction.action_id) : "No action selected"
            textFormat: Text.PlainText
            color: Commons.Color.accent
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.body
            font.weight: Font.DemiBold
            wrapMode: Text.Wrap
          }
          Text {
            width: parent.width
            text: root.selectedAction ? String(root.selectedAction.submap) + " / " + String(root.selectedAction.action_id) : "Choose an editable action from the inventory."
            textFormat: Text.PlainText
            color: Commons.Color.muted
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.bodySmall
            wrapMode: Text.Wrap
          }
          TextField {
            id: keyField
            width: parent.width
            text: root.keyInput
            enabled: !root.busy && !!root.selectedAction && root.selectedAction.kind === "command"
            placeholderText: "Key"
            Accessible.name: "New key"
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.body
            onTextChanged: { root.keyInput = text; root.clearPreview() }
          }
          Row {
            width: parent.width
            spacing: Commons.Style.spacing.xs
            Button { text: "Preview move"; enabled: !root.busy && !!root.selectedAction && root.selectedAction.kind === "command"; onClicked: root.previewMove() }
            Button { text: "Preview restore"; enabled: !root.busy && !!root.selectedAction && root.selectedAction.kind === "command"; onClicked: root.previewRestore() }
          }
          Text {
            width: parent.width
            visible: !!root.validatedPreview
            text: root.validatedPreview ? root.validatedPreview.summary : ""
            textFormat: Text.PlainText
            color: Commons.Color.menu.text
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.bodySmall
            wrapMode: Text.Wrap
          }
          Button { text: "Apply"; enabled: !root.busy && !!root.validatedPreview; onClicked: root.applyPreview() }
        }
      }

      Text {
        width: parent.width
        text: root.errorText !== "" ? root.errorText : root.statusText
        textFormat: Text.PlainText
        color: root.errorText !== "" ? Commons.Color.urgent : Commons.Color.muted
        font.family: Commons.Style.font.family
        font.pixelSize: Commons.Style.font.bodySmall
        wrapMode: Text.Wrap
        maximumLineCount: 3
        elide: Text.ElideRight
      }
    }
  }
}
