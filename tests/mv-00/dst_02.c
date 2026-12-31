
#include <json-model.h>
#define JSON_MODEL_VERSION "2"

static bool json_model_1(const json_t *val, jm_path_t *path, jm_report_t *rep);
jm_propmap_t check_model_map_tab[1];
const size_t check_model_map_size = 1;

static bool json_model_1(const json_t *val, jm_path_t *path, jm_report_t *rep)
{
    bool res;
    if (likely(json_is_object(val)))
    {
        res = true;
        int64_t compats_0 = 63;
        int64_t shared_must_0 = 0;
        int64_t must_0_0 = 0;
        int64_t must_1_0 = 0;
        int64_t must_2_0 = 0;
        int64_t must_3_0 = 0;
        int64_t must_4_0 = 0;
        int64_t must_5_0 = 0;
        const char *prop_0;
        json_t *pval_0;
        json_object_foreach((json_t *) val, prop_0, pval_0)
        {
            if (unlikely(jm_str_eq_2(prop_0, 0x00000062)))
            {
                res = json_is_integer(pval_0) && json_integer_value(pval_0) >= 0;
                compats_0 &= 0x7;
                must_0_0 += 1;
                must_1_0 += 1;
                must_2_0 += 1;
            }
            else if (unlikely(jm_str_eq_2(prop_0, 0x00000061)))
            {
                res = json_is_integer(pval_0) && json_integer_value(pval_0) >= 1;
                shared_must_0 += 1;
            }
            else if (unlikely(jm_str_eq_2(prop_0, 0x00000064)))
            {
                res = json_is_boolean(pval_0);
                compats_0 &= 0x9;
                must_0_0 += 1;
                must_3_0 += 1;
            }
            else if (unlikely(jm_str_eq_2(prop_0, 0x00000065)))
            {
                res = json_is_boolean(pval_0);
                compats_0 &= 0x12;
                must_1_0 += 1;
                must_4_0 += 1;
            }
            else if (jm_str_eq_2(prop_0, 0x00000066))
            {
                res = json_is_boolean(pval_0);
                compats_0 &= 0x24;
                must_2_0 += 1;
                must_5_0 += 1;
            }
            else if (likely(jm_str_eq_2(prop_0, 0x00000063)))
            {
                res = json_is_integer(pval_0) && json_integer_value(pval_0) >= 0;
                compats_0 &= 0x38;
                must_3_0 += 1;
                must_4_0 += 1;
                must_5_0 += 1;
            }
            else
                res = false;
            if (unlikely(compats_0 == 0x0))
                res = false;
            if (unlikely(! res))
                break;
        }
        if (res)
            res = shared_must_0 == 1 && ((compats_0 & 0x1) && must_0_0 == 2 || (compats_0 & 0x2) && must_1_0 == 2 || (compats_0 & 0x4) && must_2_0 == 2 || (compats_0 & 0x8) && must_3_0 == 2 || (compats_0 & 0x10) && must_4_0 == 2 || (compats_0 & 0x20) && must_5_0 == 2);
    }
    else
        res = false;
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
