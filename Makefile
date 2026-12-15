.DEFAULT_GOAL := help

# SITES
#
# Most actions here apply to one of three sites, so the site is named as a word of
# its own: `make build home`, `make serve travel`, `make deploy home travel`.
#
# make has no arguments, only goals, so `home`, `travel` and `books` are real targets
# that do nothing on their own. Each action reads the goal list to see which
# sites were named. Naming several runs the action once for each.
#
# Naming none means `home`, which is what `make build` always did.
SITES := home travel books
SELECTED := $(filter $(SITES),$(MAKECMDGOALS))
ifeq ($(SELECTED),)
SELECTED := home
endif

# A goal make does not recognise must stop everything, before any recipe runs.
#
# Without this, a misremembered site name is silently ignored: SELECTED falls
# back to home, the action runs against the wrong site, and only afterwards does
# make complain that it has no rule for the name. `make bust-cache main` really
# did invalidate mcknight.io and then report a failure, which is the worst
# possible order for those two events.
#
# The list of valid goals is scraped from this file, so it cannot fall out of
# step with the targets below. `$(error)` fires while make is still reading the
# Makefile, which is what puts it in front of the action rather than behind it.
KNOWN_GOALS := $(SITES) \
	$(shell grep -oE '^[a-zA-Z_][a-zA-Z0-9_-]*:' $(firstword $(MAKEFILE_LIST)) | tr -d ':' | sort -u)
# PAGES: with bust-cache among the goals, every other word that is neither a
# site nor a target names a page of the site, as a site is named:
# `make bust-cache experience`, `make bust-cache travel trips`. Anywhere else such
# a word is still a stray, and stops everything.
ifneq ($(filter bust-cache,$(MAKECMDGOALS)),)
PAGES := $(filter-out $(KNOWN_GOALS),$(MAKECMDGOALS))
endif
# Pattern targets (help-<topic>, resume-<name>, all-resumes-<name>) are known by their prefix.
STRAY_GOALS := $(filter-out $(KNOWN_GOALS) $(PAGES) help-% resume-% all-resumes-%,$(MAKECMDGOALS))

ifneq ($(STRAY_GOALS),)
$(error No such target or site: $(STRAY_GOALS). Sites are: $(SITES). Run `make help`)
endif

.PHONY: $(SITES)
$(SITES):
	@if [ "$(words $(MAKECMDGOALS))" = "1" ]; then \
		echo "\"$@\" names a site, not an action. Pair it with one:"; \
		echo "    make build $@        make serve $@        make deploy $@"; \
	fi

# What each site is made of. A recipe reads these as $(src_$(s)) for the site it
# is working on, which is why the suffixes must match the names in SITES.
src_home      := .
src_travel    := travel
src_books     := books
dest_home     := _site
dest_travel   := travel/_site
dest_books    := books/_site
port_home     := 4000
port_travel   := 4500
port_books    := 4501
bucket_home   := mcknight.io
bucket_travel := travel.mcknight.io
bucket_books  := books.mcknight.io
stamp_home    := DEPLOYED
stamp_travel  := travel/DEPLOYED
stamp_books   := books/DEPLOYED
log_home      := jekyll_build
log_travel    := travel_build
log_books     := books_build
label_home    := mcknight.io
label_travel  := travel.mcknight.io
label_books   := books.mcknight.io

# CloudFront distributions.
dist_home     := E3AJVW95W5JFMD
dist_travel   := E2LVEB8WVCV9QY
dist_books    := E3EZKV7YFBDKD1

# The stylesheets and scripts each site's pages ask for with a ?v= of the build
# time. The ?v= makes a browser fetch them again, but CloudFront leaves the
# query string out of its cache key, so `deploy` clears these paths there too.
# A file given a ?v= in a layout or page belongs here as well.
versioned_home   := /assets/css/modern.css
versioned_travel := /assets/css/globe-core.css /assets/css/travel.css /assets/js/outline-fold.js /assets/js/globe-core.js /assets/js/globe.js
versioned_books  := /assets/css/globe-core.css /assets/css/books.css /assets/js/outline-fold.js /assets/js/globe-core.js /assets/js/globe.js

# Every Ruby command goes through this, never through a bare `rbenv exec`.
#
# tmuxinator's Homebrew wrapper starts with GEM_HOME set to its own Cellar
# directory. When tmuxinator starts the tmux server, that variable lands in the
# server's global environment, and every pane opened afterwards inherits it. So
# bundler looks for this site's gems inside tmuxinator, finds none, and the
# build dies — and a `brew upgrade tmuxinator` moves the path, which breaks it
# again even after a re-install.
#
# Removing the variable for the length of one command fixes it wherever make is
# run. To be rid of it in the shell as well: `tmux set-environment -gu GEM_HOME`
# now, and `set -e GEM_HOME` in config.fish for later shells.
RUBY := env -u GEM_HOME -u GEM_PATH rbenv exec

# Lists every target with a one-line summary. It is the default goal, so a bare
# `make` explains itself instead of doing something.
#
# Help comes in two layers, because a one-liner cannot carry a caveat: the
# summary here comes from the `## ` text on each target's own line, and the long
# form comes from the comment block above it, printed by `make help-<target>`.
# Both live next to the recipe they describe, so neither can drift from it.
.PHONY: help
help: ## Show this help
	@echo "mcknight.io — available make targets:"
	@echo
	@grep -E '^[a-zA-Z_%-]+:.*?## .*$$' $(firstword $(MAKEFILE_LIST)) \
		| sort \
		| awk 'BEGIN {FS = ":.*?## "} {printf "  \033[36m%-32s\033[0m %s\n", $$1, $$2}'
	@echo
	@echo "  Targets marked <site> take \033[36mhome\033[0m, \033[36mtravel\033[0m, \033[36mbooks\033[0m, or several:"
	@echo "    make build travel       make serve home travel      make deploy home"
	@echo "  Naming no site means home."
	@echo
	@echo "  \033[36mbust-cache\033[0m takes pages by name too, \033[36mmake bust-cache experience\033[0m. Pages each site's last build has:"
	@$(foreach s,$(SITES),echo "    $(s): $(or $(call built_pages,$(s)),(none, or not built))";)
	@echo
	@echo "  Every target above has a longer explainer. To read one:"
	@echo "    make help-deploy        make help-bust-cache        make help-<target>"

# Prints the comment block sitting above a target — the same text you would read
# in the Makefile, so there is one copy of every explanation rather than a
# summary here and the truth over there.
#
#   make help-deploy
#
# The block is whatever run of consecutive `#` lines immediately precedes the
# target. A blank line ends a block, so a comment separated from its target by
# one is treated as unrelated; `.PHONY:` lines in between are skipped, since they
# belong to the target rather than the prose.
#
# No `## ` summary and no .PHONY here: a pattern rule cannot appear in the index,
# and .PHONY does not accept patterns. Nothing named help-* exists on disk, so the
# rule always runs regardless.
help-%:
	@awk -v t="$*" ' \
		/^[ \t]*#/ { line = $$0; sub(/^[ \t]*#[ ]?/, "", line); block = block line "\n"; next } \
		/^\.PHONY/ { next } \
		index($$0, t ":") == 1 { \
			summary = ""; \
			p = index($$0, "## "); \
			if (p > 0) { summary = substr($$0, p + 3) } \
			print "make " t (summary == "" ? "" : "  —  " summary); \
			print ""; \
			printf "%s", block; \
			found = 1; \
			exit \
		} \
		{ block = "" } \
		END { if (!found) { print "No target named \"" t "\". Try: make help" } } \
	' $(firstword $(MAKEFILE_LIST))

# One-time setup for a fresh machine, and safe to re-run on an existing one.
#
# Installs Homebrew if it is missing, then everything in the Brewfile (awscli,
# exiftool, imageoptim, the TeX bits the resume needs), then the pinned Ruby
# through rbenv and the gems through bundler. Both sites share these gems.
#
# Run this before anything else, and again after the Gemfile or Brewfile changes.
.PHONY: init
init: ## Install Homebrew, the Brewfile, the pinned Ruby, and the gems
	which brew || /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
	brew bundle ||:
	rbenv install --skip-existing
	$(RUBY) gem update bundler
	$(RUBY) bundle update

# Internal. Checks the main site's data before building it: every developer
# tool in _data/projects.yml has an impact of its own, which the projects page
# sorts by. Runs only when home is among the sites being built.
_check-home-data:
	@$(if $(filter home,$(SELECTED)),$(RUBY) ruby scripts/check-projects.rb,true)

# Internal. Makes _data/activity.yml, the projects page's commit activity, when
# the main site is being built and the file is missing. git ignores it (see
# `releases` below), so a fresh clone has none, and without it the page's
# charts are empty. Needs `gh` signed in. An existing file is left as it is,
# however old: `make releases` refreshes it.
_activity-data:
	@$(if $(filter home,$(SELECTED)),test -f _data/activity.yml || $(RUBY) ruby scripts/fetch-releases.rb --activity-only,true)

# Internal. `build` and `deploy` tee their output into logs/, which git ignores,
# and neither would survive the directory being absent.
_logs-dir:
	mkdir -p logs

# Builds a site into its own output directory, with the full Jekyll output kept
# in logs/ rather than scrolling past.
#
#   make build            the main site, into _site/
#   make build travel     the travel site, into travel/_site/
#   make build home travel   both
#
# `--source travel` makes Jekyll read travel/_config.yml, so the subdomain keeps
# its own title, url and excludes. The parent config excludes travel/, so the
# two builds never reach into each other.
#
# optimize-images runs once first, whichever sites are named, since it works
# from what git reports rather than from a directory.
#
# This only builds. Nothing reaches the internet until `deploy`, and `deploy`
# uploads whatever is in the output directory without building it.
.PHONY: build
build: _logs-dir optimize-images _check-home-data _activity-data ## <site> Build a site into its output directory
	$(foreach s,$(SELECTED),echo "building $(label_$(s))"; set -o pipefail; $(RUBY) bundle exec jekyll build --source $(src_$(s)) --destination $(dest_$(s)) 2>&1 | tee logs/$(log_$(s)).log;)

# Serves a built site and opens it.
#
#   make serve                 mcknight.io  at localhost:4000
#   make serve travel          travel       at localhost:4500
#   make serve home travel     both at once
#
# They are separate servers because they are separate sites: _site/ excludes
# travel/ exactly as the real mcknight.io does, so one server cannot answer for
# both. Two ports stand in for two hostnames.
#
# Browsers resolve any *.localhost name to 127.0.0.1 with no /etc/hosts entry,
# so http://travel.localhost:4500 works too and reads more like production.
#
# It serves the build, not the sources: there is no watch and no live reload, so
# each change needs another build.
#
# Through scripts/serve-site.py, which answers a missing page as the S3 bucket
# does, with the site's 404.html and a 404 status: http://localhost:4000/nope
# shows it. The server-error page CloudFront shows has no local cause; open
# /error.html to see it.
#
# It stops first if something already listens on a site's port. The server runs
# in the background with its output thrown away, so otherwise it would fail to
# start without a word, and the browser would open on whatever was there, such
# as a server left from an earlier `serve`.
.PHONY: serve
serve: ## <site> Serve a built site and open it
	@$(foreach s,$(SELECTED),if lsof -ti :$(port_$(s)) -sTCP:LISTEN >/dev/null 2>&1; then echo "Something already serves port $(port_$(s)), where $(label_$(s)) goes. Run \`make endserve $(s)\` first."; exit 1; fi;)
	$(foreach s,$(SELECTED),(cd $(dest_$(s)) && nohup python3 $(CURDIR)/scripts/serve-site.py $(port_$(s)) >/dev/null 2>&1 &); echo "serving $(label_$(s)) at http://localhost:$(port_$(s))"; open http://localhost:$(port_$(s));)

# Stops a served site, by the port it is on rather than by killing every Python
# process on the machine, which is what this used to do. Only the process that
# listens on the port: a browser with a connection open to it is on the port too.
#
#   make endserve              stops the main site
#   make endserve home travel  stops both
.PHONY: endserve
endserve: ## <site> Stop a served site
	@$(foreach s,$(SELECTED),pids=$$(lsof -ti :$(port_$(s)) -sTCP:LISTEN 2>/dev/null); if [ -n "$$pids" ]; then echo "$$pids" | xargs kill && echo "stopped $(label_$(s)) on port $(port_$(s))"; else echo "nothing was serving $(label_$(s)) on port $(port_$(s))"; fi;)

# MARK: - Resumes

# Generates a resume from the experience page's own data and builds its PDF:
#
#   make resume-ios            the `ios` entry in resume/selections.yml ->
#                              resume/.build/screen/ios.tex ->
#                              resume/pdfs/screen/ios.pdf
#   make resume-cv             the full CV, likewise
#
# Each entry in the resume repo's selections.yml picks a resume's sections
# and, by id, the entries in each, and an entry of the same name in its
# letters.yml is that application's cover letter, built through letter.tex.erb
# into resume/pdfs/screen/<name>-letter.pdf. A new application is a new entry in
# either or both, and `make resume-<its name>`. The data is _data/
# experience.yaml, education.yaml, presentations.yaml and mentorship.yaml,
# and the layout is resume/resume.tex.erb. Change them: the .tex the run
# writes is generated, and the resume repo ignores it.
#
# Every copy leaves out the address and phone number (personally identifying
# information), fit for the web, unless built with PII=true. PRINT=true makes
# a copy for paper: no hyperlinks, publications without their mirrors but with
# their DOI where known. Each of the four copies has a directory of its own
# under resume/pdfs/ (and resume/.build/), so they never replace one another,
# and only screen/ and print/ ever reach assets/pdf/, through `make website-resumes`:
#
#   screen/cv.pdf        the default    screen-pii/cv-pii.pdf        PII=true
#   print/cv-print.pdf   PRINT=true     print-pii/cv-pii-print.pdf   both
#
# The file names say which copy, too, for a file moved out of its directory.
#
# resume/ is a submodule of armcknight/resume; its .build/ and pdfs/ are
# scratch space that git ignores. Needs a TeX distribution.
PII ?= false
PRINT ?= false
RESUME_VARIANT := $(if $(filter true,$(PRINT)),print,screen)$(if $(filter true,$(PII)),-pii)
RESUME_SUFFIX := $(if $(filter true,$(PII)),-pii)$(if $(filter true,$(PRINT)),-print)
resume-%: ## <name> Generate the <name> resume and cover letter in resume/ and build their PDFs; PII=true with address and phone, PRINT=true for paper
	@case "$(PII)" in true|false) ;; *) echo 'PII is false (the default) or true, not "$(PII)"'; exit 1;; esac
	@case "$(PRINT)" in true|false) ;; *) echo 'PRINT is false (the default) or true, not "$(PRINT)"'; exit 1;; esac
	$(RUBY) ruby scripts/generate-resume.rb $* $(if $(filter true,$(PII)),--pii) $(if $(filter true,$(PRINT)),--print)
	@for f in $*$(RESUME_SUFFIX) $*-letter$(RESUME_SUFFIX); do \
		if [ -f resume/.build/$(RESUME_VARIANT)/$$f.tex ]; then $(MAKE) -C resume --no-print-directory pdf NAME=$$f VARIANT=$(RESUME_VARIANT) || exit 1; fi; \
	done

# The two the site links to, the CV and the iOS resume, built and copied into
# assets/pdf/, each with its print copy. Those copies are the tracked
# artifacts, so nothing a visitor sees changes until this runs; run it in the
# same commit as the change to the data or the resume submodule.
.PHONY: website-resumes
website-resumes: resume-cv resume-ios ## Rebuild the CV and iOS resume PDFs the site links to, screen and print copies, and copy them into assets/pdf
	$(MAKE) resume-cv resume-ios PRINT=true PII=false
	cp resume/pdfs/screen/cv.pdf assets/pdf/andrew-mcknight-cv.pdf
	cp resume/pdfs/screen/ios.pdf assets/pdf/andrew-mcknight-resume-ios.pdf
	cp resume/pdfs/print/cv-print.pdf assets/pdf/andrew-mcknight-cv-print.pdf
	cp resume/pdfs/print/ios-print.pdf assets/pdf/andrew-mcknight-resume-ios-print.pdf

# Every resume and cover letter in the resume repo's selections.yml and
# letters.yml, in all four copies: without and with the address and phone
# number (PII), for the screen and for paper (PRINT), each into its directory
# under resume/pdfs/ (screen, screen-pii, print, print-pii) only;
# `make website-resumes` is what updates the site's copies.
RESUME_NAMES = $(shell $(RUBY) ruby -ryaml -e 'puts YAML.load_file("resume/selections.yml").keys | YAML.load_file("resume/letters.yml").keys')
.PHONY: all-resumes
all-resumes: ## Build every resume and cover letter in all four copies: PII false/true, PRINT false/true
	@for name in $(RESUME_NAMES); do \
		$(MAKE) --no-print-directory all-resumes-$$name || exit 1; \
	done

# The four copies of one resume and its cover letter, e.g. `make all-resumes-cv`.
all-resumes-%: ## <name> Build all four copies of the <name> resume and cover letter: PII false/true, PRINT false/true
	@for pii in false true; do for print in false true; do \
		$(MAKE) --no-print-directory resume-$* PII=$$pii PRINT=$$print > /dev/null || { echo "failed: resume-$* PII=$$pii PRINT=$$print"; exit 1; }; \
		echo "built $* (PII=$$pii, PRINT=$$print)"; \
	done; done

# Refreshes _data/releases.yml with the latest release version and date for every
# app and devtool on the projects page of the main site.
#
# Deliberately not part of `build`: some source repos are private, so the lookup
# needs an authenticated gh, and the result is committed. That keeps builds and
# deploys offline, immune to API rate limits, and able to keep showing the last
# known version if a fetch ever fails.
#
# GitHub releases come from `gh`; the two App Store apps have no release to read,
# so their shipping version comes from the public iTunes lookup API instead. A
# project whose releases live in the homebrew-tools tap under a prefixed tag
# declares that in _data/projects.yml — see scripts/fetch-releases.rb.
#
# It also writes _data/activity.yml, each devtool's commits (and the colophon's
# repo's, this site's own) per week over the
# last year, which the projects page draws as a small bar chart. GitHub
# computes those statistics on demand, so a first run can pause while it does.
# activity.yml is ignored by git: its windows end today, so it changes nearly
# every day. The scheduled workflow keeps its copy in the Actions cache.
#
# The versions and the activity on the site are only as fresh as the last run.
.PHONY: releases
releases: ## Refresh each project's latest release, and each devtool's (and this site's) commit activity
	$(RUBY) ruby scripts/fetch-releases.rb

# Strips EXIF metadata and losslessly compresses images, in place.
#
# It only touches images git reports as changed, so it stays cheap enough to hang
# off `build` — but that also means it does nothing for an image already
# committed. Optimise before committing, not after.
#
# In place is the point: the smaller file is what gets committed and served.
# Needs exiftool and imageoptim from the Brewfile.
.PHONY: optimize-images
optimize-images: ## Strip EXIF from and compress any images git sees as changed
	@new_images=$$(git status --porcelain | awk '{print $$NF}' | grep -iE '\.(jpg|jpeg|png|gif)$$'); \
	if [ -n "$$new_images" ]; then \
		echo "Stripping EXIF data from new images..."; \
		echo "$$new_images" | xargs exiftool -all= -overwrite_original; \
		echo "Optimizing new images..."; \
		imageoptim $$new_images; \
	fi

# MARK: - books.mcknight.io data

# Writes books/_data/books.yml from a Goodreads library export (My Books →
# Import and export → Export library). The file is rewritten whole, since
# Goodreads is the record; only titles, authors, ISBNs, years, shelves and
# dates read are kept, never reviews or notes.
#
#   make books-import CSV=~/Desktop/goodreads_library_export.csv
.PHONY: books-import
books-import: ## Write books/_data/books.yml from a Goodreads export, CSV=path
	@test -n "$(CSV)" || { echo 'usage: make books-import CSV=path/to/goodreads_library_export.csv'; exit 1; }
	$(RUBY) ruby books/scripts/import-goodreads.rb "$(CSV)"

# Finds where and when each author in books/_data/books.yml was born, from
# Wikidata, into books/_data/authors.yml. Safe to re-run: only authors with no
# place yet are looked up. See books/scripts/find-authors.rb for how a name is
# matched to a person, and how to correct one by hand.
.PHONY: books-authors
books-authors: ## Look up each author's birthplace and year on Wikidata
	$(RUBY) ruby books/scripts/find-authors.rb

# Everything after the books change, in order: look up any new author, file
# every author under a country, and record former states. Run it after
# books-import, or after adding a book by hand to books/_data/books.yml (see
# books/scripts/import-goodreads.rb for the form).
.PHONY: books-update
books-update: ## After new books: look up new authors, then rebuild countries and former states
	$(MAKE) books-authors
	$(MAKE) books-geo
	$(MAKE) books-history

# Writes books/_data/states.yml, the 195 countries the books page counts
# against: the UN's 193 members and its two observer states, from Wikidata.
# Committed; re-run only when that changes.
.PHONY: books-states
books-states: ## Write the list of 195 countries the books page counts against
	$(RUBY) ruby books/scripts/find-states.rb

# Builds books/assets/geo/countries.json from Natural Earth, and files each
# placed author under the country their birthplace is in today. Run after
# books-authors. The source is cached in books/.cache/, which git ignores.
.PHONY: books-geo
books-geo: ## Build the books globe's borders, and file authors under countries
	$(RUBY) ruby books/scripts/build-geo.rb

# Records each author's former state of birth (`then:` in books/_data/authors.yml)
# and lists the authors today's borders do not fit: citizens of a state that no
# longer exists, or born before their country began. Run after books-geo.
.PHONY: books-history
books-history: ## Record authors' former states, and list who today's borders do not fit
	$(RUBY) ruby books/scripts/check-history.rb

# MARK: - travel.mcknight.io data
#
# These two produce the committed files the globe reads. They belong to the
# travel site's content rather than to a site operation, so they are not
# <site> targets.

# Fills in `lat:` and `lon:` for any place in travel/_data/ that lacks them,
# and `elevation_m:` for any high mark, using the Nominatim geocoder of
# OpenStreetMap.
#
# Only new cities cost anything: a city that already has coordinates is skipped,
# so a re-run with nothing to do finishes in well under a second. A first run
# over every city takes about a second per city, because Nominatim's usage
# policy permits one request per second and the script obeys it.
#
# A city with no name yet is skipped and reported, rather than geocoded as
# ", Region, Country", which would answer with the middle of the region.
#
# The answers are committed, so neither the build nor a visitor's browser ever
# contacts the geocoder. A city listed without coordinates appears in the page's
# outline but has no dot, until this is run.
# A local web app for editing travel/_data/: add, change and delete countries,
# regions and places, look up coordinates, and see which places sit outside
# their regions. It listens on 127.0.0.1 only and has no login, so it is for
# this machine alone. What it saves is ordinary changes to the data files, to
# commit and deploy as usual.
.PHONY: travel-admin
travel-admin: ## Edit the travel data in a local web app at localhost:4600
	@echo "travel admin at http://localhost:$${PORT:-4600}"
	$(RUBY) bundle exec ruby travel/admin/app.rb

.PHONY: travel-geocode
travel-geocode: ## Add missing place coordinates to travel/_data/
	$(RUBY) ruby travel/scripts/geocode-travel.rb

# Rebuilds the two map files the globe draws, from Natural Earth.
#
# Run it after adding a country or a region. Adding only a city
# needs travel-geocode instead, unless that city is in a region not drawn yet.
#
# The sources are cached in travel/.geo-cache/, which git ignores. The first run
# downloads about 42 MB; later runs read the cache. Only the filtered result is
# committed, which is about a megabyte, or 350 KB as a visitor receives it.
.PHONY: travel-geo
travel-geo: ## Rebuild the globe geometry from Natural Earth
	$(RUBY) ruby travel/scripts/build-geo.rb

# Checks every located place against the polygon of the region it is filed
# under, and lists anything still waiting for coordinates. Reads only committed
# files, so it needs no network.
#
# It exists because a geocoder is confidently wrong often enough to matter: it
# has put Gray's Peak in Oklahoma, the Painted Desert in Anaheim, and Skyline
# Drive on a street in Norfolk, each a plausible answer to a slightly ambiguous
# name.
#
# It cannot catch a wrong answer that lands inside the right region — Ka Lae on
# Kauai and Kapa'au on Molokai were both hundreds of kilometres out and both
# still in Hawaii. Read new coordinates; this is a safety net, not a substitute.
.PHONY: travel-check
travel-check: ## Check every travel place sits inside the region it is filed under
	$(RUBY) ruby travel/scripts/check-places.rb

# MARK: - Publishing

# Refuses to deploy from a dirty tree, so the hash in a DEPLOYED stamp always
# describes exactly what is live. The stamps themselves are excluded: every
# deploy rewrites one, so counting them would block the next deploy over the
# artifact the last one produced. `*/DEPLOYED` covers every subdomain's stamp,
# so a new site needs no entry here.
.PHONY: check-clean
check-clean: ## Fail unless the working tree is clean (a deploy prerequisite)
	@changes=$$(git status --porcelain -- . ':!DEPLOYED' ':!*/DEPLOYED'); \
	if [ -n "$$changes" ]; then \
		echo "Refusing to deploy: the working tree has uncommitted changes."; \
		echo "$$changes"; \
		echo; \
		echo "Commit or stash them, rebuild, then deploy — otherwise a DEPLOYED stamp"; \
		echo "would record a commit that does not match what was uploaded."; \
		exit 1; \
	fi

# Refuses to deploy files that origin/main does not have. The scheduled refresh
# deploys origin/main, so anything deployed from here but not pushed vanishes
# from the live site at its next run; and a checkout behind origin/main would
# take down what was pushed since. It compares files, not commits: the commits
# that only record a deploy in a DEPLOYED stamp change nothing that is served,
# so they may stay unpushed. It fetches main itself and compares with
# FETCH_HEAD, because the workflow's checkout has no upstream branch.
.PHONY: check-pushed
check-pushed: ## Fail unless this commit's files match origin/main's, stamps aside (a deploy prerequisite)
	@git fetch --quiet origin main || { echo "Refusing to deploy: could not fetch origin/main to compare with."; exit 1; }; \
	differs=$$(git diff --name-only FETCH_HEAD HEAD -- . ':!DEPLOYED' ':!*/DEPLOYED'); \
	if [ -n "$$differs" ]; then \
		echo "Refusing to deploy: these files differ from origin/main ($$(git rev-list --count FETCH_HEAD..HEAD) commits ahead, $$(git rev-list --count HEAD..FETCH_HEAD) behind):"; \
		echo "$$differs" | sed 's/^/  /'; \
		echo; \
		echo "The scheduled refresh deploys origin/main, so what is deployed from here"; \
		echo "but not pushed vanishes at its next run. Pull, push, rebuild, then deploy."; \
		exit 1; \
	fi

# Uploads a built site and records what is live.
#
#   make deploy              mcknight.io, from _site/
#   make deploy travel       travel.mcknight.io, from travel/_site/
#   make deploy home travel  both
#
# Each site has its own stamp: DEPLOYED for the main site, travel/DEPLOYED for
# the subdomain. The stamp goes into the upload as well as the repo, so
# https://mcknight.io/DEPLOYED answers "which commit is serving right now?"
# without a checkout. Line 1 is the commit hash and line 2 the UTC deploy time,
# so `head -1` is the hash on its own.
#
# The repo copy is written only after the upload succeeds, so a failed deploy
# never claims to be live, and it is committed straight afterwards, which leaves
# the tree clean for the next deploy. A stamp can never be inside the commit it
# names, so it names the commit just before the one that records it.
#
# `deploy` uploads whatever `build` last produced; it does not build for you.
# It first needs a clean tree (check-clean) and the files of origin/main
# (check-pushed), so push before you deploy. The commit it makes is local — push
# it yourself; check-pushed lets it stay unpushed, as it changes only a stamp.
#
# It clears the site's versioned stylesheets and scripts from CloudFront (see
# versioned_<site> above), but the pages themselves are still the old ones
# there afterwards — follow with `bust-cache`.
#
# The sequence lives in scripts/deploy-site.sh, because it is a sequence with
# conditions in it and would be unreadable folded onto one line per site.
.PHONY: deploy
deploy: _logs-dir check-clean check-pushed ## <site> Upload a built site, then stamp and commit what is live
	@$(foreach s,$(SELECTED),test -n "$(bucket_$(s))" || { echo "No bucket is recorded for $(label_$(s)). Set bucket_$(s) in the Makefile once it exists."; exit 1; };)
	@$(foreach s,$(SELECTED),test -n "$(dist_$(s))" || { echo "No CloudFront distribution is recorded for $(label_$(s)). Set dist_$(s) in the Makefile once it exists."; exit 1; };)
	$(foreach s,$(SELECTED),scripts/deploy-site.sh "$(s)" "$(label_$(s))" "$(dest_$(s))" "$(bucket_$(s))" "$(stamp_$(s))" && aws --profile armcknight cloudfront create-invalidation --distribution-id $(dist_$(s)) --paths $(versioned_$(s)) > /dev/null && echo "cleared $(versioned_$(s)) from CloudFront for $(label_$(s))";)

# Deploys mcknight.io from GitHub instead of this machine: starts the
# scheduled-refresh workflow (.github/workflows/scheduled-refresh.yml) on main,
# which refreshes the projects page's data and, when anything changed, commits
# it, builds, deploys and pushes the DEPLOYED stamp, as it does on its schedule.
# It builds what is pushed to main, not this checkout.
#
#   make deploy-gh-actions                 refresh, and deploy what changed
#   make deploy-gh-actions DRY_RUN=true    only fetch and show what changed
#
# The Actions tab's own button is a dry run unless told otherwise; this is not.
# `gh run watch` follows the run it starts: the new run takes a moment to be
# listed, so it is chosen from the runs in progress rather than looked up.
DRY_RUN ?= false
.PHONY: deploy-gh-actions
deploy-gh-actions: ## Run the scheduled-refresh workflow on GitHub, which deploys mcknight.io when its data changed; DRY_RUN=true to only fetch and diff
	@case "$(DRY_RUN)" in true|false) ;; *) echo 'DRY_RUN is false (the default) or true, not "$(DRY_RUN)"'; exit 1;; esac
	gh workflow run scheduled-refresh.yml --repo armcknight/mcknight.io --ref main -f dry-run=$(DRY_RUN)
	@echo "started; follow it with: gh run watch --repo armcknight/mcknight.io (it lists the runs in progress to choose from)"

# Invalidate CloudFront, so a fresh deploy is actually what gets served.
#
#   make bust-cache experience               a page, both its cache keys
#   make bust-cache experience blog/2026/08/10/claude-workflow-pt.-2.html
#   make bust-cache PATHS="/ /index.html"
#   make bust-cache travel PATHS="/*"
#
# A page (see PAGES at the top) is a word of its own, as a site is: a
# directory's page, `experience`, becomes both its keys, /experience/ and
# /experience/index.html (never /experience, which only redirects to
# /experience/); a word ending in .html, that one path. PATHS adds to them.
#
# PATHS is a SPACE-separated list, each entry starting with `/`. That is what
# `create-invalidation --paths` wants — one argument per path. Commas do not
# separate anything: "/a,/b" is a single path named `/a,/b`, which matches no
# object and quietly invalidates nothing.
#
# A directory URL and its index object are cached under separate keys, so busting
# a page usually means busting both forms — `/blog/` is not `/blog/index.html`.
#
# A page can bring more paths with it, in bust_with_<page> below. `blog` brings
# the home page's two keys, since it lists recent posts, and the feed: all that
# goes stale on a new post, so after one,
#
#   make bust-cache blog
#
# It does not touch the post itself. A post's .html brings the page and the feed
# of each of its tags, which list it too, read from its source in blog/_posts/ by
# scripts/post-tags.rb. A path given twice, by a page and by PATHS, is sent
# once. With a new post, all that lists it:
#
#   make bust-cache blog blog/2026/08/10/claude-workflow-pt.-2.html
#
# A page can also stand for other paths in place of its own, in bust_only_<page>
# below. `tags` is every tag page and feed, /blog/tag/*, one path for billing:
#
#   make bust-cache tags
#
# Everything, which counts as a single path for billing and is usually the better
# deal than listing more than a handful:
#
#   make bust-cache PATHS="/*"
#
# $(PATHS) is deliberately unquoted so the shell splits it into separate
# arguments. `set -f` turns globbing off first, so a wildcard like `/*` reaches
# CloudFront instead of expanding against the local filesystem.
#
# Invalidation is asynchronous — `check-cache-invalidation-status` says whether
# it has finished.
.PHONY: bust-cache
bust-cache: ## <site> <page>... Invalidate CloudFront: pages (e.g. experience) and PATHS="/ /index.html"
	@test -n "$(BUST_PATHS)" || { echo 'usage: make bust-cache [site] [page...] [PATHS="/ /index.html"]'; $(foreach s,$(SELECTED),echo "pages $(label_$(s))'s last build has: $(or $(call built_pages,$(s)),none)";) exit 1; }
	@$(foreach s,$(SELECTED),test -n "$(dist_$(s))" || { echo "No CloudFront distribution is recorded for $(label_$(s)). Set dist_$(s) in the Makefile once it exists."; exit 1; };)
	$(foreach s,$(SELECTED),set -f; aws --profile armcknight cloudfront create-invalidation --distribution-id $(dist_$(s)) --paths $(BUST_PATHS);)

# The pages a site's last build has, as bust-cache names them: each directory
# of its build with an index.html, `$(call built_pages,home)`. Any other word
# still works, for a page this list does not show, a post's .html among them.
built_pages = $(sort $(patsubst $(dest_$(1))/%/index.html,%,$(wildcard $(dest_$(1))/*/index.html)))

# The paths a page brings beside its own. The blog lives on the main site only.
bust_with_blog := / /index.html /feed.xml

# The paths a page stands for in place of its own /<page>/ and /<page>/index.html.
# The tag pages and feeds live in blog/tag/, on the main site only.
bust_only_tags := /blog/tag/*

# The words of $(1) in order, each once
uniq = $(if $(1),$(firstword $(1)) $(call uniq,$(filter-out $(firstword $(1)),$(1))))

# The tag pages and feeds that list the post at the URL path $(1), such as
# blog/2026/08/10/claude-workflow-pt.-2.html; none for any other page.
post_tag_paths = $(foreach t,$(shell $(RUBY) ruby scripts/post-tags.rb $(1)),/blog/tag/$(t).html /blog/tag/$(t).xml)

# Each page's paths and the paths it brings, then PATHS, each path once
BUST_PATHS = $(strip $(call uniq,$(foreach p,$(PAGES),$(or $(bust_only_$(p)),$(if $(filter %.html,$(p)),/$(p) $(if $(filter blog/%,$(p)),$(call post_tag_paths,$(p))),/$(p)/ /$(p)/index.html)) $(bust_with_$(p))) $(PATHS)))

# The page words are goals too: each does nothing itself, as a site does not.
ifneq ($(PAGES),)
.PHONY: $(PAGES)
$(PAGES):
	@:
endif

# Lists recent invalidations newest first, with the status of each: InProgress
# while CloudFront is still working through the edge locations, Completed once a
# request will fetch from the origin again.
#
# A bust that reports Completed but still serves the old page is a browser cache,
# or a bust of the wrong paths: /experience is not /experience/, which is what a
# browser asks for (get-invalidation, with its Id, lists the paths it had).
.PHONY: check-cache-invalidation-status
check-cache-invalidation-status: ## <site> List recent CloudFront invalidations and their status
	@$(foreach s,$(SELECTED),test -n "$(dist_$(s))" || { echo "No CloudFront distribution is recorded for $(label_$(s))."; exit 1; };)
	$(foreach s,$(SELECTED),echo "== $(label_$(s))"; aws --profile armcknight cloudfront list-invalidations --distribution-id $(dist_$(s));)
