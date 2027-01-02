#! /bin/env node
// we may need require to load re2
import { createRequire } from 'node:module';
const require = createRequire(import.meta.url);
import * as runtime from "json_model_runtime"
const JSON_MODEL_VERSION = "2";

export var check_model_map = new Map()

function json_model_1(val, path, rep)
{
    let res
    if (val !== null && typeof val == 'object' && !Array.isArray(val))
    {
        res = true
        let compats_0 = 0x3f
        let shared_must_0 = 0
        let must_0_0 = 0
        let must_1_0 = 0
        let must_2_0 = 0
        let must_3_0 = 0
        let must_4_0 = 0
        let must_5_0 = 0
        for (const [prop_0, pval_0] of Object.entries(val))
        {
            if (prop_0 == "a")
            {
                res = typeof pval_0 == 'number' && Number.isInteger(pval_0) && pval_0 >= 1
                shared_must_0 += 1
            }
            else if (prop_0 == "b")
            {
                res = typeof pval_0 == 'number' && Number.isInteger(pval_0) && pval_0 >= 0
                compats_0 &= 0x7
                must_0_0 += 1
                must_1_0 += 1
                must_2_0 += 1
            }
            else if (prop_0 == "c")
            {
                res = typeof pval_0 == 'number' && Number.isInteger(pval_0) && pval_0 >= 0
                compats_0 &= 0x38
                must_3_0 += 1
                must_4_0 += 1
                must_5_0 += 1
            }
            else if (prop_0 == "d")
            {
                res = typeof pval_0 == 'boolean'
                compats_0 &= 0x9
                must_0_0 += 1
                must_3_0 += 1
            }
            else if (prop_0 == "e")
            {
                res = typeof pval_0 == 'boolean'
                compats_0 &= 0x12
                must_1_0 += 1
                must_4_0 += 1
            }
            else if (prop_0 == "f")
            {
                res = typeof pval_0 == 'boolean'
                compats_0 &= 0x24
                must_2_0 += 1
                must_5_0 += 1
            }
            else
                res = false
            if (compats_0 == 0x0)
                res = false
            if (! res)
                break
        }
        if (res)
            res = shared_must_0 == 1 && ((compats_0 & 0x1) != 0 && must_0_0 == 2 || (compats_0 & 0x2) != 0 && must_1_0 == 2 || (compats_0 & 0x4) != 0 && must_2_0 == 2 || (compats_0 & 0x8) != 0 && must_3_0 == 2 || (compats_0 & 0x10) != 0 && must_4_0 == 2 || (compats_0 & 0x20) != 0 && must_5_0 == 2)
    }
    else
        res = false
    return res
}


var initialized = false

// differed module initializations
export function check_model_init()
{
    if (! initialized)
    {
        initialized = true;
        runtime.jm_set_rx(RegExp)
        check_model_map.set("", json_model_1)
    }
}

// differed module cleanup
export function check_model_free()
{
    if (initialized)
        initialized = false;
}

export function check_model(val, name, rep)
{
    let checker = check_model_map.get(name)
    if (checker === undefined)
        throw `no checker for "${name}"`
    let path = rep !== null ? [] : null

    return checker(val, path, rep)
}

// possibly run as main based on a guess
import main from "json_model_runtime/main.js"

if (import.meta.url.endsWith(process.argv[1]))
    main(check_model_init, check_model, check_model_free)
