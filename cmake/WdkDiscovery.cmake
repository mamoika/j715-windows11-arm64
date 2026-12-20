# SPDX-License-Identifier: MIT
# Auto-discovers Windows SDK & WDK (ARM64) on Windows 11 ARM64, Windows x64,
# and macOS/Linux cross-compilation hosts.

include_guard(GLOBAL)

set(WDK_VERSION "10.0.26100.0" CACHE STRING "Windows SDK / WDK version (e.g. 10.0.26100.0)")
set(WDK_ROOT "" CACHE PATH "Path to Windows Kits\\10 (or extracted WDK root)")
set(SDK_ROOT "" CACHE PATH "Path to Windows SDK root (defaults to WDK_ROOT on Windows)")
set(KMDF_VERSION "1.33" CACHE STRING "KMDF version (e.g. 1.33)")
set(ACX_VERSION "1.1" CACHE STRING "ACX class extension version (e.g. 1.1)")
set(WIFICX_VERSION "1.2" CACHE STRING "WiFiCx version (e.g. 1.2)")
set(NETADAPTERCX_VERSION "2.5" CACHE STRING "NetAdapterCx version (e.g. 2.5)")

function(j715_discover_wdk)
    set(_wdk "${WDK_ROOT}")
    if(NOT _wdk AND DEFINED ENV{WDK_ROOT} AND NOT "$ENV{WDK_ROOT}" STREQUAL "")
        set(_wdk "$ENV{WDK_ROOT}")
    endif()
    if(NOT _wdk AND DEFINED ENV{WindowsSdkDir} AND NOT "$ENV{WindowsSdkDir}" STREQUAL "")
        set(_wdk "$ENV{WindowsSdkDir}")
    endif()
    if(NOT _wdk AND EXISTS "C:/Program Files (x86)/Windows Kits/10")
        set(_wdk "C:/Program Files (x86)/Windows Kits/10")
    endif()

    set(_sdk "${SDK_ROOT}")
    if(NOT _sdk AND DEFINED ENV{SDK_ROOT} AND NOT "$ENV{SDK_ROOT}" STREQUAL "")
        set(_sdk "$ENV{SDK_ROOT}")
    endif()
    if(NOT _sdk)
        set(_sdk "${_wdk}")
    endif()

    if(NOT _wdk OR NOT EXISTS "${_wdk}/Include")
        message(FATAL_ERROR
            "Windows WDK not found. Install Windows 11 SDK + WDK (${WDK_VERSION}) "
            "or pass -DWDK_ROOT=<path> [-DSDK_ROOT=<path>]. "
            "On Windows, run scripts/windows/Setup-Toolchain.ps1.")
    endif()

    # Auto-detect latest installed 10.0.* if requested version is missing
    set(_ver "${WDK_VERSION}")
    if(NOT EXISTS "${_wdk}/Include/${_ver}/km/wdm.h")
        file(GLOB _cand LIST_DIRECTORIES true "${_wdk}/Include/10.0.*")
        list(SORT _cand ORDER DESCENDING)
        foreach(_c IN LISTS _cand)
            if(EXISTS "${_c}/km/wdm.h")
                get_filename_component(_ver "${_c}" NAME)
                break()
            endif()
        endforeach()
    endif()

    if(NOT EXISTS "${_wdk}/Include/${_ver}/km/wdm.h")
        message(FATAL_ERROR "km/wdm.h not found under ${_wdk}/Include/${_ver}. Ensure WDK kernel headers are installed.")
    endif()

    set(J715_WDK_ROOT "${_wdk}" PARENT_SCOPE)
    set(J715_SDK_ROOT "${_sdk}" PARENT_SCOPE)
    set(J715_WDK_VER "${_ver}" PARENT_SCOPE)
    set(J715_WDK_INC "${_wdk}/Include/${_ver}" PARENT_SCOPE)
    set(J715_SDK_INC "${_sdk}/Include/${_ver}" PARENT_SCOPE)
    set(J715_WDK_LIB_KM "${_wdk}/Lib/${_ver}/km/arm64" PARENT_SCOPE)
    if(NOT EXISTS "${_wdk}/Lib/${_ver}/km/arm64" AND EXISTS "${_wdk}/Lib/${_ver}/km/ARM64")
        set(J715_WDK_LIB_KM "${_wdk}/Lib/${_ver}/km/ARM64" PARENT_SCOPE)
    endif()
    set(J715_WDF_INC "${_wdk}/Include/wdf/kmdf/${KMDF_VERSION}" PARENT_SCOPE)
    set(J715_WDF_LIB "${_wdk}/Lib/wdf/kmdf/arm64/${KMDF_VERSION}" PARENT_SCOPE)
    if(NOT EXISTS "${_wdk}/Lib/wdf/kmdf/arm64/${KMDF_VERSION}" AND EXISTS "${_wdk}/Lib/wdf/kmdf/ARM64/${KMDF_VERSION}")
        set(J715_WDF_LIB "${_wdk}/Lib/wdf/kmdf/ARM64/${KMDF_VERSION}" PARENT_SCOPE)
    endif()
    set(J715_ACX_INC "${_wdk}/Include/${_ver}/km/acx/km/${ACX_VERSION}" PARENT_SCOPE)
    set(J715_ACX_LIB "${_wdk}/Lib/${_ver}/km/ARM64/acx/km/${ACX_VERSION}" PARENT_SCOPE)
    if(NOT EXISTS "${_wdk}/Lib/${_ver}/km/ARM64/acx/km/${ACX_VERSION}" AND EXISTS "${_wdk}/Lib/${_ver}/km/arm64/acx/km/${ACX_VERSION}")
        set(J715_ACX_LIB "${_wdk}/Lib/${_ver}/km/arm64/acx/km/${ACX_VERSION}" PARENT_SCOPE)
    endif()

    # Generate clang-cl wdm.h shim (&##_variable -> &_variable)
    set(_shim_dir "${CMAKE_BINARY_DIR}/wdk-clang-shim")
    file(MAKE_DIRECTORY "${_shim_dir}")
    file(READ "${_wdk}/Include/${_ver}/km/wdm.h" _wdm_content)
    string(REPLACE "&##_variable" "&_variable" _wdm_patched "${_wdm_content}")
    file(WRITE "${_shim_dir}/wdm.h" "${_wdm_patched}")
    set(J715_WDK_SHIM_DIR "${_shim_dir}" PARENT_SCOPE)

    message(STATUS "WDK Root: ${_wdk} (version ${_ver})")
    message(STATUS "SDK Root: ${_sdk}")
endfunction()
