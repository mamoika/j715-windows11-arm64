# SPDX-License-Identifier: MIT
# Reusable CMake macro for building standalone Windows ARM64 kernel drivers
# (.sys + .pdb + .inf) with either clang-cl/lld-link or MSVC cl/link.

include_guard(GLOBAL)

find_package(Python3 COMPONENTS Interpreter REQUIRED)

function(add_wdk_arm64_driver TARGET_NAME)
    cmake_parse_arguments(DRV
        "USE_KMDF;USE_ACX;USE_WDDM;USE_PEP;USE_GENERAL_REGS_ONLY;USE_STRICT_ALIGN;USE_INTEGRITYCHECK"
        "ENTRY;INF_IN;INF_OUT_NAME;MAJOR;MINOR"
        "SOURCES;INCLUDES;DEFINES;LIBS;EXTRA_CFLAGS"
        ${ARGN}
    )

    if(NOT DRV_ENTRY)
        if(DRV_USE_KMDF)
            set(DRV_ENTRY "FxDriverEntry")
        else()
            set(DRV_ENTRY "DriverEntry")
        endif()
    endif()

    if(NOT DEFINED DRV_MAJOR)
        set(DRV_MAJOR 0)
    endif()
    if(NOT DEFINED DRV_MINOR)
        set(DRV_MINOR 1)
    endif()

    add_executable(${TARGET_NAME} ${DRV_SOURCES})
    set_target_properties(${TARGET_NAME} PROPERTIES
        SUFFIX ".sys"
        RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/drivers/${TARGET_NAME}"
        PDB_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/drivers/${TARGET_NAME}"
    )

    set(_incs
        "${J715_WDK_SHIM_DIR}"
        "${J715_WDK_INC}/km/crt"
        "${J715_WDK_INC}/km"
        "${J715_WDK_INC}/shared"
        "${J715_SDK_INC}/shared"
        "${J715_SDK_INC}/ucrt"
        ${DRV_INCLUDES}
    )
    if(DRV_USE_KMDF)
        list(PREPEND _incs "${J715_WDF_INC}")
    endif()
    if(DRV_USE_ACX)
        list(PREPEND _incs "${J715_ACX_INC}")
    endif()
    target_include_directories(${TARGET_NAME} PRIVATE ${_incs})

    set(_defs
        _ARM64_
        ARM64
        _WIN64
        _KERNEL_MODE
        NTDDI_VERSION=0x0A000010
        _WIN32_WINNT=0x0A00
        ${DRV_DEFINES}
    )
    if(DRV_USE_KMDF)
        list(APPEND _defs KMDF_VERSION_MAJOR=1 KMDF_VERSION_MINOR=33)
    endif()
    if(DRV_USE_ACX)
        list(APPEND _defs ACX_VERSION_MAJOR=1 ACX_VERSION_MINOR=1)
    endif()
    target_compile_definitions(${TARGET_NAME} PRIVATE ${_defs})

    set(_cflags /nologo /W4 /kernel /GS- /guard:cf /Zl)
    if(CMAKE_C_COMPILER_ID MATCHES "Clang")
        list(APPEND _cflags
            --target=aarch64-pc-windows-msvc
            /clang:-Wno-unknown-pragmas
            /clang:-Wno-ignored-attributes
            /clang:-Wno-nonportable-include-path
            /clang:-Wno-ignored-pragma-intrinsic
            /clang:-Wno-pragma-pack
            /clang:-Wno-microsoft-enum-forward-reference
            /clang:-Wno-visibility
            /clang:-Wno-deprecated-declarations
            /clang:-Wno-microsoft-anon-tag
            /clang:-Wno-unused-but-set-variable
            /clang:-Wno-switch
            /clang:-Wno-extra-tokens
            /clang:-Wno-static-in-inline
            /clang:-Wno-unused-function
            /clang:-Wno-microsoft-include
        )
        if(DRV_USE_GENERAL_REGS_ONLY)
            list(APPEND _cflags /clang:-mgeneral-regs-only)
        endif()
        if(DRV_USE_STRICT_ALIGN)
            list(APPEND _cflags /clang:-mstrict-align)
        endif()
    endif()
    list(APPEND _cflags ${DRV_EXTRA_CFLAGS})
    target_compile_options(${TARGET_NAME} PRIVATE ${_cflags})

    set(_lflags
        /driver
        /machine:arm64
        /subsystem:native,10.0
        /osversion:10.0
        /stack:0x40000
        /guard:cf
        /nodefaultlib
        /tsaware:no
        /incremental:no
        /manifest:no
        /merge:memcmp_=.text
        /merge:memcpy_=.text
        /merge:memmove_=.text
        /merge:memset_=.text
        /section:.text,ERP
        /section:.rdata,RP
        /section:.data,RWP
        /section:.pdata,RP
        /entry:${DRV_ENTRY}
        /debug:full
        "/pdb:${CMAKE_BINARY_DIR}/drivers/${TARGET_NAME}/${TARGET_NAME}.pdb"
    )
    if(DRV_USE_INTEGRITYCHECK)
        list(APPEND _lflags /integritycheck)
    endif()
    target_link_options(${TARGET_NAME} PRIVATE ${_lflags})

    set(_libs
        "${J715_WDK_LIB_KM}/ntoskrnl.lib"
        "${J715_WDK_LIB_KM}/hal.lib"
        "${J715_WDK_LIB_KM}/libcntpr.lib"
        "${J715_WDK_LIB_KM}/bufferoverflowfastfailk.lib"
    )
    if(DRV_USE_KMDF)
        list(PREPEND _libs
            "${J715_WDF_LIB}/wdfdriverentry.lib"
            "${J715_WDF_LIB}/wdfldr.lib"
        )
    endif()
    if(DRV_USE_ACX)
        list(PREPEND _libs
            "${J715_ACX_LIB}/acxstub.lib"
            "${J715_WDK_LIB_KM}/ksguid.lib"
        )
    endif()
    if(DRV_USE_WDDM)
        list(PREPEND _libs "${J715_WDK_LIB_KM}/displib.lib")
    endif()
    foreach(_l IN LISTS DRV_LIBS)
        if(IS_ABSOLUTE "${_l}")
            list(APPEND _libs "${_l}")
        else()
            list(APPEND _libs "${J715_WDK_LIB_KM}/${_l}")
        endif()
    endforeach()
    target_link_libraries(${TARGET_NAME} PRIVATE ${_libs})

    if(DRV_INF_IN)
        if(NOT DRV_INF_OUT_NAME)
            set(DRV_INF_OUT_NAME "${TARGET_NAME}.inf")
        endif()
        set(_inf_out "${CMAKE_BINARY_DIR}/drivers/${TARGET_NAME}/${DRV_INF_OUT_NAME}")
        add_custom_command(TARGET ${TARGET_NAME} POST_BUILD
            COMMAND "${Python3_EXECUTABLE}" "${CMAKE_SOURCE_DIR}/tools/generate_inf.py"
                --input "${DRV_INF_IN}"
                --output "${_inf_out}"
                --arch arm64
                --major ${DRV_MAJOR}
                --minor ${DRV_MINOR}
            COMMENT "Generating ${DRV_INF_OUT_NAME}"
            VERBATIM
        )
    endif()
endfunction()
