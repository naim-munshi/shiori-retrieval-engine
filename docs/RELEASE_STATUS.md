# Portfolio preview / release gates

Verified source: 6a747880980daa74eb458611ed1268007e298354. [CI](https://github.com/naim-munshi/shiori-retrieval-engine/actions/runs/49748688650) passed Linux core, macOS core and iOS simulator compilation. [Core ML workflow](https://github.com/naim-munshi/shiori-retrieval-engine/actions/runs/49748688749) passed FP16 and INT8 conversion, smoke parity and 100-query retrieval evaluation. Raw measured evidence is committed in evaluation/results/macos-authored-v1.json; it is explicitly linked to the tested source, not subsequent commits.

## Decision
Dense retrieval is preferred for the preview because it retrieves 78.5% of labeled passages versus 42.5%/41.5% for RRF. FP16 remains the app model; INT8 is a benchmarking alternative. INT8 compiled assets are 49.8% smaller with equal aggregate dense recall on this authored fixture. Do not tune on this fixture and then call it held-out. No blanket claim that INT8 is faster or more accurate.

## Open gates
- Re-run CI on the current source after any code change.
- Run physical iPhone Release build and export actual offline benchmark JSON; verify import, citations, relaunch, active-index clearing and no network activity.
- Collect independently judged rights-cleared real PDF evaluation; the 100 original text passages are not PDFs.
- Collect peak memory and measured compute-unit placement via Instruments, not configuration labels.
- Review model redistribution obligations before bundling assets.
- Final verified release remains blocked until the above are evidenced. Public repository is a portfolio preview, not a production or App Store release.
