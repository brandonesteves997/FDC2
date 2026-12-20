# e85ui: everything the head unit and the FDC2 Studio share.
# A static library that also holds the QML module "E85" (loaded as qrc:/E85/...).
qt_add_library(e85ui STATIC
    e85core.cpp e85core.h
    audiospectrum.cpp audiospectrum.h
    visualiseritem.cpp visualiseritem.h
    vehiclestate.cpp vehiclestate.h obdreader.cpp obdreader.h phonemotion.cpp phonemotion.h drivesim.cpp drivesim.h
    cansource.cpp cansource.h ibussource.cpp ibussource.h
    config.cpp config.h powermanager.cpp powermanager.h thememanager.cpp thememanager.h
    layoutmanager.cpp layoutmanager.h buscommands.cpp buscommands.h audio.cpp audio.h
    projection.cpp projection.h applauncher.cpp applauncher.h
    e85zip.cpp e85zip.h screenprofiles.cpp screenprofiles.h themepackage.cpp themepackage.h
    themeimporter.cpp themeimporter.h appfont.h)

# Shipped screen profiles and car profiles (repo folders profiles/ and vehicles/), read as :/e85data/...
file(GLOB E85_PROFILE_FILES ${CMAKE_CURRENT_SOURCE_DIR}/../profiles/*.json ${CMAKE_CURRENT_SOURCE_DIR}/../vehicles/*.json)
qt_add_resources(e85ui "e85-data" PREFIX "/e85data" BASE ${CMAKE_CURRENT_SOURCE_DIR}/.. FILES ${E85_PROFILE_FILES})
# plugin trial: the one typeface both apps use (see appfont.h), read as :/e85fonts/fonts/...
qt_add_resources(e85ui "e85-fonts" PREFIX "/e85fonts" FILES fonts/DejaVuSans.ttf fonts/DejaVuSans-Bold.ttf)
# The scene items that come with the build (models, grounds, edgings, props, fx): copied once into the data or library
# folder (E85Core::seedSceneFolders). Made by tools/blender/make_default_scenery.py and glb_to_car_mesh.py.
file(GLOB_RECURSE E85_SCENE_FILES ${CMAKE_CURRENT_SOURCE_DIR}/../defaults/*.bin ${CMAKE_CURRENT_SOURCE_DIR}/../defaults/*.json
                                  ${CMAKE_CURRENT_SOURCE_DIR}/../defaults/*.glb)
qt_add_resources(e85ui "e85-scene" PREFIX "/scene" BASE ${CMAKE_CURRENT_SOURCE_DIR}/../defaults FILES ${E85_SCENE_FILES})

# Android: the themes that come with the app are built into the APK (copied out on first run: E85Core, seedBuiltinThemes)
if(ANDROID)
    file(GLOB_RECURSE E85_BUILTIN_THEMES ${CMAKE_CURRENT_SOURCE_DIR}/../themes/*/*.json)
    qt_add_resources(e85ui "e85-themes" PREFIX "/themes-builtin" BASE ${CMAKE_CURRENT_SOURCE_DIR}/../themes FILES ${E85_BUILTIN_THEMES})
endif()

target_include_directories(e85ui PUBLIC ${CMAKE_CURRENT_SOURCE_DIR})
target_link_libraries(e85ui PUBLIC Qt6::Core Qt6::Gui Qt6::Qml Qt6::Quick Qt6::Network)

file(GLOB E85_ART RELATIVE ${CMAKE_CURRENT_SOURCE_DIR} art/*.png)

# qmlcachegen (Qt 6.4.2) segfaults on Gauge.qml. Skip the ahead-of-time cache for that one file; it is compiled when the app starts instead.
set_source_files_properties(Gauge.qml StyleGlyph.qml PROPERTIES QT_QML_SKIP_CACHEGEN TRUE)

set(E85_QML_3D "")
find_package(Qt6 6.4 QUIET OPTIONAL_COMPONENTS Quick3D)
if(TARGET Qt6::Quick3D)
    set(E85_QML_3D ZScene.qml)
    set_source_files_properties(ZScene.qml PROPERTIES QT_QML_SKIP_CACHEGEN TRUE)
endif()

qt_add_qml_module(e85ui
    URI E85
    VERSION 1.0
    RESOURCES ${E85_ART}
    QML_FILES Main.qml HeadUnitScreen.qml FitText.qml WidgetBase.qml WidgetHost.qml WidgetRegion.qml Gauge.qml
              TellTales.qml TelltaleArt.js RoofPanel.qml InfoText.qml PresetBar.qml PdcPanel.qml
              ActionButton.qml EditPanel.qml WidgetPicker.qml ThemePicker.qml SettingsPanel.qml ThemeEditor.qml TouchSlider.qml ClusterWindow.qml ZCar.qml
              MenuIcon.qml ShapeCard.qml EdgeShade.qml GlowFx.qml FaceFx.js GaugeLayers.js ZcSlots.js Tilt.js LampFit.js ZcBehaviour.js SunMoon.js CarPlayPanel.qml AppBox.qml HelperSetup.qml ObdSetup.qml AppsMenu.qml MiniScreen.qml SideMenu.qml OSK.qml StyleGlyph.qml Controls.qml ItemColours.qml
              VolumeBar.qml VolumeWidget.qml VolumeStrip.qml CameraView.qml GForce.qml Visualiser.qml VisDefaults.js LapTimer.qml GearIndicator.qml FaultCodes.qml
              ${E85_QML_3D}
)

# The solid Z4 needs Qt Quick 3D. Without it everything still builds and the wireframe is shown.
find_package(Qt6 6.4 QUIET OPTIONAL_COMPONENTS Quick3D)
if(TARGET Qt6::Quick3D)
    target_sources(e85ui PRIVATE carmesh.cpp carmesh.h)
    target_link_libraries(e85ui PUBLIC Qt6::Quick3D)
    target_compile_definitions(e85ui PRIVATE E85_QUICK3D)
    message(STATUS "Qt Quick 3D found: building the solid Z4")
else()
    message(WARNING "Qt Quick 3D not found: the Z4 widget shows the wireframe only")
endif()

if(TARGET Qt6::ShaderTools)
    qt_add_shaders(e85ui "e85-shaders" BATCHABLE PREFIX "/" FILES shaders/shapemask.frag)
    # PUBLIC: config.h checks this macro, so every app that includes it must see the same value
    target_compile_definitions(e85ui PUBLIC E85_SHADERS)
else()
    message(WARNING "Qt ShaderTools not found: edge fade falls back to the opaque cover")
endif()
