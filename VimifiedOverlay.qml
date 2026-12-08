import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "SubmapsModel.js" as SubmapsModel

Item {
  id: root

  property string omarchyPath: Quickshell.env("OMARCHY_PATH")
  property var shell: null
  property var manifest: null
  readonly property var barState: shell && shell.bar ? shell.bar : null

  property bool opened: false
  property bool settingsOpen: false
  readonly property bool hudOpen: opened && !settingsOpen
  property string currentSubmapName: "Hub"
  property string currentBreadcrumb: ""
  property var currentSubmap: SubmapsModel.getSubmap("Hub")

  // Auto-hide after 20s of inactivity
  Timer {
    id: autoHideTimer
    interval: 20000
    repeat: false
    onTriggered: root.close()
  }

  // Watch for user configuration (~/.config/omarchy/submaps.json)
  property FileView userConfigFile: FileView {
    id: userConfigFile
    path: Quickshell.env("HOME") + "/.config/omarchy/submaps.json"
    watchChanges: true
    printErrors: false
    onLoaded: {
      SubmapsModel.setUserConfig(text())
      if (root.opened) {
        root.currentSubmap = SubmapsModel.getSubmap(root.currentSubmapName)
      }
    }
    onLoadFailed: {
      SubmapsModel.setUserConfig("")
    }
    onFileChanged: reload()
  }

  property FileView actionCatalogFile: FileView {
    path: Quickshell.env("HOME") + "/.config/omarchy/omarchy-vimified-actions.json"
    watchChanges: true
    printErrors: false
    onLoaded: {
      SubmapsModel.setActionOverrides(text())
      if (root.opened) root.currentSubmap = SubmapsModel.getSubmap(root.currentSubmapName)
    }
    onLoadFailed: SubmapsModel.setActionOverrides("")
    onFileChanged: reload()
  }

  function open(payloadJson) {
    var name = "Hub";
    var view = "hud";
    root.currentBreadcrumb = "";
    var dynamicOverrides = null;

    if (typeof payloadJson === "string") {
      try {
        var parsed = JSON.parse(payloadJson || "{}");
        if (parsed && typeof parsed === "object") {
          if (parsed.view === "settings") view = "settings";
          if (parsed.submap) name = String(parsed.submap);
          if (parsed.submaps) dynamicOverrides = parsed.submaps;
          if (parsed.breadcrumb) root.currentBreadcrumb = String(parsed.breadcrumb);
          else root.currentBreadcrumb = "";
        } else if (typeof parsed === "string" && parsed.trim().length > 0) {
          name = parsed.trim();
          root.currentBreadcrumb = "";
        }
      } catch (e) {
        if (payloadJson && payloadJson.trim().length > 0) {
          name = payloadJson.trim();
        }
        root.currentBreadcrumb = "";
      }
    } else if (payloadJson && typeof payloadJson === "object") {
      if (payloadJson.view === "settings") view = "settings";
      if (payloadJson.submap) name = String(payloadJson.submap);
      if (payloadJson.submaps) dynamicOverrides = payloadJson.submaps;
      if (payloadJson.breadcrumb) root.currentBreadcrumb = String(payloadJson.breadcrumb);
      else root.currentBreadcrumb = "";
    }

    root.currentSubmapName = name;
    root.currentSubmap = SubmapsModel.getSubmap(name, dynamicOverrides);
    root.settingsOpen = view === "settings";
    root.opened = true;
    if (root.hudOpen) autoHideTimer.restart(); else autoHideTimer.stop();
  }

  function close() {
    autoHideTimer.stop();
    root.opened = false;
    root.settingsOpen = false;
  }

  function dismiss() {
    root.close();
    if (root.shell && typeof root.shell.hide === "function") {
      root.shell.hide((root.manifest && root.manifest.id) || "omarchy-vimified");
    }
  }

  function toggle(payloadJson) {
    if (root.opened) root.dismiss();
    else root.open(payloadJson);
  }

  PanelWindow {
    id: panel
    visible: root.hudOpen
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    WlrLayershell.namespace: "omarchy-vimified"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    mask: Region {}

    // =========================================================================
    // Compact theme-native Which-Key HUD. The empty layer-shell mask keeps
    // pointer input and keyboard focus with the underlying application.
    // =========================================================================
    HudCard {
      id: card
      topOffset: root.hudTopMargin
      submap: root.currentSubmap
      breadcrumb: root.currentBreadcrumb
      viewportWidth: panel.width
    }
  }

  PanelWindow {
    id: settingsPanel
    visible: root.settingsOpen
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    WlrLayershell.namespace: "omarchy-vimified-settings"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: root.settingsOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    Loader {
      anchors.fill: parent
      active: root.settingsOpen
      sourceComponent: Component {
        VimifiedSettings {
          manifest: root.manifest
          onCloseRequested: root.dismiss()
        }
      }
    }
  }

  readonly property real hudTopMargin: {
    var fallback = Commons.Style.gapsOut + Commons.Style.spacing.md + 8
    var state = root.barState
    if (!state || state.barHidden === true || String(state.position || "top") !== "top")
      return fallback
    var screenName = panel.screen ? String(panel.screen.name || "") : ""
    var size = 0
    if (typeof state.barSizeFor === "function") size = Number(state.barSizeFor(screenName)) || 0
    else {
      var sizes = state.barSizes || ({})
      size = Number(sizes[screenName]) || Number(state.barSize) || 0
    }
    return (size > 0 ? size : 0) + fallback
  }
}
