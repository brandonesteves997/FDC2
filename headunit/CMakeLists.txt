qt_add_executable(fdc2-headunit main.cpp)
# fdc2uiplugin carries the QML module; fdc2ui the C++ services
target_link_libraries(fdc2-headunit PRIVATE fdc2ui fdc2uiplugin)
install(TARGETS fdc2-headunit RUNTIME DESTINATION bin LIBRARY DESTINATION lib)

# Android: qt_add_executable makes a shared library; the APK is built from the files in android/ (the manifest)
if(ANDROID)
    set_target_properties(fdc2-headunit PROPERTIES
        QT_ANDROID_PACKAGE_SOURCE_DIR ${CMAKE_CURRENT_SOURCE_DIR}/../android
        QT_ANDROID_PACKAGE_NAME com.fdc2.cluster
        QT_ANDROID_MIN_SDK_VERSION 28      # Android 9: the oldest Qt 6.12 supports (covers Android 13 head units)
        QT_ANDROID_TARGET_SDK_VERSION 36   # Android 16: no "built for an older version of Android" warning
        # Libraries packed compressed and unpacked on install, so every device loads them from one place. Without this,
        # devices that unpack them anyway (BlueStacks) loaded the app twice and crashed ("multiple registrations for FDC2").
        QT_ANDROID_LEGACY_PACKAGING TRUE
        QT_ANDROID_VERSION_NAME "0.1"
        QT_ANDROID_VERSION_CODE 1
        QT_QML_ROOT_PATH ${CMAKE_CURRENT_SOURCE_DIR}/../fdc2ui)
endif()
