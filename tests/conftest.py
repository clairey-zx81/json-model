#
# xdist-resistant assert counter
#
# count assert through a file to work around xdist multiprocess machinery
# what hook can be used to remove the generated files is unclear
#

import pytest
import os
import glob
import pathlib

COUNTER = ".counter"
assert_cnt: int = 0

def pytest_assertion_pass(item, lineno, orig, expl):
    global assert_cnt
    assert_cnt += 1

def pytest_unconfigure(config):
    if "PYTEST_XDIST_WORKER" in os.environ:
        worker_id = os.environ["PYTEST_XDIST_WORKER"]
        counter_file = f"{COUNTER}.{worker_id}"
        assert not pathlib.Path(counter_file).exists(), \
            f"counter file must not exist: {counter_file}"
        with open(counter_file, "w") as cf:
            print(assert_cnt, file=cf)

def pytest_terminal_summary(terminalreporter, exitstatus, config):
    n_asserts: int = 0
    if "PYTEST_XDIST_WORKER" not in os.environ:  # root only
        # gather workers
        files = glob.glob(f"{COUNTER}.*")
        for cf in files:
            with open(cf) as f:
                n_asserts += int(f.read())
    else:  # root or no xdist
        files = []
    # add self
    n_asserts += assert_cnt
    terminalreporter.rewrite(f"\nTotal number of asserts: {n_asserts} (over {len(files) + 1})\n")
