.PHONY: lint precision test fuzz builtins

lint:
	uv run ruff format
	uv run ruff check
	uv run --group pyrefly pyrefly check

precision:
	uv run pytest tests/test_inference_engine.py tests/test_introspection_catalog.py \
		tests/test_inference_four_part_names.py -p no:cacheprovider -q --tb=line -rN \
		--precision-update

test:
	uv run pytest tests -p no:cacheprovider -q --tb=no -rN

SEED ?= random
fuzz:
	uv run pytest tests/fuzzer -p no:cacheprovider -q --tb=short -rN --seed $(SEED) --fuzz 200

builtins:
	docker build -t sqlforge-builtins tools
	docker run --rm --user "$$(id -u):$$(id -g)" -v "$(CURDIR):/work" -w /work \
		sqlforge-builtins
