#define _GNU_SOURCE
#include <assert.h>
#include <dlfcn.h>
#include <lean/lean.h>
#include <stdlib.h>
#include <string.h>

// Model two filesystem enumeration orders for the same two source files.
lean_obj_res lean_io_read_dir(b_lean_obj_arg dir) {
    lean_obj_res (*read_dir)(b_lean_obj_arg) = dlsym(RTLD_NEXT, "lean_io_read_dir");
    const char *target = getenv("REPRO_MODULE_DIR");
    lean_obj_res result = read_dir(dir);
    if (!target || strcmp(target, lean_string_cstr(dir)) || lean_io_result_is_error(result))
        return result;

    lean_obj_res entries = lean_io_result_take_value(result);
    assert(lean_array_size(entries) == 2);
    const char *first = getenv("REPRO_FIRST_ENTRY");
    const char *actual = lean_string_cstr(lean_ctor_get(lean_array_get_core(entries, 0), 1));
    if (strcmp(first, actual) != 0)
        entries = lean_array_uswap(entries, 0, 1);
    return lean_io_result_mk_ok(entries);
}
