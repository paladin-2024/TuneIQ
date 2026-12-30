package com.tuneiq.music;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.test.web.client.match.MockRestRequestMatchers.requestTo;
import static org.springframework.test.web.client.response.MockRestResponseCreators.withSuccess;

import org.junit.jupiter.api.Test;
import org.springframework.http.MediaType;
import org.springframework.test.web.client.ExpectedCount;
import org.springframework.test.web.client.MockRestServiceServer;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientException;

class CatalogueTest {
    @Test
    void searchListsASongOnce() {
        var builder = RestClient.builder();
        var track = "{\"id\":%d,\"title_short\":\"%s\",\"artist\":{\"id\":%d}}";
        MockRestServiceServer.bindTo(builder).build()
                .expect(requestTo("https://api.deezer.com/search?limit=50&q=x"))
                .andRespond(withSuccess("{\"data\":[" + String.join(",", track.formatted(1, "Same", 7),
                        track.formatted(2, "SAME", 7), track.formatted(3, "Same", 8)) + "]}", MediaType.APPLICATION_JSON));
        assertThat(new Catalogue(builder).searchSongs("x")).extracting(Song::id).containsExactly(1L, 3L);
    }

    @Test
    void waitsWhenDeezerIsBusyAndCachesTheAnswer() {
        var builder = RestClient.builder();
        var deezer = MockRestServiceServer.bindTo(builder).build();
        deezer.expect(ExpectedCount.once(), requestTo("https://api.deezer.com/artist/1/top?limit=50"))
                .andRespond(withSuccess("{\"error\":{\"code\":4}}", MediaType.APPLICATION_JSON));
        deezer.expect(ExpectedCount.once(), requestTo("https://api.deezer.com/artist/1/top?limit=50"))
                .andRespond(withSuccess("""
                        {"data":[{"id":2,"title":"Song (Remaster)","title_short":"Song","preview":"",
                        "artist":{"id":1,"name":"A"},"album":{"cover_big":"c"}}]}""", MediaType.APPLICATION_JSON));
        deezer.expect(ExpectedCount.once(), requestTo("https://api.deezer.com/artist/9"))
                .andRespond(withSuccess("{\"error\":{\"code\":800}}", MediaType.APPLICATION_JSON));
        var client = new Catalogue(builder);
        assertThat(client.topSongs(1)).containsExactly(new Song(2, "Song", "A", 1, "c", false));
        assertThat(client.topSongs(1)).hasSize(1);
        assertThatThrownBy(() -> client.artist(9)).isInstanceOf(RestClientException.class);
        deezer.verify();
    }
}
