# JSON Model Compiler Benchmark Artifacts

The purpose of this benchmark is to compare JSON value validation performance for
the same constraints, independently of the syntax used to express these constraints.

These artifacts compare
[JSON Model Compiler (JMC)](https://github.com/clairey-zx81/json-model) generated code using the
[JSON Schema Utils (JSU)](https://github.com/zx80/json-schema-utils)
schema to model converter in C, JS, Java (GSON, Jackson and JSONP using Johnzon) and Python with
[Sourcemeta Blaze CLI (SBC)](https://github.com/sourcemeta/jsonschema) using test cases and values
from [JSON Schema Benchmark](https://github.com/sourcemeta-research/jsonschema-benchmark)
and/or [Corvus.JsonSchema](https://github.com/corvus-dotnet/Corvus.JsonSchema).

## Recent Artifacts

Overall, depending on the chosen metrics, JMC with the C backend is 24-60% faster
than Blaze on average to validate JSON values in these artifacts.
Note: SBC version 7.3.3 marks a significant performance jump for Blaze,
as well as version 5.8.12 for Corvus.

BENCHES

Options: _content_ validate string contents (format/predef), _id_ use native models when available,
_fix_ use improved models (eg include some bug fixes, or more precise models).

## Benchmarking Script

The [benchmarking script](https://github.com/clairey-zx81/json-model/blob/main/tests/perf/benchmark.sh)
is provided as docker [docker.io/zx80/jmc-bench-docker](https://hub.docker.com/repository/docker/zx80/jmc-bench-docker)
or podman [docker.io/zx80/jmc-bench-podman](https://hub.docker.com/repository/docker/zx80/jmc-bench-podman) image.
It downloads the benchmark, and runs through docker-in-docker or podman-in-podman
[docker.io/zx80/jmc](https://hub.docker.com/repository/docker/zx80/jmc) for JMC runs and
[ghcr.io/sourcemeta/jsonschema](https://github.com/sourcemeta/jsonschema/pkgs/container/jsonschema)
for comparison using the Blaze CLI.

It is typically started on a large host with the
[`start_bench.sh` script](https://github.com/clairey-zx81/json-model/blob/main/tests/perf/start_bench.sh)
which will spawn the necessary containers:

```sh
JMC=latest JMC_OPTS="--predef --cc=clang" \
  nohup ./start_bench.sh latest -p 12 -l 1000 -r 5 -L -c &
# in the generated directory, look for the summary markdown and radar json files.
```

The main script options are:

- `-p PARA` parallelism (less that the number of available cores, default is _8_)
- `-l LOOP` loop iterations for performance average (at least _1000_, the default)
- `-r RUNS` number of runs (odd number, default is _3_)
- `-c` validate contents (default is _not_)

## Benchmarking Conditions

JSON schemas for the benchmark are translated to models based on `jsu compile`
from [JSON Schema Utils](https://github.com/zx80/json-schema-utils).
This is mostly an automatic conversion of the test schema to a model, but
for a few cases have a _native_ model which is used instead.
Depending on the selected options, the model may be stricter/more accurate than
the corresponding schema (eg automatic schema fixes such as missing types,
misplaced keywords or bad regex, or better native models), and induce small
differences in the validated results, in which case they are manually
validated and discussed.

- Performance elapsed times for each test are collected over a loop to compute
  an average and standard deviation.
  The repetition also intends to catch hidden costs such as JIT compilation, GC runs and
  lazy initializations, amortized over the loop and tests, typically _1,000,000_ validations
  for a _1000_ iteration loop over _1000_ test values.
- Several independent runs are performed to reduce host load effects.
- Compilation times and performance times are the _median_ encountered over the runs.
- Runs are usually performed in _fast_ mode: the rejection reasons are not collected,
  and the run stops as soon as possible.
- The benchmark presents relative comparison ratios to smooth out the wide range of
  collected performances (from 10 ns to over 300 µs for validating one test value).
- Within a benchmark case, the summary performance is the sum of all tests, which
  emphasize the weight of larger (in size and time) tests.

Note that performance figures **must** be taken with a pinch of salt, please consider
the following caveats, and others:

- Do you value latency or throuput or resource consumption? the answer is not so obvious,
  probably you should prefer a high throuput _if_ the latency is good enough, but these
  benchmark actually measure raw latency.
- Benchmark cases may or may not be representative of specific use cases,
  especially wrt schema/model and value sizes.
- The overall load on the test host can impact measures, as well as power control
  features which adjust the cpu frequency in real time, thus the frequency may be set
  explicitely, and effort are made to cap the load to limit its impact on measures.
- Relying on hyper-threading can reduce performance for simple one thread tasks,
  so it is often disabled.
- The measure overhead is estimated and deduced from the performance figures by default,
  which leads to potentially fuzzy results when testing very small values.
- Parsing is not taken into account:
  From a user perspective, the combined time for parsing or building, checking, and
  using or serializing makes more sense.
  From our tool perspective, it is built around external representations, and
  aims at being _inserted_ into existing code, without changing the underlying
  JSON libraries, so the validation is the only new overhead to consider.
  For other tools which force using their own representation (eg Blaze or Corvus C#)
  and may imply conversion costs, an end-to-end measure seems more appropriate.
- Compilers, libraries and other design and updates can have dramatic effects:
  for faster parsing, a library may use linked-list for properties, which means
  that retrieving a given property value will cost more than a library which uses
  a hash table which is more costly to build.
- Before version _16.0_, blaze does _not_ implement checking string values (eg dates, url…),
  so these checks may be disactivated (see _Contents_ in _Parameters_) for fairness,
  reducing the results significance.
- Blaze uses its own special-purpose JSON representation which include a precomputed
  custom hash for string comparisons, aleviating the need to actually compare strings
  in most cases.
- Blaze is a C++ library, if interfaced from another language, the cost of translating
  the JSON representation to this library should be taken into account;
  in contrast, jmc uses native JSON representations in the target ecosystem and generate
  validation code around it.
- Due to intrinsic limitations of the underlying libraries and the quality of models or schemas,
  some results may differ, mostly for good reasons: regex incompatibilities, stricter
  model definitions compared to lax schemas…
- It is unclear whether JIT optimizations (eg Java and JS) may work around the
  benchmarking loops and report undue very fast performances, eg on the GeoJSON case.
- Some execution environment (eg Java) take advantage of parallelism with threads (possibly
  for the garbage collector and JIT), which may or may not be a blessing: it can reduce
  the apparent latency (eg the gc runs in another thread) but have a detrimental overall
  effect on throughput and costs as more cpu ressources are spent on the same task.
- Test values are mostly valid, which is representative of a typical use case, but
  the tool accuracy should be asserted elsewhere with failing cases.

## Other Artifacts

[Sourcemeta](https://sourcemeta.com)
[JSON Schema Benchmark](https://github.com/sourcemeta-research/jsonschema-benchmark)
also provides
[benchmark artifacts](https://sourcemeta-research-jsonschema-benchmark.s3.eu-central-003.backblazeb2.com/latest/index.html)
from [github actions](https://github.com/sourcemeta-research/jsonschema-benchmark/actions)
which includes 63 JSON Schema validation tools/variants including our compiler with
C, JS and Python backends, using the `jsu compile` command only.

It should be noted that benchmarking conditions are quite different compared to our own:

1. The benchmark focusses on comparing JSON Schema implementations,
   whereas we focus on comparing JSON validators:
   For JSU/JMC, native models are ignored and only models converted from schemas are used.
2. Format assertions are removed before testing schemas, whereas we include them.
3. Three schemas (`krakend`, `stale` and `yamllint`) have been
   [edited](https://github.com/sourcemeta-research/jsonschema-benchmark/commit/ad109eb210c0939bd8393da28d8212f75c1c2d92),
   as a work around corner cases issues with `$ref` under version 7 and prior,
   thus do not conform to the initial official schemas:
   These schemas perform very few checks on the JSON test values, making it less significant.
4. Data collection is quite different:
   - There is no loop to compute an average performance, but an initial _cold_ one-shot measure,
     a warming phase loop (up to 1000 rounds, kept under 10 seconds) and a _hot_ one-shot measure:
     This tend to mask effects from occasional GC and JIT runs.
   - All tests for one schema are measured together: this reduces measure overheads,
     is less favorable to cache effects, and makes it impossible to investigate
     individual test figures.
5. The runs also measure parse times, which is an interesting comparison point because
   use cases really need json validation to be in the same order of magnitude than
   parsing.
6. Performance runs uses multiple dockers through github actions:
   Runners assigned to the job were not always homogeneous with older scripts, which
   resulted in unstable reports, but now seem to be identical.
