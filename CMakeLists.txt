cmake_minimum_required(VERSION 3.21)
project(e85 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(Qt6 6.4 REQUIRED COMPONENTS Core Gui Qml Quick)
find_package(Qt6 6.4 QUIET OPTIONAL_COMPONENTS ShaderTools)
find_package(Qt6 6.4 QUIET OPTIONAL_COMPONENTS Widgets)      # S3g: the Studio's "Add from your computer" file picker
qt_standard_project_setup()

# The Buildroot image builds the head unit only (-DE85_BUILD_STUDIO=OFF).
option(E85_BUILD_STUDIO "Build the Theme Studio desktop app" ON)

find_package(Qt6 6.4 QUIET OPTIONAL_COMPONENTS Quick3D)
add_subdirectory(e85ui)      # shared library: car services, gauges, widgets, themes (QML module "E85")
add_subdirectory(headunit)   # the in-car app
if(E85_BUILD_STUDIO)
    add_subdirectory(studio) # the theme design app
endif()
