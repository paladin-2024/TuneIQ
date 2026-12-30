# TuneIQ

A music app that learns your taste by ear: a Flutter app and a Spring Boot backend.

Choose your genres and judge ten short clips. The app then makes five playlists: Your sound, New for you, Discover, Hidden gems and Throwbacks. Every song says how well it should fit you and why, and every song you judge makes the next playlists better.

- **How far should it go?** A dial from familiar to surprising.
- **Score.** The app counts how often its predictions about you were right.
- **Today's bet.** One song a day it is surest you will love. You say who won.
- **Taste map.** The best known artists as stars, with you among them.
- **Blend.** Scan a friend's code and get a playlist you should both like.
- **Podcasts.** Charts by topic and search, with whole episodes that go on where you stopped, at the speed you like.
- **Home screen widgets** (Android). What is playing with a play button, and today's bet.
- **Made for today.** Up to three new mixes a day, one for each side of your taste, without songs from the last days. Keep the ones you like. The five playlists also renew every day.
- **Your mixes.** Pick up to five artists or songs on Home and get a playlist from them. Every mix is kept, and what you put in it also shapes your playlists.
- **Search, saved songs and Spotify.** Play 30-second previews of any song and add any playlist to your Spotify.

Artists, songs, covers and previews come from [Deezer's public API](https://developers.deezer.com/api), which needs no key but does need an internet connection. Podcasts come from Apple's public directory, and episodes play straight from their publisher.

## Run it## Run it

Backend (needs JDK 21 and `JAVA_HOME`), on port 8000:

```bash
cd backend
./mvnw spring-boot:run
```

App, in a second terminal:

```bash
adb reverse tcp:8000 tcp:8000   # Android only: lets the device reach the backend
flutter run
```

If port 8000 is taken, start the backend with `./mvnw spring-boot:run -Dspring-boot.run.arguments=--server.port=8765` and use `adb reverse tcp:8000 tcp:8765`.

A release is signed with the key named in `android/key.properties` (`storeFile`, `storePassword` and `keyAlias`; git ignores the file). Without it the debug key is used. Phones only take an update signed with the same key, so keep a copy of both.

To use a backend elsewhere: `flutter run --dart-define=API_URL=http://host:8000`. The backend listens on localhost only unless you set `server.address`.

### Add to Spotify

The button needs an app ID, which is free but takes a Spotify Premium account:

1. Create an app at [developer.spotify.com/dashboard](https://developer.spotify.com/dashboard), with the Web API and the redirect URI `tuneiq://spotify`.
2. Add up to five other people under User Management. Nobody else can use the button.
3. Put the Client ID in a file called `.env` next to this one, as `SPOTIFY_CLIENT_ID=...` (git ignores the file; the client secret is not needed), and run `flutter run --dart-define-from-file=.env`.

It works on Android, iOS and macOS.

## The model

Artists are close to each other when the same people listen to them. That is learned from the public listening histories of [ListenBrainz](https://listenbrainz.org) (CC0), without storing usernames. The result, `backend/src/main/resources/taste.bin.gz`, is in the repo, so you only need this to train it again (Python 3 with numpy):

```bash
cd model
python3 collect.py 4000      # hours; can be stopped and continued
python3 train.py             # tests it on listeners it has not seen
python3 train.py --write     # also writes taste.bin.gz
```

"More like this" uses a second model, which compares lyrics, sound, genre and release years across 28,372 songs (`backend/src/main/resources/tcc_ceds_music.csv`).

## Test

```bash
flutter test
cd backend && ./mvnw test
```
