# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

TuneIQ is a music recommendation system: a Flutter app at the repo root (Dart package `music_recommendation_system_frontend`, app ID `tech.nzabb.tuneiq`) and a Spring Boot backend in `backend/`. See `README.md` for how to run both.

## Commands

```bash
# App
flutter analyze
flutter test
flutter test --plain-name 'part of the name'       # one test

# Backend (from backend/, with JAVA_HOME set to a JDK 21)
./mvnw spring-boot:run
./mvnw test
./mvnw test -Dtest=MixerTest#methodName      # one test
./mvnw package                                     # tests + runnable jar
```

The lockfile and the Android Gradle, plugin and Kotlin versions are set for Flutter 3.50, which refuses to build with older ones. `flutter analyze` reports `material.dart` as deprecated in every file; those notes are expected.

## Architecture

The app only talks to the backend; the backend gets its catalogue from Deezer's public API (no key, 50 requests per 5 seconds, errors come with status 200). Changing an endpoint means changing `MusicController` and `lib/api.dart` together, and `Song`/`Artist` on both sides:

```
GET /search?query=      {"artists": [Artist], "songs": [Song]}      400 if blank
GET /genres/{id}        same; ids are the keys of GENRES in MusicController      404 if unknown
GET /artists/{id}       {"artist": Artist, "songs": [Song], "similar": [Artist]}
GET /mix?artists=1,2&songs=3    {"songs": [Song]}      400 unless 1 to 5 in total
GET /songs/{id}/preview {"url": string}
POST /taste/next {genres,votes}         {"song": Song|null}
POST /playlists {votes,adventure,recent}       {"your_sound","new_for_you","discover","hidden_gems","throwbacks": [Pick]}      400 without a loved vote
POST /daily {votes,recent}               {"mixes": [{"artists": [name], "songs": [Pick]}]}      400 without a loved vote
POST /map {votes}                       {"stars": [Star], "you": Star|null}
POST /blend {mine:{votes},theirs:{votes}}      {"songs": [Pick]}
GET /podcasts/top/{topic}?country=rw   {"podcasts": [Podcast]}      404 if unknown; topics are the keys of TOPICS in MusicController
GET /podcasts/search?query=     same      400 if blank
GET /podcasts/{id}      {"podcast": Podcast, "episodes": [Episode]}
Podcast: id, title, author, cover      Episode: id, title, podcast_id, podcast, cover, date, seconds, about, audio
Vote: song_id, artist_id, artist, value (1 love, -1 no, -0.3 skipped early)      at most 500
recent: song ids suggested on the last days, at most 1000; /daily leaves them out, /playlists keeps them for last
Pick: song, match (0 to 100), because (artist names)      Star: artist, x, y, known, match
Artist: id, name, photo      Song: id, title, artist, artist_id, cover, playable
```

Any of them answers 502 when Deezer or Apple cannot be reached. JSON is snake_case through `spring.jackson.property-naming-strategy`, not per-field annotations.

**Backend**: there is no database. A push to `main` deploys it (`deploy/README.md`). One package per job: `api` (endpoints, request limit), `music` (Deezer), `podcasts` (Apple), `mix`, `taste` (votes, playlists, daily mixes) and `common`. Only what another package uses is public, and tests sit in the package they test.
- `Limit` refuses a visitor who asks too much (429) and huge bodies (413), so one cannot use up Deezer's limit for all.
- `Catalogue` is the only class that calls Deezer. It caches answers for 12 hours, except the radio (so a mix can be refreshed) and previews (their links expire within minutes, so never store them).
- `Podcasts` is the only class that calls Apple (no key, about 20 requests a minute, cached for an hour). Apple labels its JSON as JavaScript, so it is parsed by hand.
- `Mixer` takes turns between Deezer's artist radio and the `Recommender`'s picks, at most two songs per artist besides the chosen songs, which come first. For a song, the recommender compares that song; if the dataset does not have it, its artist.
- `Taste` holds the artist vectors from `taste.bin.gz` and turns votes into a `Profile`: a Bayesian linear regression that gives a liking and a doubt for any vector. `match` turns a liking into a chance with numbers fitted in `model/train.py`, so change the file format in both places.
- `Suggester` asks about the clip with the most doubt, makes the playlists, the daily mixes (one for each side of the taste, by k-means over the loved artists), the map and the blend. The dial adds doubt to the score. Lists take turns between the loved artists (`share`), otherwise the most judged genre fills them all. Artists outside the model get the average vector of Deezer's similar artists.
- `Recommender` keeps the CSV in memory and scores songs against one profile of all the seeds: a full similarity matrix needs about 6.4 GB. The score adds four equal parts: lyrics (TF-IDF cosine), sound (the six audio columns), genre and release years. Artist and song names are left out on purpose, because they matched "Cash In" to Johnny Cash. It returns nothing for seeds outside the dataset, whose songs end in 2019.
- Genres are Deezer playlists because Deezer's artists-by-genre endpoint ignores the genre.

**Model** (`model/`, numpy only): `collect.py` reads ListenBrainz listening histories into the git-ignored `data/` (never store usernames there), `train.py` makes the vectors, tests them on unseen listeners and draws the map. Deezer data is not used for training.

**Slow networks**: `main` runs the app with `Connection` as its HTTP client: it keeps connections open, pages for 10 minutes, and retries the backend only. Load pictures with `pictureAt`, which keeps them on the phone (tests replace it), and call `player.prepare` for a clip that comes next: it downloads it. New connections often hang on such a line, so `racingClient` starts up to three. While the last clip of the taste test plays, `TastePage` already asks for the playlists, so the backend has what they need.

**App**: `library` (votes, picks, saved songs, mixes, the last playlists and the daily bets, in shared preferences) and `player` (just_audio, one preview at a time) are global `ChangeNotifier`s; widgets listen with `ListenableBuilder`, and tests replace them and `spotify`. `MyApp` shows `SplashPage` on every start (it takes over from the system splash, so its logo must match `logo_splash.xml` in size), `OnboardingPage` once, `TastePage` until something is loved, then `Shell`: five tabs, each with its own `Navigator`, above the mini player. Pages load through `Loader`, which reloads when its key changes and needs a `Skeleton` with the shape of the loaded page. `CollectionPage.mix` makes a mix and keeps it under "Your mixes"; what it was made from counts as a weaker love in `library.taste` until the mix is deleted, but never becomes a vote. On the first visit of a day Home renews the playlists and then the daily mixes (`_CrateState._renew`); a daily mix goes the next day unless the user keeps it. A blend code (`lib/blend_code.dart`) holds a few judged artists and comes from a stranger, so it is read strictly. just_audio has no Linux or Windows support, so sound needs Android, iOS, macOS or web.

An `Episode` is a `Song`, so the player and mini player take both; it plays its own `audio` link, goes on from `library.placeIn`, and must never become a vote.

`lib/media_controls.dart` (`audio_service`) keeps audio going with the screen locked or the app closed, and mirrors `player` in Android's and iOS's music controls. `lib/home_widgets.dart` sends the player and the bet to the Android widgets (`Widgets.java`), which keep the last state for when the app is closed. Icons named only in Dart, also those of packages, must be listed in `res/raw/keep.xml`, or the release build drops them; the music controls then silently never appear. Their notification channel is made in `MainActivity.java`, because phones can hide the plugin's own, silent one on the lock screen; the app asks to show notifications when the first song plays.

**Spotify**: `lib/spotify.dart` calls Spotify from the app, not through the backend. It signs in with PKCE (no client secret; the redirect `tuneiq://spotify` is also in `AndroidManifest.xml` and the Spotify dashboard), looks each song up by title and artist, and makes a private playlist. The token is only kept in memory. The app ID is `SPOTIFY_CLIENT_ID` in `.env`, which git ignores: run and build with `--dart-define-from-file=.env`, and never put the ID in the code.

**Design**: greys, so the covers bring the colour, with one accent: the logo's gold (`tertiary` for text, `gold` for fills). Use `display()` from `lib/theme.dart` for headlines, `hugeicons` for icons (`filled()` for solid ones) and the "premium" 3D icons from 3dicons.co (CC0) in `assets/icons3d/`. Text on a `Backdrop` must be `onSurface`. The logo is drawn in `lib/widgets/logo.dart`, `assets/logo.svg` and `android/app/src/main/res/drawable/logo_*.xml`; the PNG icons are renders of the SVG.

The app calls `http://localhost:8000` unless built with `--dart-define=API_URL=...`; the backend binds to loopback only (`server.address`).
