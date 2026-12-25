cmake_minimum_required(VERSION 3.21)
project(fdc2 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
if(WIN32)
    enable_language(RC)          # the Studio's program icon and version details (studio/windows)
    add_compile_definitions(_USE_MATH_DEFINES NOMINMAX)
    if(MSVC)
        add_compile_options(/utf-8)
    endif()
endif()

find_package(Qt6 6.4 REQUIRED COMPONENTS Core Gui Qml Quick Network)
find_package(Qt6 6.4 QUIET OPTIONAL_COMPONENTS ShaderTools)
find_package(Qt6 6.4 QUIET OPTIONAL_COMPONENTS Widgets)      # S3g: the Studio's "Add from your computer" file picker
qt_standard_project_setup()

# The Buildroot image builds the head unit only (-DFDC2_BUILD_STUDIO=OFF).
option(FDC2_BUILD_STUDIO "Build the FDC2 Studio desktop app" ON)
if(ANDROID)                                  # the Android app is the head unit's screen: no Studio
    set(FDC2_BUILD_STUDIO OFF CACHE BOOL "" FORCE)
endif()

find_package(Qt6 6.4 QUIET OPTIONAL_COMPONENTS Quick3D)
# The head unit is the in-car app (Linux, Android). On Windows only the Studio is built (see studio/readmes/start_up.txt).
if(WIN32)
    set(_fdc2_headunit_default OFF)
else()
    set(_fdc2_headunit_default ON)
endif()
option(FDC2_BUILD_HEADUNIT "Build the in-car head unit app" ${_fdc2_headunit_default})

add_subdirectory(fdc2ui)      # shared library: car services, gauges, widgets, themes (QML module "FDC2")
if(FDC2_BUILD_HEADUNIT)
    add_subdirectory(headunit)   # the in-car app
endif()
if(FDC2_BUILD_STUDIO)
    add_subdirectory(studio) # the theme design app
endif()
