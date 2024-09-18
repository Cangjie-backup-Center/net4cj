cmake_minimum_required(VERSION 3.19)

set(SSH2ADPT "ssh2adpt")

project(${SSH2ADPT} LANGUAGES C)

find_package(Libssh2 REQUIRED)

add_library(${SSH2ADPT} SHARED ssh2adpt.c ssh2adpt.h)
target_link_libraries(${SSH2ADPT} Libssh2::libssh2_shared)

if(WIN32)
        target_link_libraries(${SSH2ADPT} ws2_32)
        add_custom_command(
                TARGET ${SSH2ADPT}
                DEPENDS Libssh2::libssh2_shared
                POST_BUILD
                COMMAND ${CMAKE_COMMAND}
                ARGS -E copy $<TARGET_FILE:Libssh2::libssh2_shared> ${CMAKE_CURRENT_BINARY_DIR}
                VERBATIM
        )
endif()
