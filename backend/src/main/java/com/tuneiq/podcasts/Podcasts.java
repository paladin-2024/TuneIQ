package com.tuneiq.podcasts;

import com.tuneiq.common.AnswerCache;
import com.tuneiq.music.Catalogue;
import java.time.Duration;
import java.util.List;
import java.util.stream.Stream;
import java.util.stream.StreamSupport;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientException;
import tools.jackson.core.JacksonException;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.json.JsonMapper;

/** Podcasts from Apple's public directory (no key, about 20 requests a minute). The app plays them from the publisher. */
@Service
public class Podcasts {
    public record Podcast(long id, String title, String author, String cover) {
    }

    /** @param date such as 2026-12-29T10:45:00Z, @param seconds 0 when unknown, @param audio the whole episode */
    public record Episode(long id, String title, long podcastId, String podcast, String cover, String date, long seconds,
            String about, String audio) {
    }

    public record Show(Podcast podcast, List<Episode> episodes) {
    }

    /** Apple's chart when a country has none, or none that answers. */
    private static final String FALLBACK_COUNTRY = "us";

    private final JsonMapper json = JsonMapper.builder().build();
    private final AnswerCache cache = new AnswerCache(Duration.ofHours(1));
    private final RestClient http;

    @Autowired
    Podcasts() {
        this(RestClient.builder().requestFactory(Catalogue.requestFactory()));
    }

    Podcasts(RestClient.Builder builder) {
        http = builder.baseUrl("https://itunes.apple.com").build();
    }

    public List<Podcast> search(String query) {
        return stream(get("/search?media=podcast&limit=30&term={query}", query).path("results"))
                .map(Podcasts::toPodcast).toList();
    }

    /** @param genre Apple's number for a topic, or empty for all, @param country two small letters */
    public List<Podcast> top(String genre, String country) {
        try {
            var chart = chart(genre, country);
            if (!chart.isEmpty() || country.equals(FALLBACK_COUNTRY)) {
                return chart;
            }
        } catch (RestClientException e) {
            if (country.equals(FALLBACK_COUNTRY)) {
                throw e;
            }
        }
        return chart(genre, FALLBACK_COUNTRY);
    }

    private List<Podcast> chart(String genre, String country) {
        var path = "/{country}/rss/toppodcasts/limit=48" + (genre.isEmpty() ? "" : "/genre=" + genre) + "/json";
        return stream(get(path, country).path("feed").path("entry")).map(entry -> new Podcast(
                entry.path("id").path("attributes").path("im:id").asLong(),
                entry.path("im:name").path("label").asString(),
                entry.path("im:artist").path("label").asString(),
                stream(entry.path("im:image")).reduce((a, b) -> b).map(image -> image.path("label").asString())
                        .orElse("").replaceFirst("/\\d+x\\d+bb\\.\\w+$", "/600x600bb.jpg"))).toList();
    }

    /** shortcut: the newest 100 episodes, page through the publisher's feed when people ask for older ones. */
    public Show show(long id) {
        var results = stream(get("/lookup?media=podcast&entity=podcastEpisode&limit=100&id={id}", id).path("results"))
                .toList();
        var podcast = results.stream().filter(result -> result.path("kind").asString().equals("podcast")).findFirst()
                .map(Podcasts::toPodcast).orElseThrow(() -> new RestClientException("Apple has no podcast " + id));
        return new Show(podcast, results.stream()
                .filter(result -> result.path("episodeContentType").asString().equals("audio")
                        && result.path("episodeUrl").asString().startsWith("http"))
                .map(episode -> new Episode(episode.path("trackId").asLong(), episode.path("trackName").asString(),
                        podcast.id(), podcast.title(), cover(episode), episode.path("releaseDate").asString(),
                        episode.path("trackTimeMillis").asLong() / 1000, episode.path("description").asString(),
                        // Phones refuse plain http.
                        episode.path("episodeUrl").asString().replaceFirst("^http:", "https:")))
                .toList());
    }

    private static Podcast toPodcast(JsonNode podcast) {
        return new Podcast(podcast.path("collectionId").asLong(), podcast.path("collectionName").asString(),
                podcast.path("artistName").asString(), cover(podcast));
    }

    private static String cover(JsonNode item) {
        return item.path("artworkUrl600").asString();
    }

    /** A chart with one podcast holds it without a list around it. */
    private static Stream<JsonNode> stream(JsonNode items) {
        return items.isObject() ? Stream.of(items) : StreamSupport.stream(items.spliterator(), false);
    }

    /** Apple calls its JSON JavaScript, so it is read by hand. */
    private JsonNode get(String path, Object variable) {
        return cache.get(path + variable, () -> {
            var body = http.get().uri(path, variable).retrieve().body(byte[].class);
            try {
                return json.readTree(body == null ? new byte[0] : body);
            } catch (JacksonException e) {
                throw new RestClientException("Apple did not send JSON", e);
            }
        });
    }
}
