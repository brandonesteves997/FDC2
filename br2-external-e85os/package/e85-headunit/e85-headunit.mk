################################################################################
# e85-headunit - BMW E85 Z4 head unit (Qt6 QML app), built from local source
################################################################################
E85_HEADUNIT_VERSION = 1.0
E85_HEADUNIT_SITE = $(BR2_EXTERNAL_E85OS_PATH)/..
E85_HEADUNIT_SITE_METHOD = local
E85_HEADUNIT_DEPENDENCIES = qt6base qt6declarative qt6svg

# the repo root builds the shared library and the head unit; the Theme Studio is left out of the image
E85_HEADUNIT_CONF_OPTS = -DE85_BUILD_STUDIO=OFF

$(eval $(cmake-package))
