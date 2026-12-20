/*
    SPDX-FileCopyrightText: 2017 Malte Veerman <malte.veerman@gmail.com>
    SPDX-FileCopyrightText: 2026 Sofía Amaro

    SPDX-License-Identifier: GPL-2.0-or-later
*/

// Current track applet without frame or header: a cover with rounded corners
// and a soft shadow, a large title, artist and album in grey, small rating
// stars and a single discreet line of statistics.
import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15
import org.kde.kirigami 2.14 as Kirigami
import org.kde.amarok.qml 1.0 as AmarokQml
import org.kde.amarok.currenttrack 1.0

AmarokQml.Applet {
    id: applet
    border.width: 0
    radius: 12
    color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.035)
    padding: 18
    Component.onCompleted: { appletHeader.visible = false; appletHeader.height = 0 }

    readonly property color ink: Kirigami.Theme.textColor
    readonly property color inkSecondary: Qt.rgba(ink.r, ink.g, ink.b, 0.62)
    readonly property color inkTertiary: Qt.rgba(ink.r, ink.g, ink.b, 0.42)
    readonly property bool hasTrack: CurrentTrackEngine.track !== ""

    // Cover art.
    Item {
        id: coverArt
        height: parent.height; width: height
        Rectangle {          // soft shadow
            anchors.fill: frame; anchors.topMargin: 6; anchors.leftMargin: 2; anchors.rightMargin: -2; anchors.bottomMargin: -8
            radius: frame.radius + 2; color: Qt.rgba(0, 0, 0, 0.16)
        }
        Rectangle {
            anchors.fill: frame; anchors.margins: -1; radius: frame.radius + 1; color: Qt.rgba(0, 0, 0, 0.10)
        }
        Rectangle {
            id: frame
            anchors.fill: parent; anchors.margins: 4
            radius: 8; color: Qt.rgba(applet.ink.r, applet.ink.g, applet.ink.b, 0.08)
            clip: true
            AmarokQml.PixmapItem {
                anchors.fill: parent
                visible: CurrentTrackEngine.hasValidCover
                source: CurrentTrackEngine.cover
            }
            Kirigami.Icon {
                anchors.centerIn: parent; width: parent.width*0.42; height: width
                visible: !CurrentTrackEngine.hasValidCover
                source: "media-default-album"
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: CurrentTrackEngine.displayCover() }
        }
    }

    ColumnLayout {
        visible: applet.hasTrack
        anchors { left: coverArt.right; leftMargin: 26; right: parent.right; verticalCenter: parent.verticalCenter }
        spacing: 2
        Label {
            Layout.fillWidth: true
            text: CurrentTrackEngine.track; textFormat: Text.PlainText; elide: Text.ElideRight
            font.family: "Inter Display"; font.pixelSize: Math.max(20, Math.min(34, applet.height*0.11)); font.weight: Font.DemiBold
            color: applet.ink
            CopyArea { targetText: parent.text }
        }
        Label {
            Layout.fillWidth: true
            text: CurrentTrackEngine.artist; textFormat: Text.PlainText; elide: Text.ElideRight
            font.family: "Inter Display"; font.pixelSize: Math.max(15, Math.min(22, applet.height*0.072))
            color: applet.inkSecondary
            CopyArea { targetText: parent.text }
        }
        Label {
            Layout.fillWidth: true
            text: CurrentTrackEngine.album; textFormat: Text.PlainText; elide: Text.ElideRight
            font.family: "Inter"; font.pixelSize: 14
            color: applet.inkTertiary
            CopyArea { targetText: parent.text }
        }
        AmarokQml.RatingItem {
            Layout.topMargin: 14
            Layout.preferredHeight: 18; Layout.preferredWidth: 18*5.6
            rating: CurrentTrackEngine.rating
            onClicked: CurrentTrackEngine.rating = newRating
        }
        Label {
            Layout.topMargin: 10; Layout.fillWidth: true; elide: Text.ElideRight
            font.family: "Inter"; font.pixelSize: 12
            color: applet.inkTertiary
            text: {
                const n = Number(CurrentTrackEngine.timesPlayed) || 0
                const plays = n === 0 ? i18nd("cl.swag.magi", "Not played yet") : i18ndp("cl.swag.magi", "1 play", "%1 plays", n)
                const lastPlayed = n === 0 ? "" : "  ·  " + i18nd("cl.swag.magi", "last played: %1", CurrentTrackEngine.lastPlayed)
                const score = (Number(CurrentTrackEngine.score) || 0) > 0 ? "  ·  " + i18nd("cl.swag.magi", "score %1", CurrentTrackEngine.score) : ""
                return plays + lastPlayed + score
            }
        }
    }

    Label {
        visible: !applet.hasTrack
        anchors { left: coverArt.right; leftMargin: 26; verticalCenter: parent.verticalCenter }
        text: i18nd("cl.swag.magi", "Nothing playing")
        font.family: "Inter Display"; font.pixelSize: 22
        color: applet.inkTertiary
    }
}
