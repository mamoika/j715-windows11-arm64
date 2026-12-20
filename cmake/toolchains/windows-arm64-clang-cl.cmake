# SPDX-License-Identifier: MIT
# CMake toolchain for Windows ARM64 kernel drivers using clang-cl + lld-link.
# Works on Windows 11 ARM64, Windows x64 (cross), macOS (cross), and Linux (cross).

set(CMAKE_SYSTEM_NAME Windows)
set(CMAKE_SYSTEM_PROCESSOR ARM64)

if(NOT CMAKE_C_COMPILER)
    find_program(CLANG_CL_EXECUTABLE NAMES clang-cl
        HINTS
            "$ENV{LLVM_ROOT}/bin"
            "C:/Program Files/LLVM/bin"
            "/opt/homebrew/opt/llvm/bin"
            "/usr/local/opt/llvm/bin"
    )
    if(CLANG_CL_EXECUTABLE)
        set(CMAKE_C_COMPILER "${CLANG_CL_EXECUTABLE}" CACHE FILEPATH "clang-cl C compiler")
        set(CMAKE_CXX_COMPILER "${CLANG_CL_EXECUTABLE}" CACHE FILEPATH "clang-cl C++ compiler")
    else()
        set(CMAKE_C_COMPILER "clang-cl")
        set(CMAKE_CXX_COMPILER "clang-cl")
    endif()
endif()

if(NOT CMAKE_LINKER)
    find_program(LLD_LINK_EXECUTABLE NAMES lld-link
        HINTS
            "$ENV{LLVM_ROOT}/bin"
            "C:/Program Files/LLVM/bin"
            "/opt/homebrew/bin"
            "/opt/homebrew/opt/llvm/bin"
            "/opt/homebrew/opt/lld/bin"
    )
    if(LLD_LINK_EXECUTABLE)
        set(CMAKE_LINKER "${LLD_LINK_EXECUTABLE}" CACHE FILEPATH "lld-link linker")
    else()
        set(CMAKE_LINKER "lld-link")
    endif()
endif()

set(CMAKE_C_COMPILER_TARGET "aarch64-pc-windows-msvc")
set(CMAKE_CXX_COMPILER_TARGET "aarch64-pc-windows-msvc")

# Kernel drivers link against WDK .lib files with /nodefaultlib; skip CMake's
# user-mode executable try_compile check and manifest embedding.
set(CMAKE_TRY_COMPILE_TARGET_TYPE STATIC_LIBRARY)
set(CMAKE_C_STANDARD_LIBRARIES "" CACHE STRING "" FORCE)
set(CMAKE_CXX_STANDARD_LIBRARIES "" CACHE STRING "" FORCE)
set(CMAKE_C_LINK_EXECUTABLE "<CMAKE_LINKER> <LINK_FLAGS> <OBJECTS> /out:<TARGET> <LINK_LIBRARIES>")
set(CMAKE_CXX_LINK_EXECUTABLE "<CMAKE_LINKER> <LINK_FLAGS> <OBJECTS> /out:<TARGET> <LINK_LIBRARIES>")
