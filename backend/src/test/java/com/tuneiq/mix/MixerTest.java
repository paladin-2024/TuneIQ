package com.tuneiq.mix;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.anyInt;
import static org.mockito.ArgumentMatchers.argThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import com.tuneiq.music.Artist;
import com.tuneiq.music.Catalogue;
import com.tuneiq.music.Song;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.springframework.web.client.RestClientException;

class MixerTest {
    private static Song song(long id, String title, long artistId) {
        return new Song(id, title, "Artist " + artistId, artistId, "", true);
    }

    @Test
    void takesTurnsWithoutRepeatsOrTooMuchOfOneArtist() {
        var unplayable = new Song(9, "Silent", "Artist 9", 9, "", false);
        var first = List.of(song(1, "One", 1), song(2, "Two", 1), song(3, "Three", 1), unplayable);
        var second = List.of(song(4, "Four", 2), song(5, "ONE!", 1), song(6, "Six", 3));
        assertThat(Mixer.blend(List.of(first, second))).extracting(Song::id).containsExactly(1L, 4L, 2L, 6L);
    }

    @Test
    void addsTheModelsPicksAndSurvivesAFailedLookup() {
        var catalogue = mock(Catalogue.class);
        var recommender = mock(Recommender.class);
        when(catalogue.radio(7)).thenReturn(List.of(song(1, "Radio", 1)));
        when(catalogue.artist(7)).thenReturn(new Artist(7, "Seven", ""));
        when(recommender.recommend(any(), anyInt())).thenReturn(List.of(
                new Track("the artist 2", "pick (live)", "", 0, "", null), new Track("x", "y", "", 0, "", null)));
        when(catalogue.searchSongs("the artist 2 pick")).thenReturn(List.of(song(8, "Other", 2), song(2, "Pick", 2)));
        when(catalogue.searchSongs("x y")).thenThrow(new RestClientException("down"));
        assertThat(new Mixer(catalogue, recommender).mix(List.of(7L), List.of())).extracting(Song::id).containsExactly(1L, 2L);
    }

    @Test
    void keepsEveryChosenSongOnce() {
        var catalogue = mock(Catalogue.class);
        for (long id = 1; id <= 3; id++) {
            when(catalogue.song(id)).thenReturn(song(id, "Song " + id, 1));
        }
        when(catalogue.radio(1)).thenReturn(List.of(song(8, "SONG 2", 1), song(9, "Radio", 2)));
        assertThat(new Mixer(catalogue, mock(Recommender.class)).mix(List.of(), List.of(1L, 2L, 3L)))
                .extracting(Song::id).containsExactly(1L, 2L, 3L, 9L);
    }

    @Test
    void aSongMixStartsWithTheSongAndComparesThatSong() {
        var other = new Track("artist 1", "Other", "", 0, "", null);
        var seed = new Track("artist 1", "the seed", "", 0, "", null);
        var catalogue = mock(Catalogue.class);
        var recommender = mock(Recommender.class);
        when(catalogue.song(5)).thenReturn(song(5, "Seed", 1));
        when(catalogue.radio(1)).thenReturn(List.of(song(6, "Radio", 2)));
        when(recommender.recommend(argThat(p -> p != null && p.test(seed) && !p.test(other)), anyInt()))
                .thenReturn(List.of(new Track("artist 3", "Pick", "", 0, "", null)));
        when(catalogue.searchSongs("artist 3 Pick")).thenReturn(List.of(song(7, "Pick", 3)));
        assertThat(new Mixer(catalogue, recommender).mix(List.of(), List.of(5L)))
                .extracting(Song::id).containsExactly(5L, 7L, 6L);
    }
}
