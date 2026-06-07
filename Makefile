.PHONY: build build-release run verify install-local reinstall clean

build:
	./script/build_and_run.sh build

build-release:
	./script/build_and_run.sh build-release

run:
	./script/build_and_run.sh run

verify:
	./script/build_and_run.sh --verify

install-local:
	./script/build_and_run.sh install-local

reinstall:
	./script/build_and_run.sh reinstall

clean:
	./script/build_and_run.sh clean
