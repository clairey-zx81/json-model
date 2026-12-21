#! /bin/bash
#
# run jmc benchmark
#
# usage: $0 --help
#
# eg: $0 --par 12 --runs 5 --loop 1000 --jmc latest --jsc latest --env JMC_OPTS
#

START=$SECONDS

# expected by jmc and js-cli wrappers
export POD=${POD:-docker}
version="unknown"

# error handling
function err()
{
  local status=$1
  shift 1
  echo "$0" "[$version]" "$@" >&2
  exit $status
}

function usage()
{
  cat <<EOF
    $0 [-h] [-v] [-p 8] [-c 5] [-l 1000] [-T $TASK] [--jmc=latest] [--jsc=latest]
    Options and defaults:
     --help|-h: this help
     --debug|-d: set debugging messages
     --version|-v: show jmc version
     --id ID: benchmark identifier
     --container|-C POD: command (current is $POD)
     --parallel|-p N: benchmark parallelism, eg half available cores ($PARA)
     --loop|-l L: number of run iterations for performance figures ($LOOP)
     --runs|-r R: number of runs ($RUNS)
     --jmc=TAG: container tag for JSON Model Compiler container image ($JMC)
     --jsc=TAG: container tag for JSON Schema CLI (Blaze) container image ($JSC)
     --ajv=TAG: container tag for Ajv CLI (AJV) container image ($AJV)
     --corvus=TAG: container tag for Corvus CLI container image ($CORVUS)
     --content|-c: also check for value content (aka schema formats and model predefs)
     --no-content|-nc: do not check value content
     --collect: collect rejection reasons
     --no-collect: do not collect (default)
     --cap: reduce loop iterations for slow scripts (default)
     --no-cap: do not reduce loop iterations for slow scripts
     --env|-e VARS: environment variables to export to jmc container
     --task|-T TASK: comparisons to perform (B=blaze A=ajv C=corvus c=C s=JS v=Java/GSON y=Python l=Perl)
     --unshift|-u: unshift overhead estimation from measures
     --performance|-P TOOL: use this tool as a reference, overriding defaults
     --load|-L: reduce load by half for java tests
     --negs|-N: also run negative tests (once)
EOF
  exit 0
}

# script directory
script_dir=$(dirname $0)

# read version
version_file=$script_dir/.version
[ -f "$version_file" ] && read version < "$version_file"

# usual benchmark
DEFAULT_TASK="BCcvsy"

# defaults
PARA=8 LOOP=1000 RUNS=3 ID="benchmark" TASK=$DEFAULT_TASK
cap=1 debug= show_opts= show_opts_over= load= content= collect= run_opts= negs=
export JMC=latest JSC=latest AJV=latest CORVUS=latest JMC_ENV=$JMC_ENV

# get options
while [[ "$1" == -* ]] ; do
  opt=$1
  shift
  case $opt in
    -h|--help) usage ;;
    -v|--version)
      # NOTE expects "jmc" wrapper, depends on docker.io/zx80/jmc container image
      {
        jmc --version
        jmc exec jsu-compile --version
        jmc exec cc --version | head -1
        jmc exec clang --version | head -1
        jmc exec python --version | head -1
        jmc exec node --version | head -1
        jmc exec javac --version | head -1
        jmc exec perl -e 'print "Perl $^V\n"' | head -1
      } 2> /dev/null
      echo "$0 version: $version"
      exit 0
      ;;
    --id=*) ID=${opt#*=} ;;
    --id) ID=$1 ; shift ;;
    -d|--debug) debug=1 ;;
    # containers
    --container=*) POD=${opt#*=} ;;
    -C|--container) POD=$1 ; shift ;;
    --jmc) JMC=$1 ; shift ;;
    --jmc=*) JMC=${opt#*=} ;;
    --jsc) JSC=$1 ; shift ;;
    --jsc=*) JSC=${opt#*=} ;;
    --ajv) AJV=$1 ; shift ;;
    --ajv=*) AJV=${opt#*=} ;;
    --corvus) CORVUS=$1 ; shift ;;
    --corvus=*) CORVUS=${opt#*=} ;;
    --env=*) JMC_ENV+=" ${opt#*=}" ;;
    -e|--env) JMC_ENV+=" $1" ; shift ;;
    # parallelism management
    -L|--load) load=1 ;;
    -p|--para|--par|--parallel) PARA=$1 ; shift ;;
    --par=*|--para=*|--parallel=*) PARA=${opt#*=} ;;
    # benchmark scope
    --task=*) TASK=${opt#*=} ;;
    -T|--task) TASK=$1 ; shift ;;
    -l|--loop) LOOP=$1 ; shift ;;
    --loop=*) LOOP=${opt#*=} ;;
    -r|--runs) RUNS=$1 ; shift ;;
    --runs=*) RUNS=${opt#*=} ;;
    --cap) cap=1 ;;
    --no-cap) cap= ;;
    -N|--negs) negs=1 ; show_opts+=" --negs" ;;
    -nN|--no-negs) negs= ; show_opts+=" --no-negs" ;;
    # output
    -u|--unshift) show_opts+=" --unshift" ;;
    -c|--content) run_opts+=" --content" ; show_opts+=" --content" ; content=1 ;;
    -nc|--no-content) run_opts+=" --no-content" ; show_opts+=" --no-content" ; content= ;;
    --collect) run_opts+=" --collect"; collect=1 ;;
    --no-collect) run_opts+=" --no-collect"; collect= ;;
    --performance=*|--perf=*) show_opts_over+=" $opt" ;;
    -P|--perf|--performance) show_opts_over+=" $opt $1" ; shift ;;
    --) break ;;
    *) err 1 "unexpected option: $opt" ;;
  esac
done

[ $# -ne 0 ] && err 1 "$0 - unexpected arguments: $@"

# check option integer values
[ $PARA -ge 1 ] || err 1 "unexpected parallel value, must be >= 1: $PARA"
[ $LOOP -ge 1 ] || err 1 "unexpected loop value, must be >= 1: $LOOP"
[ $RUNS -ge 1 ] || err 1 "unexpected runs value, must be >= 1: $RUNS"

echo "# $$ benchmarking pod=$POD parallel=$PARA loop=$LOOP runs=$RUNS jmc=$JMC jsc=$JSC ajv=$AJV corvus=$CORVUS env=<$JMC_ENV> task=$TASK"

#
# PARA RUNS
#
started=0 running=0 stopped=0 processes=""

function do_start()
{
  echo "# starting: $@"
  "$@" &
  processes="$processes $! "
  echo "# started: $!"
  let started+=1 running+=1
}

# wait until load is below argument or zero
function do_wait()
{
  local loaded=${1:-0}
  while [ $running -ge $loaded ] ; do
    echo "# waiting on $processes"
    wait -n -p stopped_pid
    # NOTE ps counting does not seem very reliable
    echo "# stopped: $stopped_pid"
    processes=${processes/ $stopped_pid /}
    let running-=1 stopped+=1
    [ $running -eq 0 ] && return
  done
}

function do_status()
{
  echo "# $SECONDS status:" \
       "started=$started stopped=$stopped running=$running" \
       "processes=$processes"
}

trap do_status SIGUSR1

#
# SANITY COMMANDS, SCRIPTS AND FILES
#
echo "# sanity check"
for cmd in git $POD jq id basename grep egrep sed wc gron /bin/bash /usr/bin/time ; do
  type $cmd || err 2 "command not found: $cmd"
done

for f in tmp perf.db ; do
  test -e $f && err 3 "unexpected dir/file: $f"
done

export JMC_BENCH_DEBUG=$debug
export PATH=$script_dir:$PATH

for cmd in run.sh jmc js-cli ajv-cli corvus-cli \
    run-to-csv.py compile-to-csv.sh res-to-csv.py src-to-csv.py report.py radar.py ; do
  type $cmd || err 5 "script $cmd not found"
done

if [ "$debug" ] ; then
  echo "## raw docker commands"
  jmc echo --version
  js-cli echo --version
fi

echo "## started $(( $SECONDS - $START ))"
START=$SECONDS

#
# SETUP
#

if [ "$POD_PULL" = "1" ] ; then
  echo "# pulling $POD images"
  for img in \
        docker.io/zx80/jmc:$JMC \
        ghcr.io/sourcemeta/jsonschema:$JSC \
        docker.io/zx80/corvus-cli:$CORVUS \
        docker.io/zx80/ajv-cli:$AJV ;
  do
    $POD pull $img || err 4 "cannot $POD pull $img"
  done
else
  echo "# using $POD images"
fi

if [ -d jsb ] ; then
  echo "# reusing existing jsb directory"
  echo "## jmc forwarding: $JMC_POD_OPTS"
  echo "## js-cli forwarding: $JSC_POD_OPTS"
else
  echo "# cloning jsb repos"
  git clone https://github.com/sourcemeta-research/jsonschema-benchmark.git jsb || err 4 "git clone failed (jsb)"
fi

echo "# directory setup"
# NOTE check that jmc CLASSPATH is consistent OR "java path/to/file.java"
mkdir tmp || err 4 "mkdir tmp failed"

let run=$RUNS
while let run-- ; do
  mkdir tmp/$run || err 4 "mkdir tmp/$run failed"
done

if [ "$negs" ] ; then
  mkdir tmp/n || err 4 "mkdir tmp/n failed"
fi

#
# RUN (hundreds of parallel tasks with default settings)
#
# slowest first
# TODO add sql?
tasks=""
[[ $TASK =~ l ]] && tasks+=" jmc-pl"
[[ $TASK =~ y ]] && tasks+=" jmc-py"
[[ $TASK =~ A ]] && tasks+=" ajv"
[[ $TASK =~ s ]] && tasks+=" jmc-js"
[[ $TASK =~ [v123] ]] && tasks+=" jmc-java"
[[ $TASK =~ B ]] && tasks+=" blaze" show_opts+=" --performance=blaze --no-best"
[[ $TASK =~ C ]] && tasks+=" corvus"
[[ $TASK =~ c ]] && tasks+=" jmc-c"

# standard comparison: include both blaze and some jmc
[[ $TASK =~ B && $TASK =~ [cv123syl] ]] && show_opts+=" --standard"

# tell report about tools to include
show_opts+=" --tools=$TASK"

# option overrides
show_opts+=$show_opts_over

# default is to try with all java json libs
export JMC_JAVA_LIBS=""
[[ $TASK =~ [v1] ]] && JMC_JAVA_LIBS=" GSON"
[[ $TASK =~ 2 ]] && JMC_JAVA_LIBS+=" Jackson"
[[ $TASK =~ 3 ]] && JMC_JAVA_LIBS+=" JSONP"

echo "## setup done $(( $SECONDS - $START ))"
START=$SECONDS

echo "# validation runs (include at least one compilation each)"

function do_spawn()
{
  local trg=$1 run=$2 loop=$3 dir=$4
  shift 4
  # forward target as a label to underlying jmc/*-cli command
  JMC_POD_OPTS="$JMC_POD_OPTS --label $trg" \
  JSC_POD_OPTS="$JSC_POD_OPTS --label $trg" \
  AJV_POD_OPTS="$AJV_POD_OPTS --label $trg" \
  CORVUS_POD_OPTS="$CORVUS_POD_OPTS --label $trg" \
    do_start run.sh -l $loop -t all $run_opts "$@" tmp/$run/ $trg $dir
}

for trg in $tasks ; do
  let run=$RUNS
  while let run-- ; do
    for dir in jsb/schemas/* ; do
      # time adjustment for slow runs
      if [[ "$cap" && $trg = "jmc-py" ]] ; then
        loop=$(( $LOOP / 10 ))
      elif [[ "$cap" && $trg = "jmc-pl" ]] ; then
        loop=$(( $LOOP / 50 ))
      else
        loop=$LOOP
      fi
      # adjust load for java
      if [ "$load" ] ; then
        # do we have some java?
        n_java=$($POD ps --filter label=jmc-java --format json | wc -l)
        if [ "$trg" = "jmc-java" -o $n_java -ge 1 ] ; then
          para=$(( $PARA / 2 ))
        else
          para=$PARA
        fi
      else
        para=$PARA
      fi
      # run task
      do_wait $para
      do_spawn $trg $run $loop $dir
      # negatives on last
      if [ "$negs" -a $run -eq 0 ] ; then
        do_wait $para
        do_spawn $trg n $loop $dir -T negatives.jsonl
      fi
    done
  done
done

do_wait 0

echo "## validation done $(( $SECONDS - $START ))"

#
# DATA
#
echo "# extracting data..."

START=$SECONDS
compile-to-csv.sh tmp/[0-9]*/*_compile.csv > compile.csv
echo "## compilation times $(( $SECONDS - $START ))"

START=$SECONDS
run-to-csv.py tmp/[0-9]*/*.out > perf.csv
echo "## run times $(( $SECONDS - $START ))"

START=$SECONDS
res-to-csv.py tmp/[0-9]*/*.out > result.csv
if [ "$negs" ] ; then
  res-to-csv.py tmp/n/*.out > negs.csv
fi
echo "## result counts $(( $SECONDS - $START ))"

START=$SECONDS
shopt -s nullglob
src-to-csv.py tmp/0/*.{c,java,js,pl,py,model.json} > sources.csv
echo "## source summary $(( $SECONDS - $START ))"

START=$SECONDS

# generate case csv
touch cases.csv casevalues.csv casenvalues.csv

for dir in jsb/schemas/* ; do
  [ -d "$dir" ] || continue
  name=$(basename $dir)

  # full schema locs
  ssize=$(jq < $dir/schema.json | wc -l)

  # locs without documentation stuff, may be approximated
  nsize=$(
    gron $dir/schema.json |
    egrep -v '(\$comment|description|title|default|deprecated|readOnly|writeOnly|examples) = ' |
    wc -l
  )

  # model locs
  msize=$(jq < tmp/0/${name}.model.json | wc -l)

  # pos and neg values
  ptests=$(wc -l < $dir/instances.jsonl)
  ntests=0
  [ -e $dir/negatives.jsonl ] && ntests=$(wc -l < $dir/negatives.jsonl)

  # case name, schema size, normalized schema size, model size, # pos tests, # neg tests
  echo "$name,$ssize,$nsize,$msize,$ptests,$ntests"

  # all cases stats
  jsonl2csv.py $name $dir/instances.jsonl >> casevalues.csv
  [ -e $dir/negatives.jsonl ] && jsonl2csv.py $name $dir/negatives.jsonl >> casenvalues.csv
done > cases.csv

echo "## case stats $(( $SECONDS - $START ))"

#
# CPU DATA
#
START=$SECONDS

# collect cpu data
cpu_model=$(lscpu --parse=MODELNAME | sed -e "/^#/d" | sort -u)
cpu_count=$(lscpu --extended=CPU | sed 1d | wc -l)
core_count=$(lscpu --parse=SOCKET,CORE | sed -e "/^#/d" | sort -u | wc -l)

cpu=/sys/devices/system/cpu
read cur_freq < $cpu/cpu0/cpufreq/scaling_cur_freq
read min_freq < $cpu/cpu0/cpufreq/scaling_min_freq
read max_freq < $cpu/cpu0/cpufreq/scaling_max_freq
read hyper_threading < $cpu/smt/active

# show convenient unit for data in K
function unit()
{
  local perf=${1%?????}  # in 100M
  local giga=${perf%?}
  local frac=${perf#$giga}
  echo "${giga}.${frac}G"
}

# frequency display depends on current conditions
if [ $min_freq -eq $max_freq ] ; then
  # TODO check that $cur_freq is indeed set as expected
  frequency="$(unit $min_freq)Hz (HT=$hyper_threading)"
else
  frequency="$(unit $cur_freq)Hz ($(unit $min_freq)Hz-$(unit $max_freq)Hz, HT=$hyper_threading)"
fi

#
# REPORT
#
REPORT_START=$SECONDS

function pod_id()
{
  $POD inspect --format="{{.Id}}" "$1" | cut -d: -f2 | cut -c -8
}

version_file=$(dirname $0)/.version
if [ -f "$version_file" ] ; then
  read version < "$version_file"
else
  version="unknown"
fi

overhead="removed"
[[ "$show_opts" == *--unshift* ]] && overhead="kept"

debug_status="no"
[ "$debug" ] && debug_status="yes"

if [ "$content" ] ; then
  content_status="yes (JSON Schema formats, JSON Model predefs)"
else
  content_status="no (values' contents is not cheched)"
fi

if [ "$collect" ] ; then
  collect_status="yes (collect rejection reasons)"
else
  collect_status="no (fast mode, do not collect rejection reasons)"
fi

fix_status="yes, models may correct some schema deficiencies"
[[ "$JSU_OPTS" == *--no-fix* ]] && \
    let show_opts+=" --no-fix" fix_status="no, models are compatible with (buggy) schemas"

cap_status="no"
[ "$cap" ] && cap_status="yes"

# JSON Schema Benchmark stuff
jsb_hash=$(GIT_DIR=./jsb/.git git rev-parse --short=8 HEAD)
jsb_npos=$(cat jsb/schemas/*/instances.jsonl | wc -l)
jsb_nneg=$(cat jsb/schemas/*/negatives.jsonl | wc -l)

cat <<EOF > "$ID.md"
# JMC Benchmark Artifact

For each test case, a radar of the **relative speed** performance of each tool,
the higher the better, **1.00** is best. Fully non working case(s) removed, if any.
Cases are sorted per decreasing performance of the fastest tools.
The radar is adjusted dynamically wrt the fastest _visible_ tool, click to select
or deselect tools for easier comparisons.

<div class="chart-container" style="position: relative; width: 70vw; height: 50vh;">
  <canvas id="PerformanceRadar"></canvas>
</div>
<script>showRadar("PerformanceRadar", "/benchmarks/$ID.json")</script>

## Description

- **id:** $ID
- **now:** $(date)
- **host:** $(hostname)
- **cpu model:** $cpu_model
- **cpu count:** $cpu_count ($core_count cores)
- **cpu freq:** $frequency
- **docker version:** $(docker --version | cut -d' ' -f 3-)
- **jmc version:** $(jmc --version)
- **jsu version:** $(jmc exec jsu-compile --version)
- **jsonschema-benchmark version:** $jsb_hash ($jsb_npos real positive values, $jsb_nneg synthetic negative values)
- **benchmark script version:** $version
EOF

# per-backend versions
{
  [[ $TASK =~ B ]] && echo "- **jsonschema-cli version:** $(js-cli --version)"
  [[ $TASK =~ A ]] && echo "- **ajv-cli version:** $(ajv-cli --version)"
  [[ $TASK =~ C ]] && echo "- **corvus-cli version:** $(corvus-cli --version)"

  if [[ $TASK =~ c ]] ; then
    # extract compiler from options if needed
    if [[ "$JMC_OPTS" =~ '--cc=' ]] ; then
      cc=${JMC_OPTS#*--cc=}
      cc=${cc%% *}
    else
      cc=cc
    fi
    echo "- **${cc%%-*} version:** $(jmc exec $cc --version|head -1)"
  fi

  [[ $TASK =~ y ]] && echo "- **python version:** $(jmc exec python --version|head -1)"
  if [[ $TASK =~ s ]] ; then
    if [[ "$JMC_OPTS" == *--js-runtime=bun* ]] ; then
      echo "- **bun version:** $(jmc exec bun --version|head -1)"
    elif [[ "$JMC_OPTS" == *--js-runtime=node* ]] ; then
      echo "- **node version:** $(jmc exec node --version|head -1)"
    else  # default is node
      echo "- **node version:** $(jmc exec node --version|head -1)"
    fi
  fi
  [[ $TASK =~ [v123] ]] && echo "- **javac version:** $(jmc exec javac --version|head -1)"
  [[ $TASK =~ l ]] && echo "- **perl version:** $(jmc exec perl -e 'print "$^V\n"'|head -1)"
} >> "$ID.md"

cat <<EOF >> "$ID.md"
- **duration:** $SECONDS seconds (about $(( ( $SECONDS + 30 ) / 60 )) minutes)

## Run Parameters

- **container command:** $POD
EOF

# per-container versions
{
  [ "$CONTAINER_NAME" ] && {
    # jmc-bench image info (assuming docker-in-docker)
    # NOTE the usual $(hostname) trick does not work when launched with --hostname
    current_img=$($POD inspect --format '{{.Config.Image}}' "${CONTAINER_NAME}")
    current_tag=${current_img##*:}
    echo "- **jmc-bench container version:** $current_tag ($(pod_id $current_img))"
  }
  # sub containers
  [[ $TASK =~ [cv123syl] ]] && echo "- **jmc container version:** $JMC ($(pod_id docker.io/zx80/jmc:$JMC))"
  [[ $TASK =~ B ]] && echo "- **jsc container version:** $JSC ($(pod_id ghcr.io/sourcemeta/jsonschema:$JSC))"
  [[ $TASK =~ A ]] && echo "- **ajv container version:** $AJV ($(pod_id docker.io/zx80/ajv-cli:$AJV))"
  [[ $TASK =~ C ]] && echo "- **corvus container version:** $CORVUS ($(pod_id docker.io/zx80/corvus-cli:$CORVUS))"
} >> "$ID.md"

cat <<EOF >> "$ID.md"
- **benchmark parallelism:** $PARA
- **number of runs:** $RUNS
- **number of test iterations:** $LOOP
- **cap:** $cap_status (whether to reduce iterations for slow script runs)
- **overhead:** $overhead (measure overhead estimations may be removed from execution times)
- **debug:** $debug_status
- **tasks:** $tasks
- **content:** $content_status
- **collect:** $collect_status
- **fix:** $fix_status
- **report:** \`$show_opts\`
- **exported environment variables:** \`$JMC_ENV\`
$(for var in $JMC_ENV ; do echo "  - \`$var\`: \`${!var}\`" ; done)
EOF

echo "## report head $(( $SECONDS - $REPORT_START ))"

# generate markdown tables
START=$SECONDS
report.py $show_opts >> "$ID.md"
echo "## report tables $(( $SECONDS - $START ))"
echo "## report generation $(( $SECONDS - $REPORT_START ))"

# generate radar chart data
START=$SECONDS
radar.py > "$ID.json"
echo "## radar generation $(( $SECONDS - $START ))"

#
# DONE
#
echo "# $$ benchmarking done after $SECONDS"
