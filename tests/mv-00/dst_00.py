#! /bin/env python
import math
from typing import Callable
import re as re
from json_model.runtime import *
__version__ = "2"

def check_model_fun(name: str) -> CheckFun:
    """Return check function for JSON model name."""
    return check_model_map[name]

# entry point for generated checkers
def check_model(val: Jsonable, name: str = "", rep: Report = None) -> bool:
    """Check val validity against JSON Model name."""
    if name not in check_model_map:
        raise Exception(f"unexpected model name: {name}")
    checker = check_model_map[name]
    return checker(val, [], rep)

check_model_map: PropMap

def json_model_1(val: Jsonable, path: Path, rep: Report) -> bool:
    res: bool
    if isinstance(val, dict):
        res = True
        compats_0: int = 0x3
        shared_must_0: int = 0
        must_0_0: int = 0
        must_1_0: int = 0
        for prop_0, pval_0 in val.items():
            if prop_0 == "a":
                res = isinstance(pval_0, int) and not isinstance(pval_0, bool) and pval_0 >= 0
                shared_must_0 += 1
            elif prop_0 == "b":
                res = isinstance(pval_0, int) and not isinstance(pval_0, bool) and pval_0 >= 1
                compats_0 &= 0x1
                must_0_0 += 1
            elif prop_0 == "c":
                res = isinstance(pval_0, str)
                compats_0 &= 0x2
                must_1_0 += 1
            else:
                res = False
            if compats_0 == 0x0:
                res = False
            if not res:
                break
        if res:
            res = shared_must_0 == 1 and ((compats_0 & 0x1) != 0 and must_0_0 == 1 or (compats_0 & 0x2) != 0 and must_1_0 == 1)
    else:
        res = False
    return res


# initialization guard
initialized: bool = False

# differed module initializations
def check_model_init():
    global initialized
    if not initialized:
        initialized = True
        global check_model_map
        check_model_map = {
            "": json_model_1,
        }

# differed module cleanup
def check_model_free():
    global initialized
    if initialized:
        initialized = False

if __name__ == "__main__":
    check_model_init()
    main(check_model_fun, check_model_map, __version__)
    check_model_free()
