qt_add_executable(e85-headunit main.cpp)
# e85uiplugin carries the QML module; e85ui the C++ services
target_link_libraries(e85-headunit PRIVATE e85ui e85uiplugin)
install(TARGETS e85-headunit RUNTIME DESTINATION bin)
