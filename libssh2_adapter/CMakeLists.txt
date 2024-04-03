cmake_minimum_required(VERSION 3.27)
project(libssh2_adapter LANGUAGES C)

add_library(libssh2_adapter SHARED libssh2_adapter.c libssh2_adapter.h)
#set(Libssh2_DIR D:/development/c/libssh2-1.11.0/build/src)
find_package(Libssh2 REQUIRED)
target_link_libraries(libssh2_adapter ws2_32)
target_link_libraries(libssh2_adapter Libssh2::libssh2_shared)

add_custom_command(
        TARGET libssh2_adapter
        DEPENDS Libssh2::libssh2_shared
        POST_BUILD
        COMMAND ${CMAKE_COMMAND}
        ARGS -E copy  $<TARGET_FILE:Libssh2::libssh2_shared> ${CMAKE_CURRENT_BINARY_DIR}
        VERBATIM
)


add_executable(sftp main.c)
target_link_libraries(sftp libssh2_adapter)