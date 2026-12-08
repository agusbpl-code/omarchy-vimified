import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

BorderSurface {
  id: root

  property var submap: ({})
  property string breadcrumb: ""
  property real viewportWidth: 1920
  property real topOffset: Commons.Style.gapsOut + Commons.Style.spacing.md

  readonly property var entries: (submap && submap.entries) || []
  readonly property bool groupedSystem: submap && submap.name === "System"
  readonly property var systemGroups: [
    { title: "Devices", keys: ["w", "b", "y", "a"] },
    { title: "Appearance", keys: ["n", "z", "d", "t", "g", "u"] },
    { title: "Capture", keys: ["r", "s", "c"] },
    { title: "System", keys: ["f", "m", "e", "p", "i", "k", "o", "x", "q", "v", "l"] }
  ]
  readonly property var displayedRows: groupedSystem ? groupedRows() : entries.map(function(entry) {
    return { entry: entry, heading: "" }
  })
  readonly property int systemGroupCount: groupedSystem ? displayedRows.filter(function(row) { return row.heading !== "" }).length : 0
  readonly property bool twoColumns: (groupedSystem && systemGroupCount > 1) || (!groupedSystem && displayedRows.length > 14)
  readonly property int splitIndex: groupedSystem ? systemSplitIndex() : Math.ceil(displayedRows.length / 2)
  readonly property var firstColumnRows: twoColumns ? displayedRows.slice(0, splitIndex) : displayedRows
  readonly property var secondColumnRows: twoColumns ? displayedRows.slice(splitIndex) : []
  readonly property real maxInnerWidth: Math.max(0, viewportWidth - Commons.Style.gapsOut * 2 - Commons.Style.spacing.popupPadding * 2)
  readonly property real keyColumnWidth: Math.max(Commons.Style.space(24), measuredKeyWidth())
  readonly property real cardInnerWidth: Math.max(Commons.Style.space(220), Math.min(maxInnerWidth,
    Math.max(breadcrumbText.implicitWidth, measuredContentWidth())))

  function groupForKey(key) {
    for (var groupIndex = 0; groupIndex < systemGroups.length; groupIndex++) {
      if (systemGroups[groupIndex].keys.indexOf(String(key)) !== -1) return systemGroups[groupIndex].title
    }
    return "Other"
  }

  function systemSplitIndex() {
    var midpoint = displayedRows.length / 2
    var bestIndex = displayedRows.length
    var bestDistance = Number.MAX_VALUE
    for (var i = 0; i < displayedRows.length; i++) {
      if (displayedRows[i].heading === "") continue
      var distance = Math.abs(i - midpoint)
      if (distance < bestDistance) {
        bestDistance = distance
        bestIndex = i
      }
    }
    return bestIndex
  }

  function groupedRows() {
    var buckets = ({})
    var order = systemGroups.map(function(group) { return group.title })
    order.push("Other")
    for (var entryIndex = 0; entryIndex < entries.length; entryIndex++) {
      var entry = entries[entryIndex]
      var key = entry && entry.length > 0 ? String(entry[0]) : ""
      var groupTitle = groupForKey(key)
      if (!buckets[groupTitle]) buckets[groupTitle] = []
      buckets[groupTitle].push(entry)
    }
    var result = []
    for (var groupIndex = 0; groupIndex < order.length; groupIndex++) {
      var title = order[groupIndex]
      if (!buckets[title] || buckets[title].length === 0) continue
      result.push({ heading: title, entry: null })
      for (var rowIndex = 0; rowIndex < buckets[title].length; rowIndex++)
        result.push({ heading: "", entry: buckets[title][rowIndex] })
    }
    return result
  }

  function measuredKeyWidth() {
    var widest = 0
    for (var i = 0; i < entries.length; i++) {
      var entry = entries[i]
      var key = entry && entry.length > 0 ? String(entry[0]) : ""
      widest = Math.max(widest, key.length * Commons.Style.font.bodySmall * 0.68)
    }
    return widest + Commons.Style.spacing.sm * 2
  }

  function measuredContentWidth() {
    var widest = 0
    for (var i = 0; i < entries.length; i++) {
      var entry = entries[i]
      var label = entry && entry.length > 1 ? String(entry[1]) : ""
      widest = Math.max(widest, label.length * Commons.Style.font.body * 0.56)
    }
    var chevronWidth = Commons.Style.font.body * 0.56 + Commons.Style.spacing.md
    var columnWidth = keyColumnWidth + Commons.Style.spacing.md + widest + Commons.Style.spacing.lg - chevronWidth
    return twoColumns ? 2 * columnWidth + Commons.Style.spacing.panelGap : columnWidth
  }

  anchors.top: parent.top
  anchors.horizontalCenter: parent.horizontalCenter
  anchors.topMargin: topOffset
  width: cardInnerWidth + contentLeftInset + contentRightInset
  height: contentColumn.implicitHeight + contentTopInset + contentBottomInset
  color: Commons.Color.menu.background
  borderSpec: Commons.Border.surfaceSpec("menu", "border", Commons.Color.menu.border, 1)
  radius: Commons.Style.cornerRadius
  padding: Commons.Style.spacing.popupPadding

  Column {
    id: contentColumn
    anchors.top: parent.top
    anchors.left: parent.left
    anchors.topMargin: root.contentTopInset
    anchors.leftMargin: root.contentLeftInset
    spacing: Commons.Style.spacing.sm

    Text {
      id: breadcrumbText
      visible: root.breadcrumb !== ""
      width: root.cardInnerWidth
      text: root.breadcrumb.split(" > ").join(" › ")
      textFormat: Text.PlainText
      color: Commons.Color.muted
      font.family: Commons.Style.font.family
      font.pixelSize: Commons.Style.font.bodySmall
      renderType: Text.NativeRendering
      elide: Text.ElideRight
    }

    Row {
      id: entryList
      width: root.cardInnerWidth
      spacing: root.twoColumns ? Commons.Style.spacing.panelGap : 0

      Repeater {
        model: root.twoColumns ? 2 : 1
        delegate: Column {
          id: entryColumn
          readonly property var columnRows: index === 0 ? root.firstColumnRows : root.secondColumnRows
          width: root.twoColumns ? (entryList.width - entryList.spacing) / 2 : entryList.width
          spacing: Commons.Style.spacing.xxs

          Repeater {
            model: entryColumn.columnRows
            delegate: Item {
          id: rowContainer
          required property var modelData
          readonly property var rowEntry: modelData.entry
          readonly property bool isHeading: modelData.heading !== ""
          readonly property string labelText: rowEntry && rowEntry.length > 1 ? String(rowEntry[1]) : ""
          readonly property bool opensSubmap: labelText.indexOf("+") === 0
          readonly property string visibleLabelText: opensSubmap ? labelText.substring(1).trim() : labelText
          width: entryColumn.width
          height: isHeading ? headingText.implicitHeight + Commons.Style.spacing.xs : rowContent.implicitHeight + Commons.Style.spacing.xxs

          Text {
            id: headingText
            anchors.left: parent.left
            anchors.leftMargin: Commons.Style.spacing.xs
            anchors.top: parent.top
            visible: rowContainer.isHeading
            text: rowContainer.modelData.heading
            textFormat: Text.PlainText
            color: Commons.Color.accent
            font.family: Commons.Style.font.family
            font.pixelSize: Commons.Style.font.bodySmall
            font.weight: Font.DemiBold
            renderType: Text.NativeRendering
          }

          Row {
            id: rowContent
            visible: !rowContainer.isHeading
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: Commons.Style.spacing.xs
            anchors.rightMargin: Commons.Style.spacing.xs
            spacing: Commons.Style.spacing.md

            Text {
              width: root.keyColumnWidth
              text: rowContainer.rowEntry && rowContainer.rowEntry.length > 0 ? String(rowContainer.rowEntry[0]) : ""
              textFormat: Text.PlainText
              color: Commons.Color.accent
              font.family: Commons.Style.font.family
              font.pixelSize: Commons.Style.font.bodySmall
              font.weight: Font.DemiBold
              renderType: Text.NativeRendering
              elide: Text.ElideRight
            }
            Text {
              width: Math.max(0, rowContent.width - root.keyColumnWidth - rowContent.spacing)
              text: rowContainer.visibleLabelText
              textFormat: Text.PlainText
              color: rowContainer.opensSubmap ? Commons.Color.accent : Commons.Color.menu.text
              font.family: Commons.Style.font.family
              font.pixelSize: Commons.Style.font.body
              font.weight: rowContainer.opensSubmap ? Font.Medium : Font.Normal
              renderType: Text.NativeRendering
              elide: Text.ElideRight
              verticalAlignment: Text.AlignVCenter
            }
            Text {
              visible: rowContainer.opensSubmap
              text: "›"
              color: Commons.Color.muted
              font.family: Commons.Style.font.family
              font.pixelSize: Commons.Style.font.body
              renderType: Text.NativeRendering
              verticalAlignment: Text.AlignVCenter
            }
          }
            }
          }
        }
      }
    }
  }
}
