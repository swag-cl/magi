/*
    SPDX-FileCopyrightText: 2014 Marco Martin <mart@kde.org>
    SPDX-FileCopyrightText: 2026 Sofía Amaro

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import QtQuick.Templates as T
import QtQuick.Layouts
import QtQuick.Window

import org.kde.config // KAuthorized
import org.kde.kcmutils // KCMLauncher
import org.kde.plasma.components as PlasmaComponents3
import org.kde.milou as Milou
import org.kde.krunner.private.view
import org.kde.kirigami as Kirigami
import org.kde.plasma.workspace.dbus as DBus

ColumnLayout {
    id: root

    required property RunnerWindow runnerWindow
    property string query
    property string singleRunner
    property bool showHistory: false
    property string priorSearch: ""
    property alias runnerManager: results.runnerManager

    LayoutMirroring.enabled: Application.layoutDirection === Qt.RightToLeft
    LayoutMirroring.childrenInherit: true

    function isKeyUp(event) {
        return (event.modifiers === Qt.NoModifier && event.key === Qt.Key_Up) || (event.modifiers & Qt.ControlModifier && event.key === Qt.Key_K)
    }
    function isKeyDown(event) {
        return (event.modifiers === Qt.NoModifier && event.key === Qt.Key_Down) || (event.modifiers & Qt.ControlModifier && event.key === Qt.Key_J)
    }

    // Spacing needs to be 0 to not make the last spacer item add a fake margin
    spacing: 0

    Connections {
        target: root.runnerWindow
        function onHistoryBehaviorChanged() {
            root.runnerManager.historyEnabled = root.runnerWindow.historyBehavior !== RunnerWindow.Disabled
        }
        function onActivityChanged(activity) {
            if (activity) {
                root.runnerManager.setHistoryEnvironmentIdentifier(activity)
            }
        }
    }
    Component.onCompleted: {
        askHints()
        runnerManager.historyEnabled = runnerWindow.historyBehavior !== RunnerWindow.Disabled
    }

    onQueryChanged: {
        queryField.text = query;
    }

    Connections {
        target: root.runnerWindow
        function onVisibleChanged() {
            if (root.runnerWindow.visible) {
                queryField.forceActiveFocus();
                listView.currentIndex = -1
                root.askHints()
                if (root.runnerWindow.retainPriorSearch) {
                    // If we manually specified a query(D-Bus invocation) we don't want to retain the prior search
                    if (!root.query) {
                        queryField.text = root.priorSearch
                        queryField.select(root.query.length, 0)
                        fadedTextCompletion.text = ""
                    }
                }
            } else {
                if (root.runnerWindow.retainPriorSearch) {
                    root.priorSearch = root.query
                }
                root.singleRunner = ""
                root.query = ""
                fadedTextCompletion.text = "";
                root.showHistory = false
            }
        }
    }

    Connections {
        target: root
        function onShowHistoryChanged() {
            if (root.showHistory) {
                // we store 50 entries in the history but only show 20 in the UI so it doesn't get too huge
                listView.model = root.runnerManager.history.slice(0, 20)
            } else {
                listView.model = []
            }
        }
    }
    
    // Things to try, asked to Magi Runner (runner/magi-runner), if it is installed.
    property var hints: []
    function askHints() {
        const reply = DBus.SessionBus.asyncCall({ service: "cl.swag.magi.runner", path: "/runner", iface: "cl.swag.magi.Runner", member: "Hints", arguments: [], signature: "" });
        reply.finished.connect(() => { if (reply.isValid) root.hints = Array.from(reply.value); reply.destroy() });
    }

    RowLayout {
        Layout.alignment: Qt.AlignTop
        Layout.preferredWidth: 700
        Layout.margins: 6
        spacing: 4

        Keys.onEscapePressed: root.runnerWindow.visible = false

        Kirigami.Icon {
            Layout.preferredWidth: 24; Layout.preferredHeight: 24; Layout.leftMargin: 10; Layout.rightMargin: 8
            visible: !root.singleRunner
            source: "search-symbolic"; isMask: true; color: Kirigami.Theme.textColor; opacity: 0.85
        }
        Glyph {
            visible: !!root.singleRunner
            glyph: results.singleRunnerMetaData.iconName ?? ""; on: true
            text: i18n("Showing only results from %1", results.singleRunnerMetaData.name)
            onClicked: { root.singleRunner = ""; root.query = ""; fadedTextCompletion.text = ""; queryField.forceActiveFocus() }
        }
        T.TextField {
            id: queryField
            property bool allowCompletion: false
            readonly property ListView activeListView: historyScrollView.visible ? listView : results

            Layout.fillWidth: true
            implicitHeight: 46; verticalAlignment: TextInput.AlignVCenter
            focus: true; selectByMouse: true; activeFocusOnPress: true
            color: Kirigami.Theme.textColor; selectionColor: Kirigami.Theme.highlightColor; selectedTextColor: Kirigami.Theme.highlightedTextColor
            font { family: Kirigami.Theme.defaultFont.family; pixelSize: 20 }
            Accessible.name: hint.text

            KeyNavigation.up: activeListView
            KeyNavigation.down: activeListView
            KeyNavigation.right: configureButton

            PlasmaComponents3.Label {
                id: hint
                anchors.fill: parent; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight
                visible: queryField.length === 0 && queryField.preeditText.length === 0; opacity: 0.6; font: queryField.font
                text: results.singleRunner ? i18nc("Textfield placeholder text, query specific KRunner plugin", "Search '%1'…", results.singleRunnerMetaData.name) : i18nc("Textfield placeholder text", "Search…")
            }
            PlasmaComponents3.Label {
                id: fadedTextCompletion
                anchors.fill: parent; verticalAlignment: Text.AlignVCenter; elide: Text.ElideRight
                visible: text !== queryField.text && queryField.contentWidth < queryField.width - 8
                opacity: 0.45; textFormat: Text.PlainText; font: queryField.font; z: -1
            }

            function focusCurrentListView() {
                if (listView.count > 0) {
                    listView.forceActiveFocus();
                } else if (results.count > 0) {
                    results.forceActiveFocus();
                }
            }

            onTextChanged: {
                root.query = queryField.text
                if (!allowCompletion || !root.query ) { // Clear suggestion in case it was disabled or the query is cleared
                    fadedTextCompletion.text = ""
                } else if (root.runnerWindow.historyBehavior === RunnerWindow.CompletionSuggestion) {
                    // Match the user's exact typed characters to account for case insensitive matches
                    fadedTextCompletion.text = text + root.runnerManager.getHistorySuggestion(text).substring(text.length)
                } else if (length > 0 && root.runnerWindow.historyBehavior === RunnerWindow.ImmediateCompletion) {
                    var oldText = text
                    var suggestedText = root.runnerManager.getHistorySuggestion(text);
                    if (suggestedText.length > 0) {
                        text = text + suggestedText.substr(oldText.length)
                        select(text.length, oldText.length)
                    }
                }
            }
            Keys.onPressed: event => {
                allowCompletion = (event.key !== Qt.Key_Backspace && event.key !== Qt.Key_Delete)
                // We only need to handle the Key_End case, the first item is focused by default
                if (event.key === Qt.Key_End && results.count > 0 && cursorPosition === text.length) {
                    results.currentIndex = results.count - 1
                    event.accepted = true;
                    focusCurrentListView()
                }
                if (root.runnerWindow.historyBehavior === RunnerWindow.CompletionSuggestion
                    && fadedTextCompletion.text.length > 0
                    && cursorPosition === text.length
                    && event.key === Qt.Key_Right
                ) {
                    queryField.text = fadedTextCompletion.text
                    fadedTextCompletion.text = ""
                    event.accepted = true
                }
                if (root.isKeyUp(event) || root.isKeyDown(event)) {
                    event.accepted = true
                    if (root.isKeyUp(event)) {
                        if (!results.visible && !listView.visible) {
                            return
                        }
                        activeListView.currentIndex = activeListView.count - 1
                        KeyNavigation.up.forceActiveFocus(Qt.BacktabFocusReason);
                    } else if (queryField.text.length === 0 && !root.showHistory) {
                        root.showHistory = true
                        focusCurrentListView()
                    } else {
                        activeListView.incrementCurrentIndex();
                        KeyNavigation.down.forceActiveFocus(Qt.TabFocusReason);
                    }
                }
                !event.accepted && results.navigationKeyHandler(event)
            }
            Keys.onTabPressed: event => {
                if (root.runnerWindow.historyBehavior === RunnerWindow.CompletionSuggestion
                    && fadedTextCompletion.text && queryField.text !== fadedTextCompletion.text) {
                    queryField.text = fadedTextCompletion.text
                    fadedTextCompletion.text = ""
                } else if (results.count > 0 && root.query.length > 0) {
                    // On to the buttons of the result, then to the next one.
                    results.forceActiveFocus()
                    results.currentItem?.activateNextAction()
                } else {
                    event.accepted = false
                }
            }
            function closeOrRun(event) {
                // Close KRunner if no text was typed and enter was pressed, FEATURE: 211225
                if (!root.query) {
                    root.runnerWindow.visible = false
                } else {
                    results.runCurrentIndex(event)
                }
            }
            Keys.onEnterPressed: event => closeOrRun(event)
            Keys.onReturnPressed: event => closeOrRun(event)
        }
        PlasmaComponents3.BusyIndicator {
            Layout.preferredWidth: 22; Layout.preferredHeight: 22; Layout.rightMargin: 4
            visible: running; running: slow.shown
            Timer { id: slow; property bool shown: false; running: results.querying; interval: 500; onRunningChanged: if (!results.querying) shown = false; onTriggered: shown = results.querying }
        }
        Glyph {
            visible: queryField.length > 0; glyph: "window-close-symbolic"; text: i18ndc("plasmashellprivateplugin", "@action:button", "Clear")
            onClicked: { queryField.clear(); queryField.forceActiveFocus() }
        }
        Glyph {
            visible: queryField.length === 0 && root.runnerManager.historyEnabled && root.runnerManager.history.length > 0
            glyph: "view-history-symbolic"; text: i18n("Recent Queries"); on: root.showHistory
            onClicked: { root.showHistory = !root.showHistory; if (root.showHistory) listView.forceActiveFocus(); else queryField.forceActiveFocus() }
        }
        Glyph {
            id: configureButton
            glyph: "configure-symbolic"; text: i18n("Configure KRunner…")
            onClicked: { root.runnerWindow.visible = false; KCMLauncher.open("plasma/kcms/desktop/kcm_krunnersettings") }
            visible: KAuthorized.authorizeControlModule("kcm_krunnersettings")
            KeyNavigation.right: pinButton
            KeyNavigation.down: queryField.activeListView
        }
        Glyph {
            id: pinButton
            glyph: "window-pin-symbolic"; text: i18n("Keep Open"); on: root.runnerWindow.pinned
            onClicked: root.runnerWindow.pinned = !root.runnerWindow.pinned
            KeyNavigation.down: queryField.activeListView
        }
    }

    Flow {
        id: chips
        visible: root.query.length === 0 && !root.showHistory && !root.singleRunner && root.hints.length > 0
        Layout.preferredWidth: 700; Layout.maximumWidth: 700; Layout.leftMargin: 10; Layout.rightMargin: 10; Layout.topMargin: 2; Layout.bottomMargin: 10
        spacing: 8
        Repeater {
            model: root.hints
            T.AbstractButton {
                id: chip
                required property string modelData
                implicitWidth: label.implicitWidth + 24; implicitHeight: 32; hoverEnabled: true; focusPolicy: Qt.NoFocus
                Accessible.name: modelData
                background: Rectangle { radius: 16; color: Qt.alpha(Kirigami.Theme.textColor, chip.down ? 0.2 : chip.hovered ? 0.15 : 0.08) }
                contentItem: PlasmaComponents3.Label { id: label; text: chip.modelData.replace("…", "").trim(); horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; font.pixelSize: 13 }
                // An example ending in «…» waits for the rest.
                onClicked: { queryField.text = modelData.replace("…", " "); queryField.cursorPosition = queryField.length; queryField.forceActiveFocus() }
            }
        }
    }

    PlasmaComponents3.ScrollView {
        visible: results.count > 0
        enabled: visible
        PlasmaComponents3.ScrollBar.horizontal.policy: PlasmaComponents3.ScrollBar.AlwaysOff
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(results.contentHeight, Screen.height * 0.55)
        Layout.margins: 6
        Layout.topMargin: 2

        // vim bindings for moving out of ResultsView need to be handled here, it already has its
        // own Keys.onPressed handler
        Keys.onPressed: event => {
            if (event.modifiers & Qt.ControlModifier && (event.key == Qt.Key_J || event.key == Qt.Key_K)) {
                queryField.forceActiveFocus(event.key == Qt.Key_J ? Qt.TabFocusReason : Qt.BacktabFocusReason)
                event.accepted = true;
            }
        }

        Milou.ResultsView {
            id: results
            queryString: root.query
            queryField: queryField
            singleRunner: root.singleRunner

            keyNavigationWraps: false
            highlight: null
            limit: 18
            section.delegate: Heading {}
            delegate: ResultRow {}
            Keys.onEscapePressed: {
                root.runnerWindow.visible = false
            }
            KeyNavigation.up: queryField
            KeyNavigation.down: queryField

            onActivated: {
                if (!root.runnerWindow.pinned) {
                    root.runnerWindow.visible = false
                }
            }

            onUpdateQueryString: (text, cursorPosition) => {
                queryField.text = text
                queryField.select(cursorPosition, root.query.length)
                queryField.focus = true;
            }
        }
    }

    PlasmaComponents3.ScrollView {
        id: historyScrollView
        PlasmaComponents3.ScrollBar.horizontal.policy: PlasmaComponents3.ScrollBar.AlwaysOff
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(listView.contentHeight, Screen.height * 0.45)
        Layout.margins: 6
        Layout.topMargin: 2
        visible: root.query.length === 0 && listView.count > 0
        // don't accept keyboard input when not visible so the keys propagate to the other list
        enabled: visible

        ListView {
            id: listView // needs this id so the delegate can access it
            keyNavigationWraps: false
            highlightMoveDuration: 0
            activeFocusOnTab: true
            model: []
            header: Heading { section: i18n("Recent Queries") }
            delegate: ResultRow {
                required property var modelData
                model: ({ decoration: "view-history" })
                displayText: modelData
                actions: [{ iconSource: "list-remove-symbolic", text: i18n("Remove") }]
            }

            onActiveFocusChanged: {
                if (!activeFocus && currentIndex == listView.count-1) {
                    currentIndex = 0;
                }
            }
            KeyNavigation.up: queryField
            KeyNavigation.down: queryField
            Keys.onReturnPressed: runCurrentIndex(event)
            Keys.onEnterPressed: runCurrentIndex(event)

            Keys.onTabPressed: {
                if (currentIndex == listView.count-1) {
                    listView.nextItemInFocusChain(true).forceActiveFocus();
                } else {
                    incrementCurrentIndex()
                }
            }
            Keys.onBacktabPressed: {
                if (currentIndex == 0) {
                    listView.nextItemInFocusChain(false).forceActiveFocus();
                } else {
                    decrementCurrentIndex()
                }
            }
            Keys.onPressed: event => {
                if (root.isKeyUp(event)) {
                    event.accepted = true;
                    if (currentIndex === 0) {
                        KeyNavigation.up.forceActiveFocus(Qt.BacktabFocusReason)
                    }
                    decrementCurrentIndex();
                } else if (root.isKeyDown(event)) {
                    event.accepted = true;
                    if (currentIndex !== count - 1) {
                        KeyNavigation.down.forceActiveFocus(Qt.TabFocusReason)
                    }
                    incrementCurrentIndex();
                } else if (event.text !== "" && !event.accepted) {
                    // This prevents unprintable control characters from being inserted
                    if (event.key == Qt.Key_Escape) {
                        root.showHistory = false
                    } else if (!/[\x00-\x1F\x7F]/.test(event.text)) {
                        queryField.text += event.text;
                    }
                    queryField.focus = true;
                }
            }


            function runCurrentIndex(event) {
                var entry = root.runnerManager.history[currentIndex]
                if (entry) {
                    // If user presses Shift+Return to invoke an action, invoke the first runner action
                    if (event && event.modifiers === Qt.ShiftModifier
                            && currentItem.actions && currentItem.actions.length > 0) {
                        runAction(0);
                        return
                    }

                    queryField.text = entry
                    queryField.forceActiveFocus();
                }
            }

            function runAction(actionIndex) {
                if (actionIndex === 0) {
                    // QStringList changes just reset the model, so we'll remember the index and set it again
                    var currentIndex = listView.currentIndex
                    root.runnerManager.removeFromHistory(currentIndex)
                    model = root.runnerManager.history
                    listView.currentIndex = currentIndex
                }
            }
        }

    }

    // to align the layout to the top of any pending space in the view
    Item {
        Layout.fillHeight: true
    }
}
