.PHONY: build run example bench today fmt

# dune lives in the opam switch; make recipes run plain sh, not a login
# shell, so opam env is never sourced. Add the switch bin dir to PATH here.
ifneq ($(shell command -v opam),)
export PATH := $(shell opam var bin 2>/dev/null):$(PATH)
endif

build:
	dune build

run:
	dune exec bin/main.exe

example:
	dune exec bin/main.exe -- --example

bench:
	dune exec bin/main.exe -- --bench

today:
	dune exec bin/main.exe today

fmt:
	dune build @fmt --auto-promote  # --auto-promote: apply the reformat, don't just diff
