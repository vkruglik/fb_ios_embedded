# Static libc++ and libc++abi of LLVM 13.0.1 for iOS.
#
# Derived from vcpkg-custom/registry/ports/libcxx/13.0.1_0 of
# FirebirdSQL/firebird, which builds the same library for macOS: the same
# sources and the same CMake options, with the iOS SDK instead of the macOS one.
#
# Why Firebird needs its own copy: it replaces the global operator new/delete
# with its memory pools. The functions of the system libc++.dylib allocate with
# the system malloc, and Firebird then frees that memory as a pool block. With
# the library linked in statically, both sides use the same operators.

vcpkg_from_github(
    OUT_SOURCE_PATH SOURCE_PATH
    REPO llvm/llvm-project
    REF 75e33f71c2dae584b13a7d1186ae0a038ba98838
    HEAD_REF llvmorg-13.0.1
    SHA512 8bd80efe88160f615a9dc6fbcdab693d1459ca483410cf990f25169079e46726429f24ad042d287bfcfef8fd54a8a7264a67a710edaa24ebbf1e815a62b1f812
)

# From iOS 13 on, atomic.cpp would call __ulock_wait/__ulock_wake. They are
# private, and the App Store rejects an app that refers to them. Without them
# std::atomic::wait, which Firebird does not use, polls with a backoff. The
# macOS library has no such calls either: it is built for macOS 10.9.
vcpkg_replace_string("${SOURCE_PATH}/libcxx/src/atomic.cpp"
    "defined(_LIBCPP_USE_ULOCK)"
    "0 /* no private API in App Store apps */")

# merge_archives.py needs distutils only to find a program in PATH; Python 3.12
# and later do not have that module.
vcpkg_replace_string("${SOURCE_PATH}/libcxx/utils/merge_archives.py"
    "import distutils.spawn" "")
vcpkg_replace_string("${SOURCE_PATH}/libcxx/utils/merge_archives.py"
    "distutils.spawn.find_executable" "shutil.which")

if(VCPKG_OSX_SYSROOT STREQUAL "iphonesimulator")
    set(IOS_MIN_FLAG "-mios-simulator-version-min=${VCPKG_OSX_DEPLOYMENT_TARGET}")
elseif(VCPKG_OSX_SYSROOT STREQUAL "iphoneos")
    set(IOS_MIN_FLAG "-mios-version-min=${VCPKG_OSX_DEPLOYMENT_TARGET}")
else()
    message(FATAL_ERROR "This port is for the iOS triplets of this kit only")
endif()

# One static release library: there is no debug variant to compare it with.
set(VCPKG_BUILD_TYPE release)
set(VCPKG_POLICY_MISMATCHED_NUMBER_OF_BINARIES enabled)

set(BUILD_DIR "${CURRENT_BUILDTREES_DIR}/${TARGET_TRIPLET}-rel")
set(INSTALL_PREFIX "${CURRENT_PACKAGES_DIR}")
file(REMOVE_RECURSE "${BUILD_DIR}")
configure_file("${CMAKE_CURRENT_LIST_DIR}/build.sh.in" "${BUILD_DIR}/build.sh" @ONLY)

vcpkg_execute_required_process(
    COMMAND /bin/bash ./build.sh
    WORKING_DIRECTORY "${BUILD_DIR}"
    LOGNAME "build-${TARGET_TRIPLET}-rel"
)

file(INSTALL "${SOURCE_PATH}/libcxx/LICENSE.TXT"
    DESTINATION "${CURRENT_PACKAGES_DIR}/share/${PORT}" RENAME copyright)
