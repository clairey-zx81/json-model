#! /usr/bin/env python
#
# Generate a markdown report about a benchmark run
#

import sys
import argparse
import logging
import json
import math
import numpy as np
import pandas as pd
import warnings

# too many warning, uncomment to investigate
warnings.simplefilter(action='ignore', category=pd.errors.PerformanceWarning)

logging.basicConfig(level=logging.WARNING)
log = logging.getLogger("report")

# handle options and arguments
ap = argparse.ArgumentParser(description="Generate JMC benchmark report")
arg = ap.add_argument
# analysis
arg("--ref", "-r", type=str, default=None,
    help="perform a statistical analysis against this tool, default is none")
arg("--alpha", "-a", type=float, default=0.05,
    help="alpha value for statistical test, default is 0.05")
arg("--cache", "-C", default=None,
    help="file to keep statistical tests results")
arg("--sort", "-s", default="ga", choices=["ab", "bs", "ls", "ga"],
    help="sort tools by criterion (ab=alphabetical, bs=byte speed, ls=line speed, ga=geometrical average), default is \"bs\"")
arg("--iterations", "-i", type=int, default=0,
    help="expected number of measures for each test case")
# verbosity control
arg("--debug", "-d", dest="level", action="store_const", const=logging.DEBUG, default=logging.INFO,
    help="run in debug mode")
arg("--quiet", "-q", dest="level", action="store_const", const=logging.WARNING,
    help="be quiet")
arg("--progress", "-p", default=False, action="store_true",
    help="show progress bars when performing (slow) statistical tests")
# output
arg("--hide", default=False, action="store_true",
    help="hide uneffective options from report, default is not")
arg("--tools", default=".",
    help="report about these tools, in . * / or [ABCc123vsyl]+")
arg("--unshift", "-u", action="store_true", default=False,
    help="unshift measure overhead estimation from reported measures, default is not")
arg("--compact", "-c", action="store_true", default=False,
    help="compact but less precise comparison display, default is not")
arg("--performance", "--perf", "-P", default="best",
    choices=["best", "blaze", "corvus", "jmc-c", "ajv", "A", "B", "C", "c", "v", "s", "y", "l"],
    help="which tool get the 1.0 performance reference")
arg("--aggregate", "-g", default="median", choices=["min", "mean", "median"],
    help="choose aggregate function for summarizing performance, default is \"median\"")
arg("--standard", action="store_true",
    help="generate standard comparison report for \"json-model.org\" web site")
arg("--content", action="store_true", default=False,
    help="content checks are included")
arg("--no-content", dest="content", action="store_false",
    help="content checks are not included")
arg("--negs", "-N", action="store_true", default=False,
    help="report about negative tests")
arg("--no-negs", "-nN", action="store_false", dest="negs",
    help="do not report about negative tests (default)")
arg("--fix", action="store_true", default=True,
    help="models are fixed wrt schema thus may show differing results")
arg("--no-fix", dest="fix", action="store_false",
    help="models are faithful to reference schemas, however buggy")
arg("--best", default=True, action="store_true",
    help="show best line in summary")
arg("--no-best", dest="best", action="store_false",
    help="do not show best line in summary")
arg("--recall-threshold", type=float, default=0.96,
    help="minimum recall rate for inclusion in performance measure")
args = ap.parse_args()

if args.hide and not args.ref:
    log.error("option --hide requires option --ref")
    sys.exit(0)

log.setLevel(args.level)

if args.progress:
    from tqdm import tqdm as progress
else:
    def progress(iterator, *args, **kwargs):
        return iterator

dobetter = args.performance != "best"

#
# TOOLS
#

TOOL_SHORTCUT: dict[str, str] = {
    ".": "Bc123sy",   # old report
    "%": "Bcvsy",     # new report
    "*": "Bc123syl",  # everything
    "/": "Bcvsyl",    # every once
}

if args.tools in TOOL_SHORTCUT:
    args.tools = TOOL_SHORTCUT[args.tools]

# tools to report details
# task letter -> task, column, compilation, description
TOOLS: dict[str, tuple[str, str, str, str]] = {
    # external references
    "B": ("blaze", "_blaze_", "blaze", "**blaze** is [Sourcemeta Blaze CLI](https://github.com/sourcemeta/jsonschema) (external, C++)"),
    "A": ("ajv", "_ajv_", "ajv", "**ajv** is [Ajv JSON schema Validator](https://ajv.js.org) (external, JS)"),
    "C": ("corvus", "_corvus_", "corvus", "**corvus** is [Corvus.Text.Json](https://corvus-oss.org/Corvus.JsonSchema/) (external, C#)"),
    # JSU model conversion
    "m": ("jsu", "_model_", "jsu-model", "**model** is JSU schema-to-model conversion"),
    # JMC backends
    "c": ("jmc-c", "c", "jmc-c-out", "**c** is JMC for C"),
    "v": ("jmc-java-gson", "java", "jmc-java-class", "**java** is JMC for Java with GSON"),
    "1": ("jmc-java-gson", "jv1", "jmc-java-class", "**jv1** is JMC for Java with GSON"),
    "2": ("jmc-java-jackson", "jv2", "jmc-java-class", "**jv2** is JMC for Java with Jackson"),
    "3": ("jmc-java-jsonp", "jv3", "jmc-java-class", "**jv3** is JMC for Java with JSONP"),
    "s": ("jmc-js", "js", "jmc-js", "**js** is JMC for JavaScript"),  # node or bun or …
    "y": ("jmc-py", "py", "jmc-py", "**py** is JMC for Python"),
    "l": ("jmc-pl", "pl", "jmc-pl", "**pl** is JMC for Perl"),
    "q": ("jmc-sql", "sql", "jmc-sql", "**sql** is JMC for PL/pgSQL"),
}

# one-letter shortcut
if args.performance in TOOLS:
    args.performance = TOOLS[args.performance][0]

TOOL_SUMMARY: str = "\n"
TOOL: dict[str, str] = {}
report_tools: list[str] = []

if args.tools:
    assert len(set(args.tools)) == len(args.tools), "no tool repetition"
    TOOL_SUMMARY += "Tools:\n"
    last_tool = len(args.tools) - 1
    for i, t in enumerate(args.tools):
        name, col, comp, bla = TOOLS[t]
        report_tools.append(name)
        if dobetter and args.performance == name:
            if bla[-1] == ")":
                bla = bla[:-1] + ", **reference**)"
            else:
                bla += " (**reference**)"
        TOOL_SUMMARY += bla + (".\n" if i == last_tool else ",\n")
        TOOL[name] = col
    if dobetter:
        TOOL_SUMMARY += "For relative performance comparison purpose, the _reference_ tool performance is set to 1.0.\n"

    log.info(f"selected tools {args.tools}: {report_tools}")
    log.debug(f"TOOL = {TOOL}")

TOOL_SUMMARY += """
For each tool:
maximum/geometrical average/minimum **time** performance ratio (the lower the better);
overall validation **speed** in bytes per µs and lines per µs"""

if args.best:
    TOOL_SUMMARY += ";\nnumber of best performance"

# FIXME should exist!
if dobetter:
    assert args.performance in TOOL
    ref_tool = TOOL[args.performance]
    TOOL_SUMMARY += f";\nnumber of better-than-reference ({ref_tool}) performance (or for {ref_tool}, number of best performance)"

#
# cases
#

# others are kept as-is
CASE: dict[str, str] = {
    "ansible-meta": "ansible",
    "clang-format": "clang-fmt",
    "cmake-presets": "cmake",
    "code-climate": "code-clim",
    "gitpod-configuration": "gitpod-cnf",
    "helm-chart-lock": "helm-chart",
    "pre-commit-hooks": "pre-ci",
    "semantic-release": "sem-rel",
    "ui5-manifest": "ui5-mfest",
    "unreal-engine-uproject": "unreal-ng",
}

TOOL_CASES: str = f"""
For each case:
number and name;
number of test cases;
best cumulated {args.aggregate} performance (µs);
best tool;
time performance ratio (slowdown) for Blaze and JMC variants,
the lower the better, empty denotes a tool failure.
"""

if args.performance == "best":
    TOOL_CASES += "**1.0** is best.\n"
else:
    TOOL_CASES += f"Reference is **1.0** for tool {TOOL[args.performance]}.\n"

TOOL_CASES += """
Note that performance is reported for **positive values only**: the rational is that
negatives are expected to be very rare when checking types for a working application.
Moreover, as validation is shortcut on the first error found, it depends on the
evaluation order thus is a less interesting for comparing tools.
"""

RESULT_SUMMARY_INTRO: str = """
Classification metrics for each tool (percent average over all cases):

- **Accuracy**: rate of well classified values (TP + TN / TP + TN + FP + FN).
- **Precision**: rate of true positives over reported positives (TP / TP + FP).
- **Recall (aka Sensitivity)**: rate of true positives over real positives (TP / TP + FN).
- **Specificity**: rate of true negatives over real negatives (TN / TN + FP).
- **F-score**: harmonic mean of precision and recall (2 TP / 2 TP + FP + FN).
"""

RESULT_SUMMARY_NOTE: str = """
For external tools, a non perfect result does _not_ imply a tool bug: a non perfect
_specificity_ reflects an imprecise schema which fails to reject some (nonsensical) bad values.
However, the benchmark good test cases are built so that the _sensitivity_ should be 100%.
"""

RESULT_GOODS: str = """
For each tool and cases with a partial rate of validation of good values,
percent of test cases correctly validated (aka sensitivity or recall).
"""

RESULT_BADS: str = """
For each tool and cases with a partial rate of rejection of bad values,
percent of test cases correctly rejected (aka specificity).
"""

COMP_CASES: str = """
For the 3 first lines, max/average/min compilation times in seconds, then
for each tool and case, compilation time (external tools,
separate schema to model conversion, and
jmc language-specific model compilation) in seconds.
"""

CASE_DATA: str = """
For each case and a summary: the full schema, normalized schema and model sizes
(number of lines), number of synthetic negative values,
number/min/average/max size of positive values.
"""

X2_DETAIL_COMMENT: str = """
For each case and tool, the impact on the source and performance on all tests.

- `=` if generated source is the same, `!` if it differs.
- _b/e/w_ when the optimization is **removed**,
  number of proven improved, similar (unproven) or proven degraded performance.
  Use _0_ if there is no proven improvement nor degradation on any test.
"""

X2_SUMMARY_COMMENT: str = """
- **changes**: number of source files changed
- **betters**: number of proven improved performance when _removing_ the optimization
- **sames**: number of similar performance
- **worses**: number of proven degraded performance (aka the optimization works!)
- **weights**: relative center of mass between betters and worses
- **speed Δ**: percent performance impact of the optimization on speed
- **geo Δ**: percent performance impact of the optimization on performance geometrical average
- **summary**: symbolic evaluation
"""

# get needed data
log.info("loading data")

resu_df = pd.read_csv(
    "result.csv",
    names=["case", "tool", "iter", "pass", "fail"],
    index_col=[0, 1, 2]
)

# sort tools, with pl last
tools: list[str] = sorted(
    resu_df.index.get_level_values("tool").unique(),
    key=lambda n: "jmc-zz" if n == "jmc-pl" else n
)

# NOTE negs are run only one
negs_df = None
if args.negs:
    negs_df = pd.read_csv(
        "negs.csv",
        names=["case", "tool", "iter", "pass", "fail"],
        index_col=[0, 1]
    )

loaded_tools = tools
if report_tools:
    # check availability and override, keeping the order
    assert set(report_tools) <= set(tools), f"expected tools are available ({tools})"
    tools = report_tools
del report_tools

# provide some names for non standard reports
for t in tools:
    if t not in TOOL:
        TOOL[t] = t

# and list of cases
cases: list[str] = sorted(
    resu_df.index.get_level_values("case").unique()
)

iters: int = len(resu_df.index.get_level_values("iter").unique())

# run consistency implies pass/fail counts are independent of iter
for c in cases:
    for t in tools:
        npass, nfail = resu_df.loc[(c, t, 0), ("pass", "fail")]
        for i in range(1, iters):
            npassi, nfaili = resu_df.loc[(c, t, i), ("pass", "fail")]
            assert npass == npassi and nfail == nfaili, "consistent results"

# add missing non shorten names in CASE
for c in cases:
    if c not in CASE:
        CASE[c] = c

# check standard comparison assumptions
if args.standard:
    assert args.tools and "B" in args.tools and "c" in args.tools, "required tools for standard comparison"
    assert len(cases) == 37, f"check expected number of cases: {len(cases)}"

# other data
comp_df = pd.read_csv(
    "compile.csv",
    names=["case", "tool", "ran", "run"],
    index_col=[0, 1, 2]
)
case_df = pd.read_csv(
    "cases.csv",
    names=["case", "ssize", "nsize", "msize", "ptests", "ntests"],
    index_col=[0]
)
vals_df = pd.read_csv(
    "casevalues.csv",
    names=["case", "line", "size", "lines"],
    index_col=[0, 1]
)

# quite large: 37 cases * 7 tools * 11 iter * 1000 lines on average
perf_df = pd.read_csv(
    "perf.csv",
    names=["case", "tool", "iter", "line", "runavg", "runstd", "empty", "pass"],
    index_col=["case", "tool", "iter", "line"]
)

# remove unused values (not very efficient)
remove = set(loaded_tools) - set(tools)
if remove:
    log.info(f"removing unneeded data before analysis: {' '.join(sorted(remove))}")
    for t in remove:
        for c in cases:
            perf_df.drop(index=(c, t), inplace=True)

if args.unshift:
    perf_df["runavg"] += perf_df["empty"]

log.info("analyzing data")

# results
TP = resu_df.groupby(["case", "tool"])["pass"].min()
FN = resu_df.groupby(["case", "tool"])["fail"].max()
success_ratio = TP / (TP + FN)

# aggregate performance for each case/tool/line in µs
perf_aggreg = perf_df.groupby(["case", "tool", "line"])["runavg"].aggregate(args.aggregate)

# total processing time for each case/tool
perf_total = perf_aggreg.groupby(["case", "tool"]).sum()
log.info(f"perf_total: {perf_total}")

# check for missing cases
missings: set[tuple[str, str]] = set()
for c in cases:
    for t in tools:
        try:
            _ = perf_total[c, t]
        except KeyError:
            log.debug(f"missing: {c}, {t}")
            missings.add((c, t))
            perf_total[c, t] = np.nan

log.info(f"missings: {missings}")

# which results should be fully ignored
bad_result: dict[tuple[str, str], str] = {
    (c, t): (
        "missing" if (c, t) in missings else
        "ptests" if TP[c, t] + FN[c, t] != case_df.loc[c]["ptests"] else
        "partial" if TP[c, t] <= args.recall_threshold * case_df.loc[c]["ptests"] else
        "okay"
    )
    for c in cases
        for t in tools
}

bad_results: dict[tuple[str, str], float] = {
    ct: val for ct, val in bad_result.items() if val != "okay"
}
log.info(f"bad results: {bad_results}")

negs_results: dict[tuple[str, str], float] = {}
negs_cases: dict[str, bool] = {}

# true values metrics
recall = TP / (TP + FN)                     # rate of pos among actual pos (sensitivity, TPR)
recall_avg = recall.groupby("tool").mean()

if args.negs:
    # this is specificity
    negs_results = {
        (c, t): 1.0 * negs_df.loc[c, t]["fail"] / (negs_df.loc[c, t]["fail"] + negs_df.loc[c, t]["pass"])
            for c in cases
                for t in tools
    }
    # cases to display
    negs_bad_cases = {
        c: any(negs_results[(c, t)] != 1.0 for t in tools)
            for c in cases
    }
    # outcome of negatives
    FP = negs_df.groupby(["case", "tool"])["pass"].min()  # FIXME there is only one value…
    TN = negs_df.groupby(["case", "tool"])["fail"].min()  # idem
    # common metrics
    accuracy = (TP + TN) / (TP + FP + TN + FN)  # rate of well classified tests
    precision = TP / (TP + FP)                  # rate of pos among classified as pos
    specificity = TN / (TN + FP)                # rate of negs among actual negs (1 - FPR)
    F1 = 2 * precision * recall / (precision + recall)
    # tool summaries: tool -> rate
    accuracy_avg = accuracy.groupby("tool").mean()
    precision_avg = precision.groupby("tool").mean()
    specificity_avg = specificity.groupby("tool").mean()
    F1_avg = F1.groupby("tool").mean()

# cannot compare to a failed result!?
if args.performance != "best":
    if any(bad_result[(c, args.performance)] != "okay" for c in cases):
        log.error(f"failed reference {args.performance}")
        sys.exit(1)

# fill-on or override missings data
for (c, t), status in bad_result.items():
    if status != "okay":
        perf_total[c, t] = np.nan

for c, t in missings:
    success_ratio[c, t] = 0.0

# best performance for each case
perf_best = perf_total.groupby("case").min()

# reference performance
if args.performance == "best":
    perf_ref = perf_best
else:
    perf_ref = perf_total.xs(args.performance, level=1)

# relative time for each case/tool over all tests compare to reference
perf_rela = perf_total / perf_ref

# overall time for each tool over call cases and tests
tool_perf = perf_total.groupby("tool").sum()

# for each case, the best tool, and a count
best_tool: dict[str, str] = {}
# count how many times tool t is the overall best
nbest_tool: dict[str, int] = { t: 0 for t in tools }
# count how many times tool t is better than the reference
nbetter_tool: dict[str, int] = { t: 0 for t in tools }

log.info(f"cases: {cases}")
log.info(f"tools: {tools}")
log.info(f"perf_best: {perf_best}")
for c in cases:
    for t in tools:
        if perf_best[c] == perf_total[c, t]:
            best_tool[c] = t
            nbest_tool[t] += 1
            if dobetter and t == args.performance:
                nbetter_tool[t] += 1
        if dobetter and perf_total[c, t] < perf_total[c, args.performance]:
            nbetter_tool[t] += 1

log.info(f"best_tool: {best_tool}")
assert len(best_tool) == len(cases), f"expecting {len(cases)} best tools"

perf_max = perf_rela.groupby("tool").max()
# geometrical average over all cases
perf_geo = np.exp(np.log(perf_rela).groupby("tool").mean())
perf_min = perf_rela.groupby("tool").min()

# compute speeds
case_sizes = vals_df.groupby("case")["size"].sum()
case_lines = vals_df.groupby("case")["lines"].sum()
case_total_sizes = case_sizes.sum()
case_total_lines = case_lines.sum()
speed_size = case_total_sizes / tool_perf
speed_lines = case_total_lines / tool_perf

# for each tool, how many cases were failed
# nfailed_tool: dict[str, int] = {
#     t: sum(0 if success_ratio[c, t] == 1.0 else 1 for c in cases)
#         for t in tools
# }

# for each tool, how many cases were not completed
nerror_tool: dict[str, int] = {
    t: sum(1 if bad_result[(c, t)] != "okay" else 0
        for c in cases)
            for t in tools
}

if any(nerror_tool[t] != 0 for t in tools):
    TOOL_SUMMARY += ";\nnumber of case failures"

TOOL_SUMMARY += """.

The most interesting figure, second row in bold, is the geometrical average of the tool performance.
Speed measures are biased toward the performance of cases with large values (_geojson_ and _openapi_).
"""

if args.best:
    TOOL_SUMMARY += "The best count emphasizes how uniformly better is a tool.\n"

if args.ref:

    assert args.ref in tools, f"reference must be available: {args.ref}"

    srcs_df = pd.read_csv(
        "sources.csv",
        names=["file", "case", "tool", "lines", "bytes", "hash"],
        index_col=[1, 2]
    )

    # put worst first as it means that there is more effects
    FSORT = {
        "ab": lambda t: t,
        "bs": lambda t: speed_size[t],
        "ls": lambda t: speed_lines[t],
        "ga": lambda t: - perf_geo[t],
    }

    # move reference as first and sort other tools
    tools.remove(args.ref)
    tools = sorted(tools, key=FSORT[args.sort])
    tools.insert(0, args.ref)

    # tool -> [ list of hashes by case order ]
    tool_hashes = srcs_df.sort_values("case").groupby(["tool"])["hash"].apply(list)

    # only keep tools with an effect on some generated code
    if args.hide:
        assert tools[0] == args.ref
        ntools = tools[:1]
        for tool in tools[1:]:
            if tool_hashes[args.ref] != tool_hashes[tool]:
                ntools.append(tool)
        if ntools != tools:
            log.info(f"hiding tools from report: {' '.join(sorted(set(tools) - set(ntools)))}")
        tools = ntools

# data to be analyzed
log.debug(f"tools = ({len(tools)}) {tools}")
log.debug(f"cases = ({len(cases)}) {cases}")

# generate markdown report
log.info("generating report")

#
# PERFORMANCE
#

print()
print("## Tool Performance Summary")

if args.standard: print(TOOL_SUMMARY, end="")

print()
print("|Summary|" + "|".join(TOOL[t] for t in tools) + "|")
print("|:------|" + "".join("---:|" for t in tools))
print("|ratio max|" + "".join(f"{perf_max[t]:.02f}|" for t in tools))
print("|ratio **avg**|" + "".join(f"**{perf_geo[t]:.02f}**|" for t in tools))
print("|ratio min|" + "".join(f"{perf_min[t]:.02f}|" for t in tools))
print("|speed B/µs|" + "".join(f"{speed_size[t]:.0f}|" for t in tools))
print("|speed l/µs|" + "".join(f"{speed_lines[t]:.01f}|" for t in tools))
if args.best:
    print("|best count|" + "".join(f"{nbest_tool[t]}|" for t in tools))
if dobetter:
    print("|better count|" + "".join(f"{nbetter_tool[t]}|" for t in tools))
if any(nerror_tool[t] != 0 for t in tools):
    print("|bad count|" + "".join(f"{nerror_tool[t]}|" for t in tools))

print()
print("## Tool Performance Per Case")
if args.standard: print(TOOL_CASES, end="")

perf_display: dict[tuple[str, str], str] = {
    (c, t): f"{perf_rela[c, t]:.02f}" if not math.isnan(perf_rela[c, t]) else "-"
        for c in cases
            for t in tools
}

print()
print("|#|name|cases|best µs| :1st_place_medal: |" + "|".join(TOOL[t] for t in tools) + "|")
print("|---:|:------|---:|---:|:--:|" + "".join("---:|" for t in tools))
for i, c in enumerate(cases):
    print(f"|{i+1}|{CASE[c]}|{case_df.loc[c]['ptests']}|"
          f"{perf_best[c]:.01f}|{TOOL[best_tool[c]]}|", end="")
    print("".join(f"{perf_display[(c, t)]}|" for t in tools))

#
# RESULTS
#

print()
print("## Classification Metrics")

def percent(rate: float) -> str:
    """Convert rate to percent."""
    assert 0.0 <= rate <= 1.0
    pc = f"{100.0 * rate:.01f}"
    if pc == "100.0" and rate != 1.0:
        pc = "99.9"  # avoid a misleading 100.0
    return pc

if args.negs:
    print(RESULT_SUMMARY_INTRO)
    print("|metrics|" + "".join(f"{TOOL[t]}|" for t in tools))
    print("|:---|" + "".join("---:|" for t in tools))
    print("|accuracy|" + "".join(f"{percent(accuracy_avg.loc[t])}|" for t in tools))
    print("|precision|" + "".join(f"{percent(precision_avg.loc[t])}|" for t in tools))
    print("|recall|" + "".join(f"{percent(recall_avg.loc[t])}|" for t in tools))
    print("|specificity|" + "".join(f"{percent(specificity_avg.loc[t])}|" for t in tools))
    print("|F1-score|" + "".join(f"{percent(F1_avg.loc[t])}|" for t in tools))
    print(RESULT_SUMMARY_NOTE, end="")
else:
    print()
    print("For each tool, the percent recall (aka sensitivity), ie rate of true positives over real positives (TP / TP + FN).")
    print()
    print("|metrics|" + "".join(f"{TOOL[t]}|" for t in tools))
    print("|recall|" + "".join(f"{percent(recall_avg.loc[t])}|" for t in tools))

# detail recall/sensitivity
if any(success_ratio[c, t] != 1.0 for t in tools for c in cases):

    if args.standard:
        print(RESULT_GOODS)

    print()
    print("|#|name|" + "".join(f"{TOOL[t]}|" for t in tools))
    print("|---:|:---|" + "".join("---:|" for t in tools))
    for i, c in enumerate(cases):
        if any(success_ratio[c, t] != 1.0 for t in tools):
            print(
                f"|{i+1}|{CASE[c]}|" +
                "".join(f"{percent(success_ratio[c, t])}|" for t in tools)
            )

else:
    print()
    print("All tools validate all good values on all cases, aka no false negatives.")

if args.negs:
    # detail specificity
    print()
    if any(negs_bad_cases[c] for c in cases):

        print(RESULT_BADS)
        print()
        print("|#|name|" + "".join(f"{TOOL[t]}|" for t in tools))
        print("|---:|:---|" + "".join("---:|" for t in tools))
        for i, c in enumerate(cases):
            if negs_bad_cases[c]:
                print(
                    f"|{i+1}|{CASE[c]}|" +
                    "".join(f"{percent(negs_results[c, t])}|" for t in tools)
                )
    else:
        print("All tools reject all bad values on all cases, aka no false positives.")

#
# COMPILATION
#

if args.standard:

    # compilation columns to display and associated order and label
    comp_tool: dict[str, tuple[int, str]] = {
        # external stuff
        "blaze": (0, "_blaze_"),
        "ajv": (1, "_ajv_"),
        "corvus": (2, "_corvus_"),
        # JSU/JMC
        "jsu-model": (3, "_model_"),
        "jmc-c-out": (4, "c"),
        "jmc-js": (5, "js"),
        "jmc-java-class": (6, "java"),
        "jmc-py": (7, "py"),
        "jmc-pl": (8, "pl"),
        "jmc-sql": (9, "sql"),
    }

    # show what is relevant
    show = set()
    if set("csv123ylqm") & set(args.tools):
        show.add("jsu-model")
    for t in "ABCcsv123ylq":
        if t in args.tools:
            show.add(TOOLS[t][2])
    for t in comp_tool.keys() - show:
        del comp_tool[t]

    comp_tool_order: list[str] = sorted(comp_tool.keys(), key=lambda t: comp_tool[t][0])

    print()
    print("## Compilation Times")

    if args.standard: print(COMP_CASES, end="")

    compilation = comp_df.groupby(["case", "tool"])["run"].aggregate(args.aggregate)

    for (c, t), is_bad in bad_result.items():
        if is_bad:
            try:
                _ = compilation[c, t]
            except KeyError:
                compilation[c, t] = np.nan

    comp_max = compilation.groupby("tool").max()
    comp_avg = compilation.groupby("tool").mean()
    comp_min = compilation.groupby("tool").min()

    print()
    print("|#|name|" + "".join(f"{comp_tool[t][1]}|" for t in comp_tool_order))
    print("|---:|:---|" + "---:|" * len(comp_tool))
    print(f"|| _max_ |", "".join(f"{comp_max[t]:.01f}|" for t in comp_tool_order))
    print(f"|| _avg_ |", "".join(f"{comp_avg[t]:.01f}|" for t in comp_tool_order))
    print(f"|| _min_ |", "".join(f"{comp_min[t]:.01f}|" for t in comp_tool_order))

    for i, c in enumerate(cases):
        print(f"|{i+1}|{CASE[c]}|" +
              "".join(f"{compilation[c,t]:.01f}|" for t in comp_tool_order))

#
# CASES
#

print()
print("## Cases Data")

if args.standard: print(CASE_DATA, end="")

print()
print(f"|#|name|schema|normal|model|#neg|#pos|min (B)|avg (B)|max (B)|")
print(f"|---:|:---|---:|---:|---:|---:|---:|---:|---:|---:|")

# aggregations
sum_ss = case_df["ssize"].sum()
sum_ns = case_df["nsize"].sum()
sum_ms = case_df["msize"].sum()
sum_n_pos = case_df["ptests"].sum()
sum_n_neg = case_df["ntests"].sum()

avg_ss = case_df["ssize"].mean()
avg_ns = case_df["nsize"].mean()
avg_ms = case_df["msize"].mean()
avg_n_pos = case_df["ptests"].mean()
avg_n_neg = case_df["ntests"].mean()

min_vs = vals_df["size"].min()
avg_vs = vals_df["size"].mean()
max_vs = vals_df["size"].max()

case_df["min"] = vals_df.groupby("case")["size"].min()
case_df["avg"] = vals_df.groupby("case")["size"].mean()
case_df["max"] = vals_df.groupby("case")["size"].max()

print(f"|| _total_ | _{sum_ss}_ | _{sum_ns}_ | _{sum_ms}_ | _{sum_n_neg}_ | _{sum_n_pos}_ ||||")
print(f"|| _average_ | _{avg_ss:.0f}_ | _{avg_ns:.0f}_ | _{avg_ms:.0f}_ | _{avg_n_neg:.0f}_ | _{avg_n_pos:.0f}_ ||||")
# details
for i, c in enumerate(cases):
    print(
        f"|{i+1}|{CASE[c]}|{case_df.loc[c]['ssize']:.0f}|"
        f"{case_df.loc[c]['nsize']:.0f}|{case_df.loc[c]['msize']:.0f}|"
        f"{case_df.loc[c]['ntests']:.0f}|{case_df.loc[c]['ptests']:.0f}|"
        f"{case_df.loc[c]['min']:.0f}|{case_df.loc[c]['avg']:.0f}|{case_df.loc[c]['max']:.0f}|"
    )
print(f"|| _summary_ |||||| _{min_vs}_ | _{avg_vs:.0f}_ | _{max_vs}_ |")
# force flush at end of main sections
print(end="", flush=True)

#
# COMPARISON STATISTICS
#

if args.ref:

    # NOTE this is quite slow
    log.info("testing statistical significance")

    titles = "".join(f"{TOOL[t]}|" for t in tools)
    print()
    print("## Tool Comparison")
    print()
    print(f"- **alpha:** {args.alpha} (p-value limit for statistical tests)")
    print()
    print("### Detailed Performance Impact")

    print(X2_DETAIL_COMMENT)

    print(f"|#|name|tests|{titles}")
    print("|---:|:---|---:|" + "".join(":---:|" for t in tools))

    # NOTE chi2 and fisher would error on zeros
    # chi2_contingency, fisher_exact, barnard_exact, boschloo_exact
    from scipy.stats import boschloo_exact as stats_test

    # source to consider for a tool, default is identical
    tool_source = {
        "jmc-java-gson": "jmc-java",
        "jmc-java-jackson": "jmc-java",
        "jmc-java-jsonp": "jmc-java",
    }

    # how many changed source, improvements, nsame or worsening for a "tool"
    changes = { t: 0 for t in tools }
    betters = { t: 0 for t in tools }
    sames = { t: 0 for t in tools }
    worses = { t: 0 for t in tools }

    # cache matrix for pvalues
    PVALUES: dict[str, float] = {}
    if args.cache:
        try:
            with open(args.cache) as fp:
                PVALUES = json.load(fp)
        except:  # coldly ignore missing cache file
            pass
    n_stats, n_hits, cache_changed = 0, 0, False

    # NOTE costly loop: over 35,000 tests for each tool
    for i, c in progress(list(enumerate(cases)), desc="Cases", leave=False):

        ptests = int(case_df.loc[c]['ptests'])
        if not args.progress:
            log.debug(f"comparing {CASE[c]} {i+1}/{len(cases)} ({ptests} tests)")

        ref_runs = {
            line: runs.values
                for line, runs in perf_df.loc[c, args.ref].groupby("line")["runavg"]
        }

        assert len(ref_runs) == ptests
        if args.iterations:
            assert all(len(times) == args.iterations for _, times in ref_runs.items())

        print(f"|{i+1}|{CASE[c]}|{ptests}|", end="")
        for tool in progress(tools, desc="Tools", leave=False):

            # NOTE we compute a tool against itself for sanity checking
            # log.debug(f"name={name} tool={tool}")
            # if tool == args.ref:
            #     print("-|", end="")
            #     continue
            # same source was generated?
            try:
                ref_src = tool_source.get(args.ref, args.ref)
                cmp_src = tool_source.get(tool, tool)
                src = "=" if (srcs_df.loc[c, ref_src] == srcs_df.loc[c, cmp_src]).all() else "!"
            except:
                src = "?"
            if src == "!":
                changes[tool] += 1

            # retrieve raw data for each test value
            cmp_runs = {
                line: runs.values
                    for line, runs in perf_df.loc[c, tool].groupby("line")["runavg"]
            }

            assert len(cmp_runs) == ptests
            if args.iterations:
                assert all(len(times) == args.iterations for _, times in cmp_runs.items())

            # compare each test performance
            better, worse, same = 0, 0, 0
            for j in progress(range(1, ptests + 1), desc="Tests", leave=False):

                # this is more or less Mood's median-test using Boschloo's exact test
                all_runs = pd.DataFrame(np.concatenate((ref_runs[j], cmp_runs[j])))

                pivot = float(all_runs.median()[0])

                ref_lower = int((ref_runs[j] <= pivot).sum())
                cmp_lower = int((cmp_runs[j] <= pivot).sum())

                # contingency table
                matrix = [
                    [ ref_lower, len(ref_runs[j]) - ref_lower ],
                    [ cmp_lower, len(cmp_runs[j]) - cmp_lower ]
                ]

                # TODO normalize matrix (row/column exchanges, transpose?) to improve cache hits

                # cache key
                m_key = f"{matrix[0][0]} {matrix[0][1]} {matrix[1][0]} {matrix[1][1]}"

                if m_key in PVALUES:
                    n_hits += 1
                else:
                    n_stats += 1
                    # NOTE we use two-sided, but maybe a sided version could make sense?
                    test = stats_test(matrix)
                    cache_changed = True
                    PVALUES[m_key] = test.pvalue

                # count confirmed better or worse or same than ref measures
                if PVALUES[m_key] <= args.alpha:
                    ref_perf = pd.DataFrame(ref_runs[j]).aggregate(args.aggregate)[0]
                    cmp_perf = pd.DataFrame(cmp_runs[j]).aggregate(args.aggregate)[0]
                    if ref_perf < cmp_perf:
                        worse += 1
                    else:
                        better += 1
                else:
                    same += 1

            # end of test loop
            # NOTE on "=" source, maybe could show max(better, worse)?
            if args.compact and src == "=":
                result = f"{src} {max(better, worse)}"
            elif better + worse == 0:
                result = f"{src} 0"
            else:
                # NOTE showing same is not very useful
                result = f"{src} {better}/{same}/{worse}"
            print(f"{result}|", end="")

            assert args.ref != tool or (src == "=" and better == 0 and worse == 0)

            betters[tool] += better
            sames[tool] += same
            worses[tool] += worse

        # end of tool loop
        # flush on each line, which is quite slow to produce
        print(flush=True)

        # save cache status if changed
        if cache_changed and args.cache:
            with open(args.cache, "w") as fp:
                json.dump(PVALUES, fp, indent=2)
            cache_changed = False

    # end of case loop
    weights = {
        t: (worses[t] - betters[t]) / (betters[t] + sames[t] + worses[t])
            for t in tools
    }

    # summary counts below details
    print()
    print("### Summary Performance Impact")

    print(X2_SUMMARY_COMMENT)

    print(f"|data|{titles}")
    print("|:---|" + "".join("---:|" for t in tools))
    print(f"| changes |" + "".join(f"{changes[t]}|" for t in tools))
    print(f"| betters |" + "".join(f"{betters[t]}|" for t in tools))
    print(f"| sames |" + "".join(f"{sames[t]}|" for t in tools))
    print(f"| worses |" + "".join(f"{worses[t]}|" for t in tools))
    print(f"| weight |" + "".join(f"{weights[t]:.02f}|" for t in tools))
    # show relative speed delta (inverted because the feature is removed in the test)
    print(f"| speed Δ |" +
          "".join(f"{100.0 * (speed_lines[args.ref] - speed_lines[t]) / speed_lines[t]:.01f}%|" for t in tools))
    print(f"| geo Δ |" +
          "".join(f"{100.0 * (perf_geo[t] / perf_geo[args.ref] - 1.0):.01f}%|" for t in tools))
    # effectiveness summary is based on weights
    print(f"|**summary**|", end="")
    for t in tools:
        if t == args.ref:
            summary = "="
        else:
            thresholds = [0.005, 0.015, 0.045, 0.135, 0.405, 1.0]
            sign = "+" if weights[t] > 0 else "-"
            for delta, threshold in enumerate(thresholds):
                if abs(weights[t]) <= threshold:
                    break
            summary = (sign * delta) if delta else "~"
        print(summary + "|", end="")
    print(flush=True)

    log.debug(f"statistical tests: {n_hits} hits, {n_stats} computes, cache size {len(PVALUES)}")
    log.info("try: pandoc -s -o foo.html --title 'Great!' foo.md")
