qt_add_executable(e85-headunit main.cpp)
# e85uiplugin carries the QML module; e85ui the C++ services
target_link_libraries(e85-headunit PRIVATE e85ui e85uiplugin)
install(TARGETS e85-headunit RUNTIME DESTINATION bin LIBRARY DESTINATION lib)

# Android: qt_add_executable makes a shared library; the APK is built from the files in android/ (the manifest)
if(ANDROID)
    set_target_properties(e85-headunit PROPERTIES
        QT_ANDROID_PACKAGE_SOURCE_DIR ${CMAKE_CURRENT_SOURCE_DIR}/../android
        QT_ANDROID_PACKAGE_NAME com.fdc2.cluster
        QT_ANDROID_MIN_SDK_VERSION 28      # Android 9: the oldest Qt 6.12 supports (covers Android 13 head units)
        QT_ANDROID_TARGET_SDK_VERSION 36   # Android 16: no "built for an older version of Android" warning
        # Libraries packed compressed and unpacked on install, so every device loads them from one place. Without this,
        # devices that unpack them anyway (BlueStacks) loaded the app twice and crashed ("multiple registrations for E85").
        QT_ANDROID_LEGACY_PACKAGING TRUE
        QT_ANDROID_VERSION_NAME "0.1"
        QT_ANDROID_VERSION_CODE 1
        QT_QML_ROOT_PATH ${CMAKE_CURRENT_SOURCE_DIR}/../e85ui)
endif()
