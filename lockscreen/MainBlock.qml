/*
    SPDX-FileCopyrightText: 2016 David Edmundson <davidedmundson@kde.org>
    SPDX-FileCopyrightText: 2026 Sofía Amaro

    SPDX-License-Identifier: LGPL-2.0-or-later
*/

import QtQuick

import QtQuick.Layouts
import QtQuick.Controls as QQC2

import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami
import org.kde.kscreenlocker as ScreenLocker

import org.kde.breeze.components

SessionManagementScreen {
    id: sessionManager

    property alias passwordInputVisible: passwordLayout.visible
    readonly property alias mainPasswordBox: passwordBox
    property bool lockScreenUiVisible: false
    property alias showPassword: passwordBox.showPassword

    //the y position that should be ensured visible when the on screen keyboard is visible
    property int visibleBoundary: mapFromItem(loginButton, 0, 0).y
    onHeightChanged: visibleBoundary = mapFromItem(loginButton, 0, 0).y + loginButton.height + Kirigami.Units.smallSpacing
    /*
     * Login has been requested with the following username and password
     * If username field is visible, it will be taken from that, otherwise from the "name" property of the currentIndex
     */
    signal passwordResult(string password)

    onUserSelected: {
        const nextControl = (passwordBox.visible ? passwordBox : loginButton);
        // Don't startLogin() here, because the signal is connected to the
        // Escape key as well, for which it wouldn't make sense to trigger
        // login. Using TabFocusReason, so that the loginButton gets the
        // visual highlight.
        nextControl.forceActiveFocus(Qt.TabFocusReason);
    }

    function startLogin() {
        const password = passwordBox.text

        // This is partly because it looks nicer, but more importantly it
        // works round a Qt bug that can trigger if the app is closed with a
        // TextField focused.
        //
        // See https://bugreports.qt.io/browse/QTBUG-55460
        loginButton.forceActiveFocus();
        passwordBox.showPassword = false;
        passwordResult(password);
    }

    RowLayout {
        id: passwordLayout
        Layout.alignment: Qt.AlignHCenter

        // Translucent pill-shaped password field with the unlock arrow inside.
        PlasmaComponents3.TextField {
            id: passwordBox
            property bool showPassword: false
            echoMode: showPassword ? TextInput.Normal : TextInput.Password
            passwordCharacter: "●"
            Layout.preferredWidth: 250
            Layout.alignment: Qt.AlignHCenter
            implicitHeight: 36
            leftPadding: 16
            rightPadding: 42
            verticalAlignment: TextInput.AlignVCenter
            color: "white"
            placeholderTextColor: Qt.rgba(1, 1, 1, 0.62)
            selectionColor: Qt.rgba(1, 1, 1, 0.35)
            selectedTextColor: "white"
            font.family: "Inter"
            font.pixelSize: 14
            text: PasswordSync.password
            placeholderText: i18ndc("plasma_shell_org.kde.plasma.desktop", "@info:placeholder in text field", "Password")
            focus: true
            cursorVisible: visible
            background: Rectangle {
                radius: height / 2
                color: Qt.rgba(1, 1, 1, passwordBox.activeFocus ? 0.20 : 0.14)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, passwordBox.activeFocus ? 0.38 : 0.24)
                Behavior on color { ColorAnimation { duration: 140 } }
            }

            onAccepted: {
                if (sessionManager.lockScreenUiVisible) {
                    sessionManager.startLogin();
                }
            }
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Left && !text) {
                    sessionManager.userList.decrementCurrentIndex();
                    event.accepted = true
                }
                if (event.key === Qt.Key_Right && !text) {
                    sessionManager.userList.incrementCurrentIndex();
                    event.accepted = true
                }
            }
            Connections {
                target: root
                function onClearPassword() {
                    passwordBox.forceActiveFocus()
                    passwordBox.text = "";
                    passwordBox.text = Qt.binding(() => PasswordSync.password);
                }
                function onNotificationRepeated() {
                    sessionManager.playHighlightAnimation();
                }
            }

            PlasmaComponents3.AbstractButton {
                id: loginButton
                Accessible.name: i18ndc("plasma_shell_org.kde.plasma.desktop", "@action:button accessible only", "Unlock")
                anchors.right: parent.right
                anchors.rightMargin: 4
                anchors.verticalCenter: parent.verticalCenter
                width: 28; height: 28
                hoverEnabled: true
                opacity: passwordBox.text.length > 0 ? 1 : 0.4
                Behavior on opacity { NumberAnimation { duration: 140 } }
                contentItem: Item {}
                background: Rectangle {
                    radius: 14
                    color: Qt.rgba(1, 1, 1, loginButton.down ? 0.45 : loginButton.hovered ? 0.34 : 0.24)
                    Image {
                        anchors.centerIn: parent
                        width: 16; height: 16
                        sourceSize: Qt.size(16*2, 16*2)
                        source: "file:///usr/share/icons/breeze-dark/actions/16/arrow-right.svg"
                    }
                }
                onClicked: sessionManager.startLogin()
                Keys.onEnterPressed: clicked()
                Keys.onReturnPressed: clicked()
            }
        }
        Binding {
            target: PasswordSync
            property: "password"
            value: passwordBox.text
        }
    }

    component FailableLabel : PlasmaComponents3.Label {
        id: _failableLabel
        required property int kind
        required property string label

        visible: authenticator.authenticatorTypes & kind
        text: label
        textFormat: Text.PlainText
        horizontalAlignment: Text.AlignHCenter
        Layout.fillWidth: true
        color: "white"
        opacity: 0.72
        font.family: "Inter"
        font.pixelSize: 12
        Layout.topMargin: 4

        RejectPasswordAnimation {
            id: _rejectAnimation
            target: _failableLabel
            onFinished: _timer.restart()
        }

        Connections {
            target: authenticator
            function onNoninteractiveError(kind, authenticator) {
                if (kind & _failableLabel.kind) {
                    _failableLabel.text = Qt.binding(() => authenticator.errorMessage)
                    _rejectAnimation.start()
                }
            }
        }
        Timer {
            id: _timer
            interval: Kirigami.Units.humanMoment
            onTriggered: {
                _failableLabel.text = Qt.binding(() => _failableLabel.label)
            }
        }
    }

    // In a Loader, so a missing module costs the indicator and not the lock screen.
    Loader {
        id: fingerprint
        Layout.fillWidth: true
        Layout.topMargin: 14
        visible: status === Loader.Ready && (authenticator.authenticatorTypes & ScreenLocker.Authenticator.Fingerprint)
        source: Qt.resolvedUrl("MagiFingerprint.qml")
        Binding {
            target: fingerprint.item
            property: "active"
            value: sessionManager.lockScreenUiVisible
            when: fingerprint.status === Loader.Ready
        }
    }
    FailableLabel {
        kind: fingerprint.status === Loader.Error ? ScreenLocker.Authenticator.Fingerprint : 0
        label: i18ndc("plasma_shell_org.kde.plasma.desktop", "@info:usagetip", "(or scan your fingerprint on the reader)").replace(/^\(|\)$/g, "")
    }
    FailableLabel {
        kind: ScreenLocker.Authenticator.Smartcard
        label: i18ndc("plasma_shell_org.kde.plasma.desktop", "@info:usagetip", "(or scan your smartcard)")
    }
}
