cmake_minimum_required(VERSION 3.21)
project(seeker VERSION 0.4.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)
if(NOT CMAKE_BUILD_TYPE)
  set(CMAKE_BUILD_TYPE Release)
endif()

find_package(Qt6 REQUIRED COMPONENTS Core Gui Network Qml Quick QuickControls2 DBus Multimedia ShaderTools Svg)
find_package(PkgConfig REQUIRED)
pkg_check_modules(SEEKER_DEPS REQUIRED IMPORTED_TARGET libzip poppler-qt6 md4c-html)

# Everything but main.cpp, shared by the app and the tests, so each source
# compiles once and a new file in src/ needs no line here.
file(GLOB seeker_sources CONFIGURE_DEPENDS src/*.cpp src/*.h)
list(REMOVE_ITEM seeker_sources ${CMAKE_SOURCE_DIR}/src/main.cpp)
add_library(seeker_core STATIC ${seeker_sources})
target_include_directories(seeker_core PUBLIC src)
target_link_libraries(seeker_core PUBLIC
  Qt6::Core Qt6::Gui Qt6::Network Qt6::Qml Qt6::Quick Qt6::QuickControls2
  Qt6::DBus Qt6::Multimedia Qt6::Svg PkgConfig::SEEKER_DEPS)
# One version for the window title, the User-Agent, and the package.
target_compile_definitions(seeker_core PUBLIC SEEKER_VERSION="${PROJECT_VERSION}")
target_compile_options(seeker_core PUBLIC -Wall -Wextra)

file(GLOB seeker_shader_files CONFIGURE_DEPENDS src/shaders/*.frag)

add_executable(seeker src/main.cpp src/resources.qrc)
target_link_libraries(seeker PRIVATE seeker_core)

# The tests load the real Main.qml, so they carry the resources too. They need
# Qt6 Test, which a release package otherwise does not have to ship.
include(CTest)
if(BUILD_TESTING)
  find_package(Qt6 REQUIRED COMPONENTS Test)

  add_executable(seeker_tests tests/seeker_tests.cpp src/resources.qrc)
  target_link_libraries(seeker_tests PRIVATE seeker_core Qt6::Test)
  add_test(NAME seeker_tests COMMAND seeker_tests)
  set_tests_properties(seeker_tests PROPERTIES ENVIRONMENT QT_QPA_PLATFORM=offscreen)

  if(seeker_shader_files)
    qt6_add_shaders(seeker_tests "seeker_tests_shaders"
      PREFIX "/shaders"
      BASE "src/shaders"
      FILES ${seeker_shader_files}
    )
  endif()

  # Register any additional test binaries placed in tests/*_tests.cpp.
  file(GLOB extra_test_files CONFIGURE_DEPENDS tests/*_tests.cpp)
  list(REMOVE_ITEM extra_test_files ${CMAKE_SOURCE_DIR}/tests/seeker_tests.cpp)
  foreach(test_file ${extra_test_files})
    get_filename_component(test_name ${test_file} NAME_WE)
    add_executable(${test_name} ${test_file} src/resources.qrc)
    target_link_libraries(${test_name} PRIVATE seeker_core Qt6::Test)
    if(seeker_shader_files)
      qt6_add_shaders(${test_name} "${test_name}_shaders"
        PREFIX "/shaders"
        BASE "src/shaders"
        FILES ${seeker_shader_files}
      )
    endif()
    add_test(NAME ${test_name} COMMAND ${test_name})
    set_tests_properties(${test_name} PROPERTIES ENVIRONMENT QT_QPA_PLATFORM=offscreen)
  endforeach()
endif()

if(seeker_shader_files)
  qt6_add_shaders(seeker "seeker_shaders"
    PREFIX "/shaders"
    BASE "src/shaders"
    FILES ${seeker_shader_files}
  )
endif()

# `cmake --install build --prefix ~/.local` puts the app in the launcher
# before it is packaged; a package installs the same files under /usr.
include(GNUInstallDirs)
install(TARGETS seeker RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR})
install(FILES share/seeker.desktop DESTINATION ${CMAKE_INSTALL_DATADIR}/applications)
install(FILES share/seeker.svg DESTINATION ${CMAKE_INSTALL_DATADIR}/icons/hicolor/scalable/apps)
install(FILES LICENSE DESTINATION ${CMAKE_INSTALL_DATADIR}/licenses/seeker)
