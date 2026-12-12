qt_add_executable(e85-studio main.cpp studiobackend.cpp studiobackend.h drivesim.cpp drivesim.h studiochecks.cpp studiochecks.h)
# qmlcachegen in Qt 6.4.2 has crashed on large files here (see e85ui); the Studio window is compiled at start-up instead
set_source_files_properties(StudioMain.qml Inspector.qml TestDrive.qml PROPERTIES QT_QML_SKIP_CACHEGEN TRUE)
qt_add_qml_module(e85-studio
    URI E85Studio
    VERSION 1.0
    QML_FILES StudioMain.qml PartsPanel.qml Inspector.qml ColourPicker.qml
              UiSection.qml UiSwitch.qml UiSlider.qml UiButton.qml UiChoice.qml UiField.qml UiDropdown.qml
              UiTip.qml UiInfo.qml UiTabs.qml HelpPanel.qml ZonePicker.qml DemoPlayer.qml StudioMap.qml TestDrive.qml UiTiles.qml FullPreview.qml FadeTone.qml UiFold.qml UiSegment.qml UiScrollBar.qml
              ItemModel.js UiStyle.js HelpText.js HelpDemos.js CarList.js
)
target_link_libraries(e85-studio PRIVATE e85ui e85uiplugin)
