package com.tuneiq.mix;

import static org.assertj.core.api.Assertions.assertThat;

import java.io.IOException;
import java.util.List;
import java.util.function.Predicate;
import org.junit.jupiter.api.Test;

class RecommenderTest {
    private static final Track SEED = track("Alpha", "rock", 1970, "guitar road night", 0.9);
    private static final Track CLOSE = track("Beta", "rock", 1980, "guitar road morning", 0.8);
    private static final Track FAR = track("Gamma", "jazz", 1950, "piano rain", 0.1);

    private static Track track(String artist, String genre, int year, String lyrics, double energy) {
        return new Track(artist, "a song", genre, year, lyrics, new double[] {0.5, energy});
    }

    private static Predicate<Track> by(String artist) {
        return track -> track.artist().equalsIgnoreCase(artist);
    }

    @Test
    void ranksBySimilarityAndLeavesOutTheArtist() {
        assertThat(new Recommender(List.of(FAR, SEED, CLOSE)).recommend(by("alpha"), 10)).containsExactly(CLOSE, FAR);
    }

    @Test
    void eachPartOfTheScoreCounts() {
        var lyrics = track("Lyrics", "jazz", 1950, "guitar road night", 0.1);
        var sound = track("Sound", "jazz", 1950, "piano rain", 0.9);
        var genre = track("Genre", "rock", 1950, "piano rain", 0.1);
        var year = track("Year", "jazz", 1970, "piano rain", 0.1);
        for (var better : List.of(lyrics, sound, genre, year)) {
            assertThat(new Recommender(List.of(FAR, better, SEED)).recommend(by("Alpha"), 1)).containsExactly(better);
        }
    }

    @Test
    void ignoresTheArtistsNameInOtherSongs() {
        var namesake = new Track("Delta", "Alpha Alpha", "jazz", 1950, "piano rain", new double[] {0.5, 0.1});
        assertThat(new Recommender(List.of(namesake, SEED, CLOSE)).recommend(by("Alpha"), 1)).containsExactly(CLOSE);
    }

    @Test
    void hasNothingForAnArtistOutsideTheDataset() {
        assertThat(new Recommender(List.of(FAR, SEED)).recommend(by("Alph"), 10)).isEmpty();
    }

    @Test
    void loadsTheWholeDataset() throws IOException {
        assertThat(new Recommender().recommend(by("The Beatles"), 10)).hasSize(10);
    }
}
