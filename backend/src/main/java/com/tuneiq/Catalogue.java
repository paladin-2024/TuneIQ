package com.tuneiq;

import java.net.http.HttpClient;
import java.time.Duration;
import java.time.Instant;
import java.util.Collections;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.stream.Stream;
import java.util.stream.StreamSupport;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.client.JdkClientHttpRequestFactory;
import org.springframework.stereotype.Service;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientException;
import tools.jackson.databind.JsonNode;

/** Artists, songs, covers and 30-second previews from Deezer's public API (no key, non-commercial use). */
@Service
class Catalogue {
    private static final Duration FRESH = Duration.ofMinutes(10);
    private static final int CACHE_SIZE = 1000;
    private static final int TOO_MANY_REQUESTS = 4;

    private record Cached(JsonNode body, Instant at) {
    }

    private final RestClient http;
    private final Map<String, Cached> cache = Collections.synchronizedMap(new LinkedHashMap<>(16, 0.75f, true) {
        @Override
        protected boolean removeEldestEntry(Map.Entry<String, Cached> eldest) {
            return size() > CACHE_SIZE;
        }
    });

    @Autowired
    Catalogue() {
        this(RestClient.builder().requestFactory(requestFactory()));
    }

    Catalogue(RestClient.Builder builder) {
        http = builder.baseUrl("https://api.deezer.com").build();
    }

    private static JdkClientHttpRequestFactory requestFactory() {
        var factory = new JdkClientHttpRequestFactory(
                HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5)).build());
        factory.setReadTimeout(Duration.ofSeconds(8));
        return factory;
    }

    List<Artist> searchArtists(String query) {
        return artists(get("/search/artist?limit=12&q={query}", query));
    }

    /** Deezer lists a song once per album it is on; this keeps the first. */
    List<Song> searchSongs(String query) {
        var seen = new HashSet<String>();
        return songs(get("/search?limit=50&q={query}", query)).stream()
                .filter(song -> seen.add(song.artistId() + song.title().toLowerCase(Locale.ROOT))).toList();
    }

    Artist artist(long id) {
        return toArtist(get("/artist/{id}", id));
    }

    Song song(long id) {
        return toSong(get("/track/{id}", id));
    }

    List<Song> topSongs(long artistId) {
        return songs(get("/artist/{id}/top?limit=50", artistId));
    }

    List<Artist> similarArtists(long artistId) {
        return artists(get("/artist/{id}/related?limit=12", artistId));
    }

    /** Songs by the artist and by similar ones, different each time: never cached, so a mix can be refreshed. */
    List<Song> radio(long artistId) {
        return songs(fetch("/artist/{id}/radio?limit=25", artistId));
    }

    /** An album, single or EP. The date is empty when Deezer does not know it. */
    record Release(long id, String date, String cover) {
    }

    List<Release> releases(long artistId) {
        return stream(get("/artist/{id}/albums?limit=100", artistId)).map(album -> new Release(
                album.path("id").asLong(), album.path("release_date").asString(),
                album.path("cover_big").asString())).toList();
    }

    List<Song> songs(Release release) {
        return songs(get("/album/{id}/tracks?limit=30", release.id())).stream().map(song -> new Song(song.id(),
                song.title(), song.artist(), song.artistId(), release.cover(), song.playable())).toList();
    }

    /** The source is a path such as "/playlist/1" or "/chart/0". */
    List<Song> sourceSongs(String source) {
        return songs(get(source + "/tracks?limit=100", ""));
    }

    List<Artist> sourceArtists(String source) {
        return stream(get(source + "/tracks?limit=100", ""))
                .map(track -> toArtist(track.path("artist"))).distinct().toList();
    }

    /** Preview links expire after a few minutes, so this is never cached. */
    String preview(long songId) {
        return fetch("/track/{id}", songId).path("preview").asString();
    }

    private List<Song> songs(JsonNode body) {
        return stream(body).map(Catalogue::toSong).toList();
    }

    private static Song toSong(JsonNode track) {
        return new Song(
                track.path("id").asLong(),
                track.path("title_short").asString(track.path("title").asString()),
                track.path("artist").path("name").asString(),
                track.path("artist").path("id").asLong(),
                track.path("album").path("cover_big").asString(),
                !track.path("preview").asString().isEmpty());
    }

    private List<Artist> artists(JsonNode body) {
        return stream(body).map(Catalogue::toArtist).toList();
    }

    private static Artist toArtist(JsonNode artist) {
        return new Artist(artist.path("id").asLong(), artist.path("name").asString(),
                artist.path("picture_big").asString());
    }

    private static Stream<JsonNode> stream(JsonNode body) {
        return StreamSupport.stream(body.path("data").spliterator(), false);
    }

    private JsonNode get(String path, Object variable) {
        var key = path + variable;
        var cached = cache.get(key);
        if (cached != null && cached.at.plus(FRESH).isAfter(Instant.now())) {
            return cached.body;
        }
        var body = fetch(path, variable);
        cache.put(key, new Cached(body, Instant.now()));
        return body;
    }

    /** Deezer reports errors with status 200, and allows 50 requests in 5 seconds. */
    private JsonNode fetch(String path, Object variable) {
        for (int attempt = 1; ; attempt++) {
            var body = http.get().uri(path, variable).retrieve().body(JsonNode.class);
            var error = body == null ? null : body.get("error");
            if (body != null && error == null) {
                return body;
            }
            if (attempt == 4 || error == null || error.path("code").asInt() != TOO_MANY_REQUESTS) {
                throw new RestClientException("Deezer: " + error);
            }
            try {
                Thread.sleep(Duration.ofMillis(1500));
            } catch (InterruptedException e) {
                Thread.currentThread().interrupt();
                throw new RestClientException("Interrupted", e);
            }
        }
    }
}
