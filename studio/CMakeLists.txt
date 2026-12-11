qt_add_executable(e85-studio main.cpp)
qt_add_qml_module(e85-studio
    URI E85Studio
    VERSION 1.0
    QML_FILES StudioMain.qml
)
target_link_libraries(e85-studio PRIVATE e85ui e85uiplugin)
