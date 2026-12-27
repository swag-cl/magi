/*
    SPDX-FileCopyrightText: 2026 Sofía Amaro

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Fingerprint indicator for the lock screen. It follows what fprintd announces
// instead of guessing: bright and pulsing only while the reader is waiting for
// a finger, red when the finger was not recognized. fprintd also has
// finger-needed and finger-present properties, but some drivers (Synaptics
// among them) never update those.
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.workspace.dbus as DBus

ColumnLayout {
    id: root
    property bool active: false       // the prompt is on screen
    property bool listening: false    // the reader is waiting for a finger
    property string feedback: ""      // "", "retry", "failed" or "matched"
    readonly property bool animated: Kirigami.Units.longDuration > 1
    spacing: 8

    onActiveChanged: if (!active) { listening = false; feedback = ""; }

    DBus.SignalWatcher {
        busType: DBus.BusType.System
        service: "net.reactivated.Fprint"
        path: "/net/reactivated/Fprint/Device/0"
        iface: "net.reactivated.Fprint.Device"

        function dbusVerifyFingerSelected(finger) {
            root.listening = true;
            timeout.restart();
        }
        function dbusVerifyStatus(result, done) {
            if (done) {
                root.listening = false;
            }
            if (!root.active) {
                return;
            }
            const name = String(result); // arrives as a wrapper object, so === never matches
            const next = name === "verify-match" ? "matched" : name === "verify-no-match" ? "failed" : "retry";
            if (next === "failed" && root.feedback !== "failed") {
                shake.restart();
            }
            root.feedback = next;
            feedbackTimer.restart();
        }
    }
    Timer { id: timeout; interval: 30000; onTriggered: root.listening = false } // pam_fprintd gives up without telling
    Timer { id: feedbackTimer; interval: 1600; onTriggered: root.feedback = "" }

    Item {
        id: badge
        readonly property color tint: root.feedback === "failed" ? "#ff8f87" : root.feedback === "matched" ? "#8fe3a8" : "white"
        Layout.alignment: Qt.AlignHCenter
        implicitWidth: 52
        implicitHeight: 52
        transform: Translate { id: offset }
        opacity: root.listening || root.feedback !== "" ? 1 : 0.32
        Behavior on opacity { NumberAnimation { duration: 180 } }

        Rectangle { // pulse
            anchors.centerIn: parent
            width: parent.width; height: width; radius: width / 2
            color: "transparent"
            border { width: 1.5; color: badge.tint }
            opacity: 0
            visible: root.listening && root.feedback === ""
            SequentialAnimation on scale {
                running: root.listening && root.animated
                loops: Animation.Infinite
                NumberAnimation { from: 1; to: 1.38; duration: 1500; easing.type: Easing.OutCubic }
                PauseAnimation { duration: 300 }
            }
            SequentialAnimation on opacity {
                running: root.listening && root.animated
                loops: Animation.Infinite
                NumberAnimation { from: 0.6; to: 0; duration: 1500; easing.type: Easing.OutCubic }
                PauseAnimation { duration: 300 }
            }
        }
        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: Qt.alpha(badge.tint, root.listening || root.feedback !== "" ? 0.20 : 0.10)
            border { width: 1; color: Qt.alpha(badge.tint, root.listening || root.feedback !== "" ? 0.55 : 0.24) }
        }
        Kirigami.Icon {
            anchors.centerIn: parent
            width: 46; height: 46 // the glyph fills about two thirds of its canvas
            roundToIconSize: false
            source: "fingerprint-symbolic"
            fallback: "auth-fingerprint-symbolic"
            isMask: true
            color: badge.tint
        }
        SequentialAnimation {
            id: shake
            loops: 2
            NumberAnimation { target: offset; property: "x"; to: 7; duration: 55 }
            NumberAnimation { target: offset; property: "x"; to: -7; duration: 90 }
            NumberAnimation { target: offset; property: "x"; to: 0; duration: 55 }
        }
    }
    Text {
        Layout.alignment: Qt.AlignHCenter
        text: root.feedback === "failed" ? i18ndc("cl.swag.magi", "@info:status lock screen", "Fingerprint not recognized")
            : root.feedback === "retry" ? i18ndc("cl.swag.magi", "@info:status lock screen", "Cover the whole reader with your finger")
            : root.feedback === "matched" ? i18ndc("cl.swag.magi", "@info:status lock screen", "Fingerprint recognized")
            : root.listening ? i18ndc("cl.swag.magi", "@info:usagetip lock screen", "Touch the fingerprint reader")
            : i18ndc("cl.swag.magi", "@info:status lock screen", "Starting the fingerprint reader…")
        color: "white"
        opacity: root.listening || root.feedback !== "" ? 0.92 : 0.6
        font.family: "Inter"
        font.pixelSize: 13
        renderType: Text.QtRendering
        Accessible.name: text
    }
}
