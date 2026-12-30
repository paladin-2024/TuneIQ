package com.tuneiq.podcasts;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.hamcrest.Matchers.containsString;
import static org.hamcrest.Matchers.startsWith;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.requestTo;
import static org.springframework.test.web.client.response.MockRestResponseCreators.withServerError;
import static org.springframework.test.web.client.response.MockRestResponseCreators.withSuccess;

import org.junit.jupiter.api.Test;
import org.springframework.http.MediaType;
import org.springframework.test.web.client.MockRestServiceServer;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientException;

class PodcastsTest {
    private static final MediaType JAVASCRIPT = MediaType.parseMediaType("text/javascript; charset=utf-8");
    private static final String CHART = """
            {"feed":{"entry":{"im:name":{"label":"Café"},"im:artist":{"label":"A"},"id":{"attributes":{"im:id":"7"}},
            "im:image":[{"label":"https://x/55x55bb.png"},{"label":"https://x/170x170bb.png"}]}}}""";

    private final RestClient.Builder builder = RestClient.builder();
    private final MockRestServiceServer apple = MockRestServiceServer.bindTo(builder).build();
    private final Podcasts podcasts = new Podcasts(builder);

    @Test
    void usesAnotherChartWhenTheCountrysDoesNotAnswerAndKeepsIt() {
        apple.expect(requestTo("https://itunes.apple.com/rw/rss/toppodcasts/limit=48/genre=1303/json"))
                .andRespond(withServerError());
        apple.expect(requestTo("https://itunes.apple.com/us/rss/toppodcasts/limit=48/genre=1303/json"))
                .andRespond(withSuccess(CHART, JAVASCRIPT));
        assertThat(podcasts.top("1303", "rw"))
                .containsExactly(new Podcasts.Podcast(7, "Café", "A", "https://x/600x600bb.jpg"));
        assertThat(podcasts.top("1303", "us")).hasSize(1);
        apple.verify();
    }

    @Test
    void listsOnlyEpisodesThatCanBePlayed() {
        apple.expect(requestTo(startsWith("https://itunes.apple.com/lookup"))).andRespond(withSuccess("""
                {"results":[
                {"kind":"podcast","collectionId":7,"collectionName":"Show","artistName":"A","artworkUrl600":"c"},
                {"kind":"podcast-episode","trackId":1,"trackName":"One","episodeContentType":"audio","trackTimeMillis":61000,
                "episodeUrl":"http://x/1.mp3","artworkUrl600":"e","releaseDate":"2026-12-29T10:45:00Z","description":"About"},
                {"kind":"podcast-episode","trackId":2,"episodeContentType":"video","episodeUrl":"https://x/2.mp4"},
                {"kind":"podcast-episode","trackId":3,"episodeContentType":"audio"}]}""", JAVASCRIPT));
        var show = podcasts.show(7);
        assertThat(show.podcast().title()).isEqualTo("Show");
        assertThat(show.episodes()).containsExactly(new Podcasts.Episode(1, "One", 7, "Show", "e",
                "2026-12-29T10:45:00Z", 61, "About", "https://x/1.mp3"));
    }

    @Test
    void reportsAnswersItCannotUse() {
        apple.expect(requestTo(containsString("/search"))).andRespond(withSuccess("<html>", MediaType.TEXT_HTML));
        apple.expect(requestTo(containsString("/lookup"))).andRespond(withSuccess("{\"results\":[]}", JAVASCRIPT));
        assertThatThrownBy(() -> podcasts.search("x")).isInstanceOf(RestClientException.class);
        assertThatThrownBy(() -> podcasts.show(9)).isInstanceOf(RestClientException.class);
    }
}
