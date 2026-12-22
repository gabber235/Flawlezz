cmake_minimum_required(VERSION 3.13)
project(runner LANGUAGES CXX)

# Define the application target. To change its name, change BINARY_NAME in the
# top-level CMakeLists.txt, not the value here, or `flutter run` will no longer
# work.
#
# Any new source files that you add to the application should be added here.
add_executable(${BINARY_NAME}
  "main.cc"
  "my_application.cc"
  "${FLUTTER_MANAGED_DIR}/generated_plugin_registrant.cc"
)

# Apply the standard set of build settings. This can be removed for applications
# that need different build settings.
apply_standard_settings(${BINARY_NAME})

# Add preprocessor definitions for the application ID.
add_definitions(-DAPPLICATION_ID="${APPLICATION_ID}")

# Nix keeps GTK's file chooser settings outside the default GLib search path.
# Use the same GTK installation as the linker, including in the preview archive.
if(GTK_PREFIX MATCHES "^/nix/store/")
  file(GLOB gtk_schemas "${GTK_PREFIX}/share/gsettings-schemas/*/glib-2.0/schemas/gschemas.compiled")
  list(LENGTH gtk_schemas schema_count)
  if(NOT schema_count EQUAL 1)
    message(FATAL_ERROR "Cannot locate GTK file chooser schemas in ${GTK_PREFIX}")
  endif()
  get_filename_component(schema_dir "${gtk_schemas}" DIRECTORY)
  target_compile_definitions(${BINARY_NAME} PRIVATE GTK_SCHEMA_DIR="${schema_dir}")
endif()

# Workaround: libflutter_linux_gtk.so exports its own _Unwind_* functions. Loaded before libgcc_s
# they mix with libgcc's, no catch in a plugin runs, and an exception (secure storage without a
# keyring) aborts the app. Naming libgcc_s first makes everything use its unwinder. Remove once
# Flutter's library no longer exports _Unwind_* (nm -D libflutter_linux_gtk.so).
target_link_options(${BINARY_NAME} PRIVATE
  "LINKER:--push-state,--no-as-needed,-lgcc_s,--pop-state")

# Add dependency libraries. Add any application-specific dependencies here.
target_link_libraries(${BINARY_NAME} PRIVATE flutter)
target_link_libraries(${BINARY_NAME} PRIVATE PkgConfig::GTK)

target_include_directories(${BINARY_NAME} PRIVATE "${CMAKE_SOURCE_DIR}")
