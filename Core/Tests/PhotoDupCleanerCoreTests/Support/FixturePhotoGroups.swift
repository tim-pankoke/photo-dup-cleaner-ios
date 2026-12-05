// The Photo Groups that a Scan of a Fixture finds, by the identifiers of
// their Photos, which the tests of the Library Model share.

/// The Photo Group of the copies-far-apart Fixture, newest first: the
/// copies saved again a year and three months later, and its second Photo.
let copiesFarApart = [
  "copies-far-apart-copy-2", "copies-far-apart-copy-1", "copies-far-apart-2",
]

/// The Photo Group of the copies-far-apart Fixture without its first copy,
/// newest first.
let copiesFarApartLessTheFirstCopy = ["copies-far-apart-copy-2", "copies-far-apart-2"]

/// The Photo Group of the copies-far-apart-with-another-copy Fixture, newest
/// first: the three copies of the second Photo, saved two years, a year and
/// three months later, and the second Photo.
let copiesFarApartWithAnotherCopy = ["copies-far-apart-copy-3"] + copiesFarApart

/// The Photo Groups of the series Fixture, newest first, and the Photos of
/// each newest first: its first Photo with its copy saved a month later,
/// and its series of four shots.
let seriesPhotoGroups = [
  ["series-copy", "series-1"],
  ["series-shot-4", "series-shot-3", "series-shot-2", "series-shot-1"],
]

/// The Photo Groups of the favorites-and-edited Fixture, and so of the
/// reviewed ones, newest first, and the Photos of each newest first: its
/// second Photo with its edited and its favorite copy, its first Photo with
/// its two favorite copies, and its series of three shots.
let favoritesAndEditedPhotoGroups = [
  ["favorites-and-edited-favorite", "favorites-and-edited-edited", "favorites-and-edited-2"],
  [
    "favorites-and-edited-smaller-favorite-copy", "favorites-and-edited-favorite-copy",
    "favorites-and-edited-1",
  ],
  ["favorites-and-edited-shot-3", "favorites-and-edited-shot-2", "favorites-and-edited-shot-1"],
]
