################################################################################
# fdc2-headunit - BMW E85 Z4 head unit (Qt6 QML app), built from local source
################################################################################
FDC2_HEADUNIT_VERSION = 1.0
FDC2_HEADUNIT_SITE = $(BR2_EXTERNAL_FDC2OS_PATH)/..
FDC2_HEADUNIT_SITE_METHOD = local
FDC2_HEADUNIT_DEPENDENCIES = qt6base qt6declarative qt6svg

# the repo root builds the shared library and the head unit; the FDC2 Studio is left out of the image
FDC2_HEADUNIT_CONF_OPTS = -DFDC2_BUILD_STUDIO=OFF

$(eval $(cmake-package))
