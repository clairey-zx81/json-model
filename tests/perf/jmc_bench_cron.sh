#! /bin/bash
#
# run performance script from cron
#
# NOTE running cron script is a manual copy on calcutta

#
# Bench setup
#
# use latest performance scripts
PERF=$HOME/dev/json-model/tests/perf

# git working directory for json-model publication and docker build
WORK=$HOME/dev/cron-json-model

# directory for performance benchmark runs
TARGET=$HOME/perf

# NOTE the jsonschema-benchmark directory is currently maintained manually
export JSB_DIR="$TARGET/jsb_dir"

#
# Environment passed to the benchmarking script:
#
# - PARA: bench parallelism (12)
# - LOOP: bench iterations (1000)
# - RUNS: number of runs (7)
# - JMC: docker tag for jmc image (latest)
# - JMC_BENCH: docker tag for jmc-bench image (latest)
# - SBC: docker tag for sourcemeta blaze cli (latest)
# - CORVUS: docker tag for corvus-cli bench image (latest)
#
# benchmarking parameters
export PARA=${PARA:-12}
export LOOP=${LOOP:-1000}
export RUNS=${RUNS:-5}

# docker tags
export JMC=${JMC:-latest}
export JMC_BENCH=${JMC_BENCH:-latest}
export SBC=${SBC:-latest}
export CORVUS=${CORVUS:-latest}

# docker images
SBC_IMG=ghcr.io/sourcemeta/jsonschema:$SBC
JMC_IMG=docker.io/zx80/jmc:$JMC
BENCH_IMG=docker.io/zx80/jmc-bench-docker:$JMC_BENCH
CORVUS_IMG=docker.io/zx80/corvus-cli:$CORVUS

# setup standard run
# KO clang-22
export JMC_OPTS="--single-line-regex --cc=clang --precompiled --short-version"
# defaults are the next one with 2 exceptions
# export JSU_OPTS="--id --fix --no-strict"
# export JSU_OPTS="--id --no-fix --no-strict"
# export JSU_OPTS="--no-id --no-fix --no-strict"
export POD_PULL=0  # do not pull images again!

# update PATH?
# export PATH=$HOME/bin:$PATH

function msg()
{
  echo "[bench] $SECONDS $@" >&2
}

function err()
{
  local status=$1
  shift 1
  msg "$@"
  exit $status
}

function usage()
{
  cat <<EOF
Usage: $0 [ script options... ] [ -- benchmark options... ]
  Miscellaneous:
    -h: this help
  Operations:
    -b/-nb: build external images (no)
    -c/-nc: check for new versions and run if any (yes)
    -f/-nf: force run (no)
    -p/-np: publish to git repos (yes)
    -i id/-ni: use existing benchmark id (auto)
  Parameters:
    -L/--loop 1000: number of iterations
    -P/--para 12: bench parallelism
    -R/--runs 5: number of runs
  Directories:
    --target-dir TD: where to generate the benchmark output
    --perf-dir PD: where to find benchmark scripts
    --work-dir WD: where to find jmc working directory
    --jsb-dir JD: where to find jsonschema benchmark working directory
EOF
}

function dns()
{
  local name=$1
  for n in 1 2 3 4 5 ; do
    host "$name" && return 0
    sleep 1
  done
  msg "dns $host failed"
  return 1
}

msg "starting at $(date)"

# option management
check=1 run= publish= no_publish= build=

while [[ $1 == -* ]] ; do
  opt=$1
  shift
  case $opt in
    --help|-h) usage ; exit 0 ;;
    # operations
    --check|-c) check=1 ;;
    --no-check|-nc) check= ;;
    --force|-f) run=1 ;;
    --no-force|-nf) run= ;;
    --publish|-p) publish=1 no_publish= ;;
    --no-publish|-np) no_publish=1 ;;
    --id|-i) bench_id=$1 ; shift ;;
    --id=*) bench_id=${opt#*=} ;;
    --no-id|-ni) bench_id= ;;
    --build|-b) build=1 ;;
    --no-build|-nb) build= ;;
    # parameters may override env vars
    --loop|-L) LOOP=$1 ; shift ;;
    --loop=*) LOOP=${opt#*=} ;;
    --runs|-R) RUNS=$1 ; shift ;;
    --runs=*) RUNS=${opt#*=} ;;
    --para|-P) PARA=$1 ; shift ;;
    --para=*) PARA=${opt#*=} ;;
    # directories
    --target-dir|-TD) TARGET=$1 ; shift ;;
    --target-dir=*) TARGET=${opt#*=} ;;
    --work-dir|-WD) WORK=$1 ; shift ;;
    --work-dir=*) WORK=${opt#*=} ;;
    --perf-dir|-PD) PERF=$1 ; shift ;;
    --perf-dir=*) PERF=${opt#*=} ;;
    --jsb-dir|-JD) JSB_DIR=$1 ; shift ;;
    --jsb-dir=*) JSB_DIR=${opt#*=} ;;
    # done
    --) break ;;
    -*) usage ; err 1 "unexpected option: $opt" ;;
  esac
done

msg "buid=$build check=$check force=$force publish=$publish"

# where to store latest run versions
VERSION=$TARGET/.bench_version

#
# sanity checks
#

msg "sanitizing"

for dir in $PERF $TARGET $JSB_DIR ; do
  test -d $dir || err 2 "missing source directory: $dir"
done

test -x $PERF/start_bench.sh || err 3 "missing executable: $PERF/start_bench.sh"

if [ ! "$no_publish" ] ; then
  test -d $WORK || err 2 "missing working directory: $WORK"
fi

for cmd in docker git make ; do
  type $cmd > /dev/null 2>&1 || err 3 "missing command: $cmd"
done

# work around occasional dns issues
for name in \
    github.com ghcr.io docker.io mcr.microsoft.com archive.ubuntu.com security.ubuntu.com ; do
  dns $name
done

#
# build external images
#
if [ "$build" ] ; then
  msg "building"
  # set venv for "jmc"
  [ -d $WORK/venv ] && source $WORK/venv/bin/activate
  # WORK_PERF=$WORK/tests/perf
  WORK_PERF=$PERF
  # get updates
  docker pull mcr.microsoft.com/dotnet/sdk:11.0-aot
  # force rebuild
  make -C "$WORK_PERF" clean || err 6 "cannot clean for corvus build"
  make -C "$WORK_PERF" corvus.build || err 6 "cannot build corvus image"
  # make -C "$WORK_PERF" corvus.push || err 6 "cannot push corvus image"
  msg "Corvus: $($WORK_PERF/corvus-cli --version)"
else
  msg "no build"
fi

#
# move to target directory
#
if [ "$check" -o "$run" ] ; then
  cd $TARGET || err 5 "cannot cd to: $TARGET"
fi

#
# check for new versions
#
if [ "$check" ] ; then
  msg "checking"

  docker pull $SBC_IMG || err 6 "cannot docker pull: $SBC_IMG"
  docker pull $JMC_IMG || err 6 "cannot docker pull: $JMC_IMG"
  [ "$build" ] || docker pull $CORVUS_IMG || err 6 "cannot docker pull: $CORVUS_IMG"
  docker pull $BENCH_IMG || err 6 "cannot docker pull: $JMC_BENCH_IMG"

  docker run --rm --name sbc_version_$$ $SBC_IMG --version > $VERSION.sbc.tmp || err 7 "error getting version: $SBC_IMG"
  docker run --rm --name jmc_version_$$ --entrypoint jsu-compile $JMC_IMG --version > $VERSION.jmc.tmp || err 7 "error getting version: $JMC_IMG"
  docker run --rm --name corvus_version_$$ $CORVUS_IMG --version > $VERSION.corvus.tmp || err 7 "error getting version: $CORVUS_IMG"
  git -C "$JSB_DIR" rev-parse HEAD > $VERSION.jsb.tmp || err 7 "error getting git version: $JSB_DIR"

  # run if versions differ (but skip jsonschema benchmark)
  for tool in jmc sbc corvus ; do
    if ! cmp -s $VERSION.$tool $VERSION.$tool.tmp ; then
      msg "$tool changed, running"
      run=1
    fi
  done
else
  msg "no check"
fi

#
# run default bench if required
#
if [ "$run" ] ; then
  msg "running"

  if [ ! "$bench_id" ] ; then
    # generate unique bench id
    let count=0 now=$(date +%Y%m%d)
    while true ; do
      bench_id=$(printf "$now%02x" $count)
      [ ! -e $bench_id ] && break
      let count+=1
      [ $count -eq 256 ] && err 8 "cannot find bench directory name"
    done
  else
    echo "using bench_id: $bench_id"
  fi

  $PERF/calcutta.sh on
  $PERF/start_bench.sh $JMC_BENCH $bench_id -p $PARA -l $LOOP -r $RUNS -L -c "$@"
  $PERF/calcutta.sh off

  # test generated directory
  test -d $bench_id || err 9 "missing bench directory: $bench_id"
  for file in $bench_id/$bench_id.md $bench_id/$bench_id.json ; do
    test -f $file || err 9 "missing generated file: $file"
  done

  # check minimal sizes to ensure success
  msize=$(stat --format "%s" $bench_id/$bench_id.md)
  [ "$msize" -ge 8192 ] || err 9 "small generated file: $bench_id.md"

  jsize=$(stat --format "%s" $bench_id/$bench_id.json)
  [ "$jsize" -ge 4096 ] || err 9 "small generated file: $bench_id.json"

  # record benchmark version
  if [ "$check" ] ; then
    for tool in sbc corvus jmc jsb ; do
      cp $VERSION.$tool $VERSION.$tool.old
      cp $VERSION.$tool.tmp $VERSION.$tool
      rm -f $VERSION.$tool.tmp
    done
  fi

  # switch publish unless disabled
  [ "$no_publish" ] || publish=1
else
  msg "no run"
fi

#
# publish (new) artifact on the "post" branch
#
if [ "$publish" ] ; then
  msg "publishing"

  [ "$bench_id" ] || err 12 "missing bench id for publish"

  cd $WORK || err 10 "cannot cd to: $WORK"

  # just in case because the initial resolution was 30 minutes ago
  dns github.com

  # should be auth'ed with a github PAT
  git checkout post || err 11 "cannot git checkout post"
  git pull || err 11 "cannot git pull"
  git submodule update || err 11 "cannot git submodule update"

  cp $TARGET/$bench_id/$bench_id.{json,md} $WORK/site/benchmarks/ || err 11 "cannot cp artifact files"
  git add site/benchmarks/$bench_id.* || err 11 "cannot git add artifacts"

  # versions
  read jmc_v < $VERSION.jmc
  read jsb_v < $VERSION.jsb
  read sbc_v < $VERSION.sbc
  read corvus_v < $VERSION.corvus

  msg="add artifact $bench_id from cron job

jsu is $jmc_v, blaze is $sbc_v, corvus is $corvus_v.
jsonschema-benchmark is $jsb_v."

  git commit -m "$msg" || err 11 "cannot git commit artifact"
  git push || err 11 "cannot git push"
else
  msg "no publish"
fi

msg "done"
