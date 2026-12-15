cmake_minimum_required(VERSION 3.21)
project(xstans-qt6-scale LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

find_package(Qt6 REQUIRED COMPONENTS Core Gui GuiPrivate)
find_package(PkgConfig REQUIRED)
pkg_check_modules(XCB REQUIRED IMPORTED_TARGET xcb)

qt_add_plugin(xstansscale
    SHARED
    CLASS_NAME XstansScalePlugin
    PLUGIN_TYPE generic
    xstans_qt6_scale.cpp
)

target_link_libraries(xstansscale PRIVATE
    Qt6::Core
    Qt6::Gui
    Qt6::GuiPrivate
    PkgConfig::XCB
)

install(TARGETS xstansscale
    LIBRARY DESTINATION "lib/qt-6/plugins/generic"
)
