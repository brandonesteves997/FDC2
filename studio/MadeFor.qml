// Copyright (C) 2026 brandonesteves997. Part of FDC2. SPDX-License-Identifier: GPL-3.0-only
import QtQuick
import "UiStyle.js" as S
import "HelpText.js" as H
import "CarList.js" as CL
import "qrc:/FDC2/Speeds.js" as Speeds

// What a theme is built for: any car data, OBD or the CAN bus. OBD asks for the car's year and how quick its OBD is (both
// filled in from the car). Then how many gauges that copes with, and why.
Column {
    id: mf
    property string src: "all"                 // all | obd | can
    property int year: 0                       // 0 = the car's own
    property string speed: ""                  // slow | medium | fast, chosen for this theme ("" = the car's own)
    property var car: ({})
    signal picked(string src, int year, string speed)
    readonly property var obd: CL.obdFor(speed !== "" ? Object.assign({}, car, { obd: speed }) : car, year)
    width: parent ? parent.width : 280
    spacing: S.sp3
    UiDropdown {
        label: "Built for"; tip: H.tip("madefor")
        options: [{ k: "all", n: "All" }, { k: "obd", n: "OBD" }, { k: "can", n: "CAN bus" }]
        current: mf.src
        onPicked: (k) => mf.picked(k, mf.year, mf.speed)
    }
    UiDropdown {
        visible: mf.src === "obd"
        label: "Year of the car"; tip: H.tip("madefor")
        options: visible ? CL.yearOptions(mf.car.brand || "", mf.car.model || "") : []
        current: mf.obd.year > 0 ? "" + mf.obd.year : ""
        onPicked: (k) => mf.picked(mf.src, Number(k), "")
    }
    UiChoice {
        visible: mf.src === "obd"
        label: "OBD speed"; info: CL.SPEED_INFO
        options: CL.SPEED_OPTIONS
        current: mf.obd.speed
        onPicked: (k) => mf.picked(mf.src, mf.year, k)
    }
    Text {
        visible: mf.src === "obd"
        width: parent.width; wrapMode: Text.WordWrap; color: S.dim; font.pixelSize: S.fsSmall
        text: CL.obdNote(mf.obd)
    }
    Text {
        visible: mf.src === "obd" && mf.obd.early
        width: parent.width; wrapMode: Text.WordWrap; color: S.warn; font.pixelSize: S.fsSmall
        text: CL.EARLY
    }
    Rectangle {                                // the limit, and why
        visible: mf.src !== "all"
        width: parent.width; height: lim.height + S.sp4; radius: S.radius; color: S.panel2; border.color: S.warn
        Text {
            id: lim
            x: S.sp3; y: S.sp2; width: parent.width - 2 * S.sp3; wrapMode: Text.WordWrap; color: S.warn; font.pixelSize: S.fsSmall; lineHeight: 1.15
            text: mf.src === "obd"
                  ? "Best with up to " + Speeds.limitText(mf.obd.speed) + ".\nOver OBD, FDC2 has to ask the car for each reading. Too many quick gauges and they all respond slower."
                  : "Best with up to " + Speeds.limitText("can") + ".\nOn the CAN bus the car sends its readings by itself. Too much to draw is what slows a theme down."
        }
    }
}
