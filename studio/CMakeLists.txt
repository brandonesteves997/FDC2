qt_add_executable(e85-studio main.cpp studiobackend.cpp studiobackend.h)
# qmlcachegen in Qt 6.4.2 has crashed on large files here (see e85ui); the Studio window is compiled at start-up instead
set_source_files_properties(StudioMain.qml PROPERTIES QT_QML_SKIP_CACHEGEN TRUE)
qt_add_qml_module(e85-studio
    URI E85Studio
    VERSION 1.0
    QML_FILES StudioMain.qml
)
target_link_libraries(e85-studio PRIVATE e85ui e85uiplugin)
