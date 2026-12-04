# Grouping speed

How long the app takes from the Analyses of a library the size of the User's, 8,000 Photos, to its Clusters, as spec 0001 requires (Testing Decisions, Speed), and since spec 0002 to its Photo Groups, under the same limits (Grouping, Distances kept). Each measurement is run, not estimated, and names its machine and build. The tests hold the limits; this file keeps the times they measured. The sections before the last speak in the terms of spec 0001: Clusters, the Duplicate and Similar tiers and their thresholds.

## Computing the Distances and grouping: Duplicates

Measured on 2026-11-29, while building the Duplicate Clusters (ticket #11), by `computingTheDistancesOfEightThousandAnalysesAndGroupingThemTakesUnderTenSeconds` in `Core/Tests/PhotoDupCleanerCoreTests/GroupingSpeedTests.swift`. The limit is 10 seconds; above 3 seconds at the first measurement, the ticket would have gone back to the User, with the draft's buckets by second and pixel size as the fallback. It did not need to, and the library with series, measured after the review, stays as far below.

- **Machine**: MacBook Pro (MacBookPro18,2), Apple M1 Max, 32 GB, macOS 27.2.1, Xcode 27.2 with Swift 6.4.2.
- **Build**: debug, as `swift test` builds it. The test exists in debug builds only, since its synthetic feature prints come from the Stand-ins' seeded numbers. Accelerate's matrix product runs at full speed in either build; only the Swift around it is unoptimized here.
- **What it times**: `Grouping.distancesAndClusters(of:from:settings:)`, which the app runs after a Scan and at launch, from 8,000 Analyses in memory to Clusters: the Distances of every pair at most 0.5 apart, the highest Duplicate threshold, computed in blocks of 512 Photos as matrix products, then grouping them with the default Duplicate threshold of 0.10. Reading the store and making the synthetic Analyses are not timed.
- **Why the pairs kept matter**: for each Photo and each block of 512 others, the computation first finds the closest of them with vDSP, and goes through the block Photo by Photo only where that one lies within 0.5. So a library whose Photos lie close to others takes longer than one whose Photos lie far apart.

The Analyses hold feature prints of 768 numbers, unit vectors as Vision's are. Any two that the library below does not place close together lie about 2 apart, as two unit vectors of random directions do.

| Library | Pairs kept | Clusters |
| ------- | ---------- | -------- |
| **Copies alone**, the first measurement: the last 1,000 Photos copy the first 1,000, each at a Distance of 0.0025 to 0.06 from the Photo it copies. No pair lies between 0.06 and about 2, so the pass Photo by Photo ran for the copies' rows alone: a best case. | 1,000 | 1,000 Duplicates of two |
| **Copies and series**, the test since the review: the same copies, and 3,000 Photos in 500 series of six shots of one scene, next to each other in creation order, at Distances of 0.20 to 0.40 within each series, under the default Similar threshold of 0.50, as the spec expects of a series. | 8,500 | 1,000 Duplicates of two |

| Library           | Run                                                                  | Time          |
| ----------------- | -------------------------------------------------------------------- | ------------- |
| Copies alone      | First measurement, the test alone                                    | 0.137 s       |
| Copies alone      | Four more runs, the test alone                                       | 0.134–0.135 s |
| Copies alone      | Within the whole `swift test`, run in parallel with the other tests  | 0.144 s       |
| Copies and series | Three runs, the test alone                                           | 0.212–0.216 s |
| Copies and series | Within the whole `swift test`, run in parallel with the other tests  | 0.324 s       |

**The matrix product**: Accelerate's `cblas_sgemm` is deprecated since macOS 13.3 in favour of a new interface that needs a C macro defined for the importer, and under warnings as errors its use fails the build. `vDSP_mmul` is not deprecated, and multiplied 8,000 feature prints of 768 numbers with all 8,000 again, the whole matrix rather than the half above its diagonal that the app computes, in 0.06 s in an optimized build on the same Mac.

## Computing the Distances and grouping: Duplicates and Similar

Measured on 2026-11-29, while building the Similar Clusters (ticket #12), by the same test on the same machine and build. It now also times what the Similar tier adds: the time-window Distances, of each Photo with its next 20 Photos in creation order taken within 10 minutes of it, at most 1.2 apart, computed Photo by Photo with `vDSP.distanceSquared`, once among all the Photos, each of which has an Analysis here, and once more without the screenshots; merging them with the pairs of every Photo, each pair once; grouping with the Similar threshold of 0.50 and the time window of 120 seconds; and each Cluster's largest Distance, from its Photos' feature prints.

The library holds 8,000 Photos a minute apart, so that each Photo's next 10 lie within 10 minutes of it, and the time-window pass computes about 160,000 Distances.

| Library | Pairs kept | Clusters |
| ------- | ---------- | -------- |
| **Copies, series and loose series**: the copies and the series of the library above, and in place of its 3,000 other Photos, 500 loose series of six shots of one scene, next to each other in creation order, at Distances of about 0.65 to 0.90 within each series: over the highest Duplicate threshold, so that only the time-window pass keeps them, and over the default Similar threshold. | 16,000 | 1,000 Duplicates of two, 500 Similar Clusters of six |

| Library                         | Run                                                                         | Time             |
| ------------------------------- | --------------------------------------------------------------------------- | ---------------- |
| Copies, series and loose series | Five runs, the test alone                                                   | 0.317–0.345 s    |
| Copies, series and loose series | Twice within the whole `swift test`, run in parallel with the other tests   | 0.341 s, 0.415 s |

So the test takes about 0.1 s more than the 0.21 s it measured before the Similar tier, on a library whose 3,000 Photos in place of the loose series lay far from every other. During the same session, while the UI tests of another branch kept the machine at a load of about 140, the same test measured 0.42–0.83 s.

## Grouping again after a changed setting

Measured on 2026-11-30, while building the Calibration panel (ticket #17), by `groupingEightThousandAnalysesAgainAfterAChangedSettingTakesUnderASecond` in the same file, on the same machine and build. The limit is 1 second.

- **What it times**: what the Library Model runs off the main actor when the User moves a slider, at the first measurement `Grouping.clusters(of:findings:distances:settings:)` and `Grouping.nearMisses(of:findings:distances:settings:)`, from the Distances kept after the Scan, here with the Similar threshold moved from 0.50 to 0.60. Computing those Distances is not timed, since a changed setting only filters them; nor is the screen drawing the result.
- **The library**: copies, series and loose series, as in the section above, whose 16,000 pairs kept it filters. Under 0.60, the Clusters stay as they were, 1,000 Duplicates of two and 500 Similar Clusters of six, and the closest pairs of the loose series, from about 0.7 apart, become Near Misses: more than the 200 it lists, so that it sorts them all and keeps the closest.

| Run                                                                       | Time             |
| ------------------------------------------------------------------------- | ---------------- |
| Three runs, the test alone                                                | 0.069–0.078 s    |
| Five runs, in parallel with the test of the section above                 | 0.093–0.106 s    |
| Twice within the whole `swift test`, run in parallel with the other tests | 0.070 s, 0.072 s |

The machine's load average was about 7 throughout, while the UI tests of another worktree ran.

**One entry point**, measured on 2026-11-30 after the review of ticket #17, on the same machine and build. Until then, the Library Model called both functions with the same arguments, and the test called a copy of that pairing, which would not have followed a change to it. Both now call `Grouping.clustersAndNearMisses(of:findings:distances:settings:)`, which lines the Photos up once for the Clusters and the Near Misses, where each function lined them up again. What the test still leaves out of what the Library Model runs is its filter of the findings, before it calls the entry point, that leaves out the Photos edited since their Distances were computed: one look-up per Photo, none of which this library has.

| Run                                                                       | Time             |
| ------------------------------------------------------------------------- | ---------------- |
| Three runs, the test alone                                                | 0.064–0.065 s    |
| Three runs, in parallel with the test of the section above                | 0.078–0.102 s    |
| Twice within the whole `swift test`, run in parallel with the other tests | 0.081 s, 0.065 s |

The load average was about 6 before the runs, and 14 after them.

**While a slider moves**, the Library Model groups again one grouping at a time, since the review of ticket #17: a change that comes while one is under way waits for it, which publishes what it found, and then the model groups with the settings as they are, so that the Clusters change each time a grouping ends. Before, each change cancelled the grouping under way, which ran to its end all the same, beside the next, and was thrown away, so that the Clusters could stay as they were until the slider rested. `aSettingChangedWhileItsLastValueIsGroupedShowsBothValuesInTurn` in `ChangedSettingsTests.swift` tests it on a Fixture of nine Photos. How often the Clusters change while the User drags a slider over a library of this size is not measured.

Since then, the test of the section above times `Grouping.keptDistances(of:from:)`, which took the place of `distancesAndClusters`, and the grouping, which finds the Near Misses too, as the app runs them after a Scan: 0.37–0.38 s in three runs alone, 0.43–0.46 s in five runs in parallel with the test of this section, and 0.58 s and 0.73 s within the whole `swift test`.

**Without the Near Misses**, measured on 2026-12-02 (ticket #54), on the same machine and build. Grouping no longer looks for Near Misses, nor computes the Distance of each pair of a Photo Group's Photos for its largest one, and keeps the time-window Distances at most 1.0 apart, the highest Similar threshold, in place of 1.2. Both tests call `Grouping.photoGroups(of:findings:distances:settings:)`, which took the place of the function for both, and the second now moves the Similar threshold to 1.0, so that the 500 loose series, at most about 0.9 apart, form Photo Groups too: 1,000 Duplicates of two and 1,000 Similar Photo Groups of six.

| Test                                   | Run                                        | Time             |
| -------------------------------------- | ------------------------------------------ | ---------------- |
| Computing the Distances and grouping   | Three runs, the test alone                 | 0.361–0.372 s    |
| Computing the Distances and grouping   | Twice within the whole `swift test`        | 0.538 s, 0.476 s |
| Grouping again after a changed setting | Three runs, the test alone                 | 0.061–0.063 s    |
| Grouping again after a changed setting | Twice within the whole `swift test`        | 0.069 s, 0.065 s |

The load average was 4 to 6.

## Photo Groups whose Photos are each similar to every other

Measured on 2026-12-03 (ticket #55, spec 0002), by the same two tests on the same machine, MacBook Pro (MacBookPro18,2), Apple M1 Max, macOS 27.2.1, Xcode 27.2 with Swift 6.4.2, in the debug build. Grouping has no tiers, no time-window pass and no neighbour limit any more:

- **After a Scan**, `Grouping.keptDistances(of:)` keeps the Distance of every pair of the library at most 0.30 apart, the loosest similarity threshold, whenever its Photos were taken, from the matrix products in blocks of 512 Photos alone. The pass Photo by Photo of each Photo's next 20 is gone.
- **Grouping**, `Grouping.photoGroups(of:findings:distances:settings:)`, keeps the pairs under the similarity threshold, sorts the links among them closest first, those under 0.10 whenever taken and the rest taken at most 120 seconds apart, and merges two Photo Groups only where every Photo of one is similar to every Photo of the other, which it looks up in a set of the similar pairs.

The library is the one of the sections above, its Distances moved to the thresholds of spec 0002: the 1,000 copies, each 0.0025 to 0.06 from the Photo it copies; 500 series of six shots at about 0.11 to 0.15 within each, under the default similarity threshold of 0.18; and 500 loose series of six shots at about 0.21 to 0.26 within each, over it and under the loosest. The app keeps the same 16,000 pairs as before. The first test groups with the defaults: 1,000 Photo Groups of two and 500 of six. The second moves the similarity threshold to 0.30, which joins the loose series too, the most work a setting can give it: 1,000 Photo Groups of two and 1,000 of six.

| Test                                   | Run                                 | Time             |
| -------------------------------------- | ----------------------------------- | ---------------- |
| Computing the Distances and grouping   | Three runs, the test alone          | 0.359–0.366 s    |
| Computing the Distances and grouping   | Twice within the whole `swift test` | 0.446 s, 0.544 s |
| Grouping again after a changed setting | Three runs, the test alone          | 0.104 s          |
| Grouping again after a changed setting | Twice within the whole `swift test` | 0.132 s, 0.102 s |

The load average was about 7 to 8, while the UI tests of another worktree ran. The first test takes as long as before: the time-window pass it no longer runs was a small part of it. The second takes about 0.04 s more than the 0.06 s of the section above, for sorting the 16,000 links and looking up the pairs across each merge, far under its limit of 1 second.

**Not yet measured**: the time on the iPhone, which only the User can run (`docs/setup.md`); and a library whose Photos each lie within 0.30 of many others far from them in creation order, not only of the shots of their series, where the pass Photo by Photo of the matrix products would run for most blocks, and grouping would merge large Photo Groups.
