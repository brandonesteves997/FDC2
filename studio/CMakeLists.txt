qt_add_executable(fdc2-studio main.cpp studiobackend.cpp studiobackend.h studiochecks.cpp studiochecks.h modeldoc.cpp modeldoc.h)
# Getting the big pages ready at build time saves seconds at every start. qmlcachegen in Qt 6.4.2 (Ubuntu) crashes on large files
# (see fdc2ui), so there they are compiled each time the Studio starts; the Windows build has a newer Qt.
if(Qt6_VERSION VERSION_LESS 6.5)
    set_source_files_properties(StudioMain.qml Inspector.qml TestDrive.qml ModelEditor.qml ModelView.qml ModelPanel.qml ModelShot.qml PROPERTIES QT_QML_SKIP_CACHEGEN TRUE)
endif()
# the Model editor needs Qt Quick 3D
set(STUDIO_3D "")
find_package(Qt6 6.4 QUIET OPTIONAL_COMPONENTS Quick3D)
if(TARGET Qt6::Quick3D)
    set(STUDIO_3D ModelEditor.qml ModelView.qml ModelPanel.qml ModelShot.qml)
endif()
qt_add_qml_module(fdc2-studio
    URI FDC2Studio
    VERSION 1.0
    QML_FILES StudioMain.qml PartsPanel.qml Inspector.qml ColourPicker.qml
              UiSection.qml UiHead.qml UiKey.qml UiSwitch.qml UiSlider.qml UiButton.qml UiChoice.qml UiField.qml UiDropdown.qml MadeFor.qml SpeedTag.qml LimitBar.qml
              UiTip.qml TipBubble.qml UiInfo.qml UiTabs.qml ${STUDIO_3D} ModelActions.js HelpSettings.js HelpPanel.qml ZonePicker.qml DemoPlayer.qml StudioMap.qml TestDrive.qml UiTiles.qml UiTick.qml FullPreview.qml FadeTone.qml UiFold.qml UiFoldRow.qml UiSegment.qml UiScrollBar.qml PlaceSliders.qml SlotControls.qml ModelColours.qml GradientEditor.qml PicturePicker.qml LayerSteps.qml VisSlider.qml
              PathLayer.qml ShapePanel.qml LinePanel.qml LayersPanel.qml MadePanel.qml MatFold.qml OwnParts.qml TileHost.qml SweepPanel.qml LimitPanel.qml
              ItemModel.js TiltFit.js UiStyle.js HelpText.js HelpDemos.js CarList.js StudioFonts.js
)
if(FDC2_VERSION)
    target_compile_definitions(fdc2-studio PRIVATE FDC2_VERSION_TEXT="${FDC2_VERSION}")
endif()
if(MSVC)
    target_compile_options(fdc2-studio PRIVATE /bigobj)
endif()
if(NOT Qt6_VERSION VERSION_LESS 6.5)
    set_target_properties(fdc2-studio PROPERTIES QT_QMLCACHEGEN_ARGUMENTS "--only-bytecode")        # the start-up saving without thousands of lines of generated C++
endif()
target_link_libraries(fdc2-studio PRIVATE fdc2ui fdc2uiplugin)
# S3g: a file picker for "Add from your computer" when Qt Widgets is installed (otherwise files are copied in by hand)
if(TARGET Qt6::Widgets)
    target_link_libraries(fdc2-studio PRIVATE Qt6::Widgets)
    target_compile_definitions(fdc2-studio PRIVATE FDC2_HAVE_WIDGETS)
endif()

# S3g: the README written into each themes and parts folder (how to make your own)
# the Studio's selection of fonts (StudioFonts.js): never in the app, a theme carries the ones it uses
file(GLOB STUDIO_FONTS CONFIGURE_DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/fonts/*.ttf")
qt_add_resources(fdc2-studio "studio-fonts" PREFIX "/studiofonts" BASE fonts FILES ${STUDIO_FONTS})
qt_add_resources(fdc2-studio "studio-tools" PREFIX "/tools" BASE ../tools/blender FILES ../tools/blender/glb_to_car_mesh.py)
qt_add_resources(fdc2-studio "studio-textures" PREFIX "/tools" BASE ../tools/textures FILES ../tools/textures/texture_set.py)
qt_add_resources(fdc2-studio "studio-readmes" PREFIX "/readmes" BASE readmes
    FILES readmes/themes.txt readmes/colour_palettes.txt readmes/faces.txt readmes/needles.txt readmes/rings.txt readmes/patterns.txt readmes/pictures.txt readmes/shapes.txt readmes/gauges.txt readmes/materials.txt readmes/scenes.txt readmes/cogs.txt readmes/lettering.txt readmes/icons.txt readmes/widgets.txt readmes/widget_my.txt readmes/widget_models.txt readmes/widget_gsensor.txt readmes/widget_visualiser.txt
           readmes/top.txt readmes/build_spec.txt readmes/start_up.txt readmes/scene_model.txt readmes/scene_ground.txt readmes/scene_edging.txt readmes/scene_prop.txt readmes/scene_fx.txt)

# Windows: the program icon and version details, no console window, and `cmake --install` lays out what the installer
# packs (installer/fdc2-studio.nsi; scripts/build-windows.ps1 runs the whole chain)
if(WIN32)
    set(FDC2_VERSION "1.0.0" CACHE STRING "FDC2 Studio version (the installer and the program's properties show it)")
    string(REGEX MATCHALL "[0-9]+" _fdc2_parts "${FDC2_VERSION}")
    list(LENGTH _fdc2_parts _fdc2_n)
    while(_fdc2_n LESS 4)                                    # 1.2 -> 1.2.0.0 (the Windows version has four numbers)
        list(APPEND _fdc2_parts 0)
        list(LENGTH _fdc2_parts _fdc2_n)
    endwhile()
    list(SUBLIST _fdc2_parts 0 4 _fdc2_parts)
    string(REPLACE ";" "," FDC2_VERSION_COMMA "${_fdc2_parts}")
    set(FDC2_ICON_FILE "${CMAKE_CURRENT_SOURCE_DIR}/windows/fdc2.ico")
    configure_file(windows/fdc2-studio.rc.in ${CMAKE_CURRENT_BINARY_DIR}/fdc2-studio.rc @ONLY)
    target_sources(fdc2-studio PRIVATE ${CMAKE_CURRENT_BINARY_DIR}/fdc2-studio.rc)
    set_target_properties(fdc2-studio PROPERTIES WIN32_EXECUTABLE ON)
    install(TARGETS fdc2-studio RUNTIME DESTINATION .)
    install(DIRECTORY ../licences/ DESTINATION licences FILES_MATCHING PATTERN "*.txt")
endif()

# starter parts: put into the library folders once (your own go beside them)
file(GLOB_RECURSE STUDIO_STARTERS ${CMAKE_CURRENT_SOURCE_DIR}/starters/*.svg ${CMAKE_CURRENT_SOURCE_DIR}/starters/*.png ${CMAKE_CURRENT_SOURCE_DIR}/starters/*.qml ${CMAKE_CURRENT_SOURCE_DIR}/starters/*.json)
qt_add_resources(fdc2-studio "studio-starters" PREFIX "/starters" BASE ${CMAKE_CURRENT_SOURCE_DIR}/starters FILES ${STUDIO_STARTERS})
