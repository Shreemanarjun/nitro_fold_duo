cmake_minimum_required(VERSION 3.10)
project(nitro_fold_duo_library VERSION 0.0.2 LANGUAGES C CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

# ── Optimization guard ───────────────────────────────────────────────────────
# The Android Gradle Plugin passes the VARIANT name (e.g. "profile") as
# CMAKE_BUILD_TYPE. CMake only defines per-config flags for
# Debug/Release/RelWithDebInfo/MinSizeRel — an unknown config has EMPTY flag
# sets, so every native source silently compiles at -O0. Flutter's release
# variant maps to RELEASE and is unaffected, but profile builds shipped
# unoptimized native code. Give any non-standard config Release-grade flags.
string(TOUPPER "${CMAKE_BUILD_TYPE}" _NITRO_CFG)
if(NOT "${_NITRO_CFG}" MATCHES "^(DEBUG|RELEASE|RELWITHDEBINFO|MINSIZEREL|)$")
  set(CMAKE_C_FLAGS_${_NITRO_CFG} "-O2 -DNDEBUG")
  set(CMAKE_CXX_FLAGS_${_NITRO_CFG} "-O2 -DNDEBUG")
endif()

set(NITRO_NATIVE "${CMAKE_CURRENT_SOURCE_DIR}/native")
# NITRO_LINK_SPEC_CHECKSUM 6b986b7efbb5de28
set(GENERATED_CPP "${CMAKE_CURRENT_SOURCE_DIR}/../lib/src/generated/cpp")

# ── Android: keep the static libc++ private ──────────────────────────────────
# The NDK links libc++ statically into each library below and by default
# re-exports every libc++ symbol from it, which also stops the linker dropping
# the unused ones (about 150 KB per ABI). The included file hides them, but
# only in a project whose libraries share their libc++ with no other library.
# Comment the include out to keep them exported.
include("${CMAKE_CURRENT_SOURCE_DIR}/native/nitro_libcxx.cmake" OPTIONAL)

add_library(nitro_fold_duo SHARED
  "nitro_fold_duo.cpp"
  "${CMAKE_CURRENT_SOURCE_DIR}/../lib/src/generated/cpp/nitro_fold_duo.bridge.g.cpp"
  "dart_api_dl.c"
)

if(NOT ANDROID)
  if(DEFINED NITRO_IMPL_SRC_nitro_fold_duo)
    target_sources(nitro_fold_duo PRIVATE "${NITRO_IMPL_SRC_nitro_fold_duo}")
  else()
    target_sources(nitro_fold_duo PRIVATE "HybridNitroFoldDuo.cpp")
  endif()
endif()
target_include_directories(nitro_fold_duo PRIVATE
  "${CMAKE_CURRENT_SOURCE_DIR}"
  "${GENERATED_CPP}"
  "${NITRO_NATIVE}"
)

target_compile_definitions(nitro_fold_duo PUBLIC DART_SHARED_LIB)

if(ANDROID)
  target_link_libraries(nitro_fold_duo PRIVATE android log)
  target_link_options(nitro_fold_duo PRIVATE "-Wl,-z,max-page-size=16384")
endif()
