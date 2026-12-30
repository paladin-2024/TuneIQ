package com.tuneiq.api;

import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.tuneiq.music.Artist;
import com.tuneiq.music.Catalogue;
import com.tuneiq.music.Song;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.MediaType;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.web.client.RestClientException;

@SpringBootTest
@AutoConfigureMockMvc
class MusicApiTest {
    @Autowired
    private MockMvc mvc;
    @MockitoBean
    private Catalogue catalogue;

    @Test
    void searchReturnsTheFieldsTheAppReads() throws Exception {
        when(catalogue.searchArtists("tems")).thenReturn(List.of(new Artist(1, "Tems", "photo")));
        when(catalogue.searchSongs("tems")).thenReturn(List.of(new Song(2, "Me & U", "Tems", 1, "cover", true)));
        mvc.perform(get("/search").param("query", " tems ")).andExpect(status().isOk())
                .andExpect(jsonPath("$.artists[0].photo").value("photo"))
                .andExpect(jsonPath("$.songs[0].artist_id").value(1))
                .andExpect(jsonPath("$.songs[0].playable").value(true));
    }

    @Test
    void rejectsBadRequestsAndReportsAnUnavailableCatalogue() throws Exception {
        mvc.perform(get("/search").param("query", " ")).andExpect(status().isBadRequest());
        mvc.perform(get("/genres/polka")).andExpect(status().isNotFound());
        mvc.perform(get("/podcasts/top/polka")).andExpect(status().isNotFound());
        mvc.perform(get("/podcasts/top/all").param("country", "../x")).andExpect(status().isBadRequest());
        mvc.perform(get("/podcasts/search").param("query", " ")).andExpect(status().isBadRequest());
        mvc.perform(get("/mix").param("artists", "1,2,3").param("songs", "4,5,6")).andExpect(status().isBadRequest());
        mvc.perform(get("/mix")).andExpect(status().isBadRequest());
        when(catalogue.preview(5)).thenThrow(new RestClientException("down"));
        mvc.perform(get("/songs/5/preview")).andExpect(status().isBadGateway());
    }

    @Test
    void asksAndSuggestsFromVotes() throws Exception {
        when(catalogue.sourceSongs("/chart/0")).thenReturn(List.of(new Song(2, "Yellow", "Coldplay", 1, "cover", true)));
        mvc.perform(post("/taste/next").contentType(MediaType.APPLICATION_JSON).content("{}")).andExpect(status().isOk())
                .andExpect(jsonPath("$.song.artist").value("Coldplay"));
        when(catalogue.radio(1)).thenReturn(List.of(new Song(3, "Clocks", "Coldplay", 1, "cover", true)));
        var vote = "{\"votes\":[{\"song_id\":2,\"artist_id\":1,\"artist\":\"Coldplay\",\"value\":%d}]}";
        mvc.perform(post("/playlists").contentType(MediaType.APPLICATION_JSON).content(vote.formatted(1)))
                .andExpect(status().isOk()).andExpect(jsonPath("$.your_sound[0].song.title").value("Clocks"))
                .andExpect(jsonPath("$.your_sound[0].because[0]").value("Coldplay"));
        mvc.perform(post("/playlists").contentType(MediaType.APPLICATION_JSON).content(vote.formatted(-1)))
                .andExpect(status().isBadRequest());
        mvc.perform(post("/daily").contentType(MediaType.APPLICATION_JSON).content(vote.formatted(1)))
                .andExpect(status().isOk()).andExpect(jsonPath("$.mixes[0].artists[0]").value("Coldplay"))
                .andExpect(jsonPath("$.mixes[0].songs[0].song.title").value("Clocks"));
        mvc.perform(post("/daily").contentType(MediaType.APPLICATION_JSON).content(vote.formatted(-1)))
                .andExpect(status().isBadRequest());
    }
}
