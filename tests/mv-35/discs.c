
#include <json-model.h>
#define JSON_MODEL_VERSION "2"

static bool _jm_obj_0(const json_t *val, jm_path_t *path, jm_report_t *rep);
static bool _jm_obj_1(const json_t *val, jm_path_t *path, jm_report_t *rep);
static bool _jm_obj_2(const json_t *val, jm_path_t *path, jm_report_t *rep);
static bool _jm_obj_3(const json_t *val, jm_path_t *path, jm_report_t *rep);
static bool _jm_obj_4(const json_t *val, jm_path_t *path, jm_report_t *rep);
static bool _jm_obj_5(const json_t *val, jm_path_t *path, jm_report_t *rep);
static bool _jm_obj_6(const json_t *val, jm_path_t *path, jm_report_t *rep);
static bool _jm_obj_7(const json_t *val, jm_path_t *path, jm_report_t *rep);
static jm_constmap_t _jm_map_0_tab[8];
static bool json_model_1(const json_t *val, jm_path_t *path, jm_report_t *rep);
jm_propmap_t check_model_map_tab[1];
const size_t check_model_map_size = 1;

static INLINE bool _jm_obj_0(const json_t *val, jm_path_t *path, jm_report_t *rep)
{
    if (unlikely(! json_is_object(val)))
        return false;
    bool res;
    int64_t must_count = 0;
    const char *prop;
    json_t *pval;
    json_object_foreach((json_t *) val, prop, pval)
    {
        if (jm_str_eq_2(prop, 0x00000064))
        {
            must_count += 1;
            res = json_is_string(pval) && jm_str_eq_2(jm_json_string_value(pval), 0x0000006e);
            if (unlikely(! res))
                return false;
            continue;
        }
        else if (likely(jm_str_eq_2(prop, 0x00000076)))
        {
            must_count += 1;
            res = json_is_null(pval);
            if (unlikely(! res))
                return false;
            continue;
        }
        return false;
    }
    return must_count == 2;
}

static INLINE bool _jm_obj_1(const json_t *val, jm_path_t *path, jm_report_t *rep)
{
    if (unlikely(! json_is_object(val)))
        return false;
    bool res;
    int64_t must_count = 0;
    const char *prop;
    json_t *pval;
    json_object_foreach((json_t *) val, prop, pval)
    {
        if (jm_str_eq_2(prop, 0x00000064))
        {
            must_count += 1;
            res = json_is_string(pval) && jm_str_eq_2(jm_json_string_value(pval), 0x00000062);
            if (unlikely(! res))
                return false;
            continue;
        }
        else if (likely(jm_str_eq_2(prop, 0x00000076)))
        {
            must_count += 1;
            res = json_is_boolean(pval);
            if (unlikely(! res))
                return false;
            continue;
        }
        return false;
    }
    return must_count == 2;
}

static INLINE bool _jm_obj_2(const json_t *val, jm_path_t *path, jm_report_t *rep)
{
    if (unlikely(! json_is_object(val)))
        return false;
    bool res;
    int64_t must_count = 0;
    const char *prop;
    json_t *pval;
    json_object_foreach((json_t *) val, prop, pval)
    {
        if (jm_str_eq_2(prop, 0x00000064))
        {
            must_count += 1;
            res = json_is_string(pval) && jm_str_eq_2(jm_json_string_value(pval), 0x00000069);
            if (unlikely(! res))
                return false;
            continue;
        }
        else if (likely(jm_str_eq_2(prop, 0x00000076)))
        {
            must_count += 1;
            res = json_is_integer(pval);
            if (unlikely(! res))
                return false;
            continue;
        }
        return false;
    }
    return must_count == 2;
}

static INLINE bool _jm_obj_3(const json_t *val, jm_path_t *path, jm_report_t *rep)
{
    if (unlikely(! json_is_object(val)))
        return false;
    bool res;
    int64_t must_count = 0;
    const char *prop;
    json_t *pval;
    json_object_foreach((json_t *) val, prop, pval)
    {
        if (jm_str_eq_2(prop, 0x00000064))
        {
            must_count += 1;
            res = json_is_string(pval) && jm_str_eq_2(jm_json_string_value(pval), 0x00000075);
            if (unlikely(! res))
                return false;
            continue;
        }
        else if (likely(jm_str_eq_2(prop, 0x00000076)))
        {
            must_count += 1;
            res = json_is_integer(pval) && jm_json_integer_value(pval) >= 0;
            if (unlikely(! res))
                return false;
            continue;
        }
        return false;
    }
    return must_count == 2;
}

static INLINE bool _jm_obj_4(const json_t *val, jm_path_t *path, jm_report_t *rep)
{
    if (unlikely(! json_is_object(val)))
        return false;
    bool res;
    int64_t must_count = 0;
    const char *prop;
    json_t *pval;
    json_object_foreach((json_t *) val, prop, pval)
    {
        if (jm_str_eq_2(prop, 0x00000064))
        {
            must_count += 1;
            res = json_is_string(pval) && jm_str_eq_2(jm_json_string_value(pval), 0x00000066);
            if (unlikely(! res))
                return false;
            continue;
        }
        else if (likely(jm_str_eq_2(prop, 0x00000076)))
        {
            must_count += 1;
            res = json_is_real(pval);
            if (unlikely(! res))
                return false;
            continue;
        }
        return false;
    }
    return must_count == 2;
}

static INLINE bool _jm_obj_5(const json_t *val, jm_path_t *path, jm_report_t *rep)
{
    if (unlikely(! json_is_object(val)))
        return false;
    bool res;
    int64_t must_count = 0;
    const char *prop;
    json_t *pval;
    json_object_foreach((json_t *) val, prop, pval)
    {
        if (jm_str_eq_2(prop, 0x00000064))
        {
            must_count += 1;
            res = json_is_string(pval) && jm_str_eq_2(jm_json_string_value(pval), 0x00000073);
            if (unlikely(! res))
                return false;
            continue;
        }
        else if (likely(jm_str_eq_2(prop, 0x00000076)))
        {
            must_count += 1;
            res = json_is_string(pval);
            if (unlikely(! res))
                return false;
            continue;
        }
        return false;
    }
    return must_count == 2;
}

static INLINE bool _jm_obj_6(const json_t *val, jm_path_t *path, jm_report_t *rep)
{
    if (unlikely(! json_is_object(val)))
        return false;
    bool res;
    int64_t must_count = 0;
    const char *prop;
    json_t *pval;
    json_object_foreach((json_t *) val, prop, pval)
    {
        if (jm_str_eq_2(prop, 0x00000064))
        {
            must_count += 1;
            res = json_is_string(pval) && jm_str_eq_2(jm_json_string_value(pval), 0x00000061);
            if (unlikely(! res))
                return false;
            continue;
        }
        else if (likely(jm_str_eq_2(prop, 0x00000076)))
        {
            must_count += 1;
            res = json_is_array(pval);
            if (unlikely(! res))
                return false;
            continue;
        }
        return false;
    }
    return must_count == 2;
}

static INLINE bool _jm_obj_7(const json_t *val, jm_path_t *path, jm_report_t *rep)
{
    if (unlikely(! json_is_object(val)))
        return false;
    bool res;
    int64_t must_count = 0;
    const char *prop;
    json_t *pval;
    json_object_foreach((json_t *) val, prop, pval)
    {
        if (jm_str_eq_2(prop, 0x00000064))
        {
            must_count += 1;
            res = json_is_string(pval) && jm_str_eq_2(jm_json_string_value(pval), 0x0000006f);
            if (unlikely(! res))
                return false;
            continue;
        }
        else if (likely(jm_str_eq_2(prop, 0x00000076)))
        {
            must_count += 1;
            res = json_is_object(pval);
            if (unlikely(! res))
                return false;
            continue;
        }
        return false;
    }
    return must_count == 2;
}

static INLINE jm_check_fun_t _jm_map_0(json_t *val)
{
    jm_constant_t cst;
    jm_set_cst(&cst, val);
    return jm_search_constmap(&cst, _jm_map_0_tab, 8);
}

static bool json_model_1(const json_t *val, jm_path_t *path, jm_report_t *rep)
{
    bool res = json_is_object(val);
    if (likely(res))
    {
        json_t * tag_0;
        if (likely((tag_0 = json_object_get(val, "d")) != NULL))
        {
            jm_check_fun_t fun_0 = _jm_map_0(tag_0);
            res = fun_0 != NULL && fun_0(val, NULL, NULL);
        }
        else
            res = false;
    }
    return res;
}

jm_check_fun_t check_model_map(const char *pname)
{
    return jm_search_propmap(pname, check_model_map_tab, 1);
}

static bool initialized = false;

const char *check_model_init(void)
{
    if (!initialized)
    {
        initialized = true;
        jm_version_string = JSON_MODEL_VERSION;
        _jm_map_0_tab[0] = (jm_constmap_t) { (jm_constant_t) { 2, { .s = "n" } }, _jm_obj_0 };
        _jm_map_0_tab[1] = (jm_constmap_t) { (jm_constant_t) { 2, { .s = "b" } }, _jm_obj_1 };
        _jm_map_0_tab[2] = (jm_constmap_t) { (jm_constant_t) { 2, { .s = "i" } }, _jm_obj_2 };
        _jm_map_0_tab[3] = (jm_constmap_t) { (jm_constant_t) { 2, { .s = "u" } }, _jm_obj_3 };
        _jm_map_0_tab[4] = (jm_constmap_t) { (jm_constant_t) { 2, { .s = "f" } }, _jm_obj_4 };
        _jm_map_0_tab[5] = (jm_constmap_t) { (jm_constant_t) { 2, { .s = "s" } }, _jm_obj_5 };
        _jm_map_0_tab[6] = (jm_constmap_t) { (jm_constant_t) { 2, { .s = "a" } }, _jm_obj_6 };
        _jm_map_0_tab[7] = (jm_constmap_t) { (jm_constant_t) { 2, { .s = "o" } }, _jm_obj_7 };
        jm_sort_constmap(_jm_map_0_tab, 8);
        check_model_map_tab[0] = (jm_propmap_t) { "", json_model_1 };
        jm_sort_propmap(check_model_map_tab, 1);
    }
    return NULL;
}

void check_model_free(void)
{
    if (initialized)
        initialized = false;

        // cleanup code
}

/*
 * # API
 *
 * ```c
 * bool error;
 * char *message;
 *
 * bool valid = check(json_value, "model-name", &error, &message);
 *
 * if (message)
 *    free(message), message = NULL;
 * ```
 *
 * - `error` is set of there was an error during initialization or if the model does not exists.
 * - `message` is provided if a non NULL pointer is passed, and must be freed by the caller.
 */
bool
check_model(const json_t *val, const char *name, bool *error, char **reasons)
{
    return jm_generic_entry(check_model_init, check_model_map, val, name, error, reasons);
}
