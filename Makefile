SHELL   = /bin/bash
.ONESHELL:

#
# SETUP DEV ENVIRONMENT
#

MODULE  = json_model
TMP =   /dev/shm

ifndef PYTHON
PYTHON  = python
endif

venv: venv/.init

venv/.init:
	$(PYTHON) -m venv --prompt "ve" venv
	source venv/bin/activate
	pip install -U pip
	pip install -e .
	touch $@

venv/.dev: venv/.init
	pip install -e .[dev]
	[ -d ../json-schema-utils ] && pip install -e ../json-schema-utils
	touch $@

venv/.dist: venv/.dev
	pip install -e .[dist]
	touch $@

.PHONY: dev
dev: dev.py dev.js dev.java dev.c

.PHONY: dev.py
dev.py: venv/.dev

.PHONY: dev.c
dev.c:
	$(MAKE) -C json_model/runtime/c compile

.PHONY: dev.js
dev.js: node_modules

node_modules:
	npm install

# FIXME get jar dependencies? rely on mvn?
.PHONY: dev.java
dev.java:
	$(MAKE) -C json_model/runtime/java mvn.jar mvn.deps

#
# CLEANUP
#

.PHONY: clean
clean: clean.site
	$(RM) *~ jmc.1
	$(MAKE) -C tests clean

.PHONY: clean.js
clean.js:
	$(RM) package-lock.json
	$(RM) -r node_modules

.PHONY: clean.site
clean.site:
	$(RM) site/models.json site/JMC.md site/ABOUT.md site/BENCH.md .about.md
	$(RM) -r _site

.PHONY: clean.py
clean.py:
	$(RM) -r .pytest_cache .ruff_cache dist venv *.egg-info *.dist-info build
	find . -type d -name __pycache__ | xargs $(RM) -r

.PHONY: clean.c
clean.c:
	$(MAKE) -C json_model/runtime/c clean

.PHONY: clean.dev
clean.dev: clean clean.js clean.site clean.py clean.c
	$(MAKE) -C json_model/runtime clean

#
# CHECK
#

.PHONY: check.src
check.src: check.ruff check.pyright

.PHONY: check
check: check.src check.tests

IGNORE  = E121,E125,E128,E131,E201,E202,E226,E227,E251,E302,E702,W504,F841

.PHONY: check.flake8
check.flake8: dev
	source venv/bin/activate
	flake8 --ignore=$(IGNORE) --max-line-length=100 json_model

.PHONY: check.ruff
check.ruff: dev
	source venv/bin/activate
	ruff check json_model

.PHONY: check.pyright
check.pyright: dev
	source venv/bin/activate
	pyright json_model

.PHONY: check.tests
check.tests: dev
	source venv/bin/activate
	$(MAKE) -C tests check

.PHONY: check.sanity
check.sanity: venv/.dev
	source venv/bin/activate
	# test directory, model and value
	tmp="$(TMP)/$${USER}/sanity"
	mkdir -p $${tmp} || exit 1
	echo "null" > $${tmp}/null.model.json
	echo '"=42"' > $${tmp}/42.model.json
	echo '""' > $${tmp}/str.model.json
	echo -en "null\n42\n\"hello world!\"" > $${tmp}/values.jsonl
	# compilation
	jmc --version || exit 2
	jmc -o $${tmp}/null.py $${tmp}/null.model.json || exit 2
	jmc -o $${tmp}/42.py $${tmp}/42.model.json || exit 2
	jmc -o $${tmp}/str.py $${tmp}/str.model.json || exit 2
	# validation
	$${tmp}/null.py --version || exit 3
	$${tmp}/null.py --jsonl -T 10 --parse $${tmp}/values.jsonl || exit 3
	$${tmp}/42.py --jsonl -T 10 --parse $${tmp}/values.jsonl || exit 3
	$${tmp}/str.py --jsonl -T 10 --parse $${tmp}/values.jsonl || exit 3
	# keep temporary directory…

#
# Docsify Web Site: https://json-model.org/
#
# ignore _*.model.json files
#
site/models.json: $(wildcard models/[a-z]*.model.json)
	{
	  first=1
	  echo "["
	  for model in $^ ; do
	    [ "$$first" ] && first= || echo ","
	    jq "{title: .\"#\", doc: .\"#.doc\", model: \"$${model}\"}" $${model}
	  done
	  echo "]"
	} | jq 'map(if .doc == null then del(.doc) else . end)' > $@

# pod2markdown: libpod-markdown-perl
site/JMC.md: json_model/data/jmc.pod
	pod2markdown $< > $@

site/BENCH.md: ./bench.sh
	./$< > $@

# generate twice to include the about page in the counts
site/ABOUT.md: ./about.sh site/JMC.md site/BENCH.md
	./$< > $@
	./$< > .about.md
	mv .about.md $@

jmc.1: json_model/data/jmc.pod dev
	source venv/bin/activate
	version=$$(jmc --version)
	year=$$(date +%Y)
	pod2man $< | sed "s/^\.TH JMC 1.*/.TH JMC 1 $$year \"v$$version\" \"User Documentation\"/" > $@

.PHONY: build.site
build.site: site/models.json site/JMC.md site/ABOUT.md site/BENCH.md

_site: build.site
	cp -rL site _site
	find _site -type d -print | xargs chmod a+rx
	find _site -type f -print | xargs chmod a+r

.PHONY: www
www: build.site
	# http://localhost:3000
	cd site && $(PYTHON) -m http.server 3000

#
# PUBLICATION
#
# SITE and SITEPATH are out of the git repository
-include local.mk

.PHONY: publish.site
publish.site: build.site
	# NOTE --delete: no, keep old benchmark pages archive on the site for now
	rsync -avL --progress ./site/. $(SITE):$(SITEPATH)/.
	ssh $(SITE) chmod a+rx $(SITEPATH) $(SITEPATH)/models $(SITEPATH)/benchmarks
	ssh $(SITE) chmod a+r $(SITEPATH)/* $(SITEPATH)/models/* $(SITEPATH)/benchmarks/*

.PHONY: publish.py
publish.py: venv/.dist
	branch=$$(git rev-parse --abbrev-ref HEAD)
	[ "$${branch}" = "main" ] || {
	  echo "# publish on branch main, not $${branch}"
	  exit 1
	}
	source venv/bin/activate
	python -m build
	twine check dist/*
	echo "# twine upload dist/*"

.PHONY: publish.container
publish.container:
	$(MAKE) -C container pod.push

RT.dir  = ./json_model/runtime

.PHONY: publish.sql
publish.sql:
	$(MAKE) -C $(RT.dir) json_model.tgz
	# upload to https://manager.pgxn.org/

.PHONY: publish.perl
publish.perl:
	perl $(RT.dir)/pl/Makefile.PL
	$(MAKE) -C $(RT.dir)/pl dist
	## cpan-upload -u ZXHZ $(RT.dir)/pl/JSON-JsonModel-<version>.tar.gz
	# web: https://pause.perl.org/ + ZXHZ auth + upload file
	# $(MAKE) -C $(RT.dir)/pl clean
	# $(RM) $(RT.dir)/pl/Makefile.old

.PHONY: publish.js
publish.js: dev.js
	npm publish --dry-run $(RT.dir)/js
	echo npm publish --access public --tag latest $(RT.dir)/js

.PHONY: publish.java
publish.java: dev.java
	$(MAKE) -C $(RT.dir)/java zip
	# see https://central.sonatype.org/publish/requirements/
	# upload zip on https://central.sonatype.com/publishing as org.json-model:json-model:VERSION
