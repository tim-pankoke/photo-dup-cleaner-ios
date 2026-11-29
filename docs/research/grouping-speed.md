# Grouping speed

How long the app takes from the Analyses of a library the size of the User's, 8,000 Photos, to its Clusters, as spec 0001 requires (Testing Decisions, Speed). Each measurement is run, not estimated, and names its machine and build. The tests hold the limits; this file keeps the times they measured.

## Computing the distances and grouping: Duplicates

Measured on 2026-11-29, while building the Duplicate Clusters (ticket #11), by `computingTheDistancesOfEightThousandAnalysesAndGroupingThemTakesUnderTenSeconds` in `Core/Tests/PhotoDupCleanerCoreTests/GroupingSpeedTests.swift`. The limit is 10 seconds; above 3 seconds at the first measurement, the ticket would have gone back to the User, with the draft's buckets by second and pixel size as the fallback. It did not need to.

- **Machine**: MacBook Pro (MacBookPro18,2), Apple M1 Max, 32 GB, macOS 27.2.1, Xcode 27.2 with Swift 6.4.2.
- **Build**: debug, as `swift test` builds it. The test exists in debug builds only, since its synthetic feature prints come from the Stand-ins' seeded numbers. Accelerate's matrix product runs at full speed in either build; only the Swift around it is unoptimized here.
- **What it times**: from 8,000 Analyses in memory to Clusters: the distances of every pair at most 0.5 apart, the highest Duplicate threshold, computed in blocks of 512 Photos as matrix products, then grouping them with the default Duplicate threshold of 0.10. Reading the store and making the synthetic Analyses are not timed.
- **The Analyses**: feature prints of 768 numbers, unit vectors as Vision's are. 1,000 of them copy another at a distance of 0.0025 to 0.06; any other two lie about 2 apart. So the computation keeps 1,000 pairs, and the grouping makes 1,000 Clusters of two.

| Run                                          | Time    |
| -------------------------------------------- | ------- |
| First measurement, the test alone            | 0.137 s |
| Four more runs, the test alone               | 0.134–0.135 s |
| Within the whole `swift test`, run in parallel with the other tests | 0.144 s |

**The matrix product**: Accelerate's `cblas_sgemm` is deprecated since macOS 13.3 in favour of a new interface that needs a C macro defined for the importer, and under warnings as errors its use fails the build. `vDSP_mmul` is not deprecated, and multiplied 8,000 feature prints of 768 numbers with all 8,000 again, the whole matrix rather than the half above its diagonal that the app computes, in 0.06 s in an optimized build on the same Mac.

**Not yet measured**: the time on the iPhone, which only the User can run (`docs/setup.md`); the time-window distances of the Similar tier; and grouping again after a changed setting, whose limit is 1 second.
