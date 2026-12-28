# fdc2ui: everything the head unit and the FDC2 Studio share.
# A static library that also holds the QML module "FDC2" (loaded as qrc:/FDC2/...).
qt_add_library(fdc2ui STATIC
    fdc2core.cpp fdc2core.h
    audiospectrum.cpp audiospectrum.h mediastate.cpp mediastate.h tripstate.cpp tripstate.h coveritem.cpp coveritem.h
    codewidget.cpp codewidget.h
    visualiseritem.cpp visualiseritem.h
    vehiclestate.cpp vehiclestate.h obdreader.cpp obdreader.h phonemotion.cpp phonemotion.h loadmeter.cpp loadmeter.h beat.h pauses.h drivesim.cpp drivesim.h
    cansource.cpp cansource.h ibussource.cpp ibussource.h
    config.cpp config.h thememanager.cpp thememanager.h
    layoutmanager.cpp layoutmanager.h buscommands.cpp buscommands.h audio.cpp audio.h
    projection.cpp projection.h applauncher.cpp applauncher.h
    fdc2zip.cpp fdc2zip.h screenprofiles.cpp screenprofiles.h themepackage.cpp themepackage.h
    themeimporter.cpp themeimporter.h screenfit.cpp screenfit.h startguard.cpp startguard.h appfont.h)

# Shipped screen profiles and car profiles (repo folders profiles/ and vehicles/), read as :/fdc2data/...
file(GLOB FDC2_PROFILE_FILES ${CMAKE_CURRENT_SOURCE_DIR}/../profiles/*.json ${CMAKE_CURRENT_SOURCE_DIR}/../vehicles/*.json)
qt_add_resources(fdc2ui "fdc2-data" PREFIX "/fdc2data" BASE ${CMAKE_CURRENT_SOURCE_DIR}/.. FILES ${FDC2_PROFILE_FILES})
# plugin trial: the one typeface both apps use (see appfont.h), read as :/fdc2fonts/fonts/...
qt_add_resources(fdc2ui "fdc2-fonts" PREFIX "/fdc2fonts" FILES fonts/DejaVuSans.ttf fonts/DejaVuSans-Bold.ttf
                     fonts/BodoniModa.ttf fonts/ChakraPetch.ttf fonts/Cinzel.ttf fonts/Michroma.ttf fonts/Saira.ttf)
# The scene items that come with the build (models, grounds, edgings, props, fx): copied once into the data or library
# folder (FDC2Core::seedSceneFolders). Made by tools/blender/make_default_scenery.py and glb_to_car_mesh.py.
file(GLOB_RECURSE FDC2_SCENE_FILES ${CMAKE_CURRENT_SOURCE_DIR}/../defaults/*.bin ${CMAKE_CURRENT_SOURCE_DIR}/../defaults/*.json
                                  ${CMAKE_CURRENT_SOURCE_DIR}/../defaults/*.glb)
qt_add_resources(fdc2ui "fdc2-scene" PREFIX "/scene" BASE ${CMAKE_CURRENT_SOURCE_DIR}/../defaults FILES ${FDC2_SCENE_FILES})

# a build made on GitHub says which source it was made from (About and licences)
if(DEFINED ENV{GITHUB_SHA})
    set_source_files_properties(config.cpp PROPERTIES COMPILE_DEFINITIONS "FDC2_COMMIT=\"$ENV{GITHUB_SHA}\"")
endif()
# the licences of what FDC2 is built with, shown by both apps (About and licences)
file(GLOB FDC2_LICENCES ${CMAKE_CURRENT_SOURCE_DIR}/../licences/*.txt ${CMAKE_CURRENT_SOURCE_DIR}/../licences/*.json)
qt_add_resources(fdc2ui "fdc2-licences" PREFIX "/licences" BASE ${CMAKE_CURRENT_SOURCE_DIR}/../licences FILES ${FDC2_LICENCES})

target_include_directories(fdc2ui PUBLIC ${CMAKE_CURRENT_SOURCE_DIR})
target_link_libraries(fdc2ui PUBLIC Qt6::Core Qt6::Gui Qt6::Qml Qt6::Quick Qt6::Network)
if(WIN32)
    target_link_libraries(fdc2ui PUBLIC winmm)      # the limit chime
endif()


# qmlcachegen in Qt 6.4.2 segfaults on Gauge.qml: there it is compiled when the app starts. Newer Qt (Windows, Android) gets it ready at build
# time, as byte code only (below), so it is the very same program on every Qt
if(Qt6_VERSION VERSION_LESS 6.5)
    set_source_files_properties(Gauge.qml PROPERTIES QT_QML_SKIP_CACHEGEN TRUE)
endif()

set(FDC2_QML_3D "")
find_package(Qt6 6.4 QUIET OPTIONAL_COMPONENTS Quick3D)
if(TARGET Qt6::Quick3D)
    set(FDC2_QML_3D ZScene.qml)
    if(Qt6_VERSION VERSION_LESS 6.5)
        set_source_files_properties(ZScene.qml PROPERTIES QT_QML_SKIP_CACHEGEN TRUE)
    endif()
endif()

qt_add_qml_module(fdc2ui
    URI FDC2
    VERSION 1.0
    QML_FILES Main.qml HeadUnitScreen.qml LaterPage.qml FitText.qml WidgetBase.qml WidgetHost.qml WidgetRegion.qml Gauge.qml
              TellTales.qml TelltaleArt.js RoofPanel.qml InfoText.qml PdcPanel.qml
              ActionButton.qml StepBar.qml TouchSlider.qml ClusterWindow.qml ZCar.qml
              MenuIcon.qml ShapeCard.qml EdgeShade.qml GlowFx.qml FaceFx.js GaugeStyles.js GaugeLayers.js ZcSlots.js Tilt.js Speeds.js LampFit.js ZcBehaviour.js SunMoon.js AppWindow.qml CustomWidget.qml AppBox.qml HelperSetup.qml FirstRun.qml ObdSetup.qml AppsMenu.qml SideMenu.qml MenuRow.qml Toaster.qml Controls.qml
              VolumeBar.qml VolumeWidget.qml VolumeStrip.qml CameraView.qml GForce.qml Visualiser.qml VisDefaults.js VolDefaults.js LevelView.qml LimitGlow.qml PathShape.js PathGauge.qml KeyButton.qml PlayerDefaults.js MusicWidget.qml KitWidget.qml KitPart.qml KitText.qml ClockWidget.qml TripWidget.qml GearWidget.qml LapWidget.qml FaultWidget.qml CameraWidget.qml PartKit.js LapTimer.qml GearIndicator.qml FaultCodes.qml
              Materials.js MaterialCard.qml Made.js MadeOf.qml MadeInk.qml GaugeNums.qml OnBeat.qml MenuLook.js MenuTab.qml CardLayers.js ClockFace.js Moves.js Mover.qml OwnScene.qml Scenes.js SceneView.qml Cogs.js CogWidget.qml Fonts.js LabelWidget.qml
              ${FDC2_QML_3D}
)

# The solid Z4 needs Qt Quick 3D. Without it everything still builds and the wireframe is shown.
find_package(Qt6 6.4 QUIET OPTIONAL_COMPONENTS Quick3D)
if(TARGET Qt6::Quick3D)
    target_sources(fdc2ui PRIVATE carmesh.cpp carmesh.h)
    target_link_libraries(fdc2ui PUBLIC Qt6::Quick3D)
    target_compile_definitions(fdc2ui PRIVATE FDC2_QUICK3D)
    message(STATUS "Qt Quick 3D found: building the solid Z4")
else()
    message(WARNING "Qt Quick 3D not found: the Z4 widget shows the wireframe only")
endif()

if(NOT Qt6_VERSION VERSION_LESS 6.5)
    set_target_properties(fdc2ui PROPERTIES QT_QMLCACHEGEN_ARGUMENTS "--only-bytecode")
endif()
if(TARGET Qt6::ShaderTools)
    qt_add_shaders(fdc2ui "fdc2-shaders" BATCHABLE PREFIX "/" FILES shaders/shapemask.frag shaders/edgefield.frag shaders/material.frag
                    shaders/scene_city.frag shaders/scene_tunnel.frag shaders/scene_road.frag shaders/scene_grid.frag shaders/scene_space.frag shaders/scene_warp.frag shaders/scene_aurora.frag)
    # PUBLIC: config.h checks this macro, so every app that includes it must see the same value
    target_compile_definitions(fdc2ui PUBLIC FDC2_SHADERS)
else()
    message(WARNING "Qt ShaderTools not found: edge fade falls back to the opaque cover")
endif()
