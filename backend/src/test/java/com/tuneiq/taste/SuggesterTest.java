package com.tuneiq.taste;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import com.tuneiq.music.Artist;
import com.tuneiq.music.Catalogue;
import com.tuneiq.music.Song;
import com.tuneiq.taste.Suggester.Vote;
import java.util.List;
import java.util.Set;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.web.client.RestClientException;

class SuggesterTest {
    private final Catalogue catalogue = mock(Catalogue.class);
    private final Taste taste = new Taste(List.of(
            new Taste.Known("Rock One", 0.5f, 0, 0, new float[] {1, 0}),
            new Taste.Known("The Rock Two", 0.4f, 0.1f, 0, new float[] {0.96f, 0.28f}),
            new Taste.Known("Jazz", 0.3f, 1, 1, new float[] {0, 1})), 5, 0);
    private final Suggester suggester = new Suggester(catalogue, taste);

    private static Song song(long id, String artist) {
        return new Song(id, "Song " + id, artist, id, "", true);
    }

    @BeforeEach
    void songs() {
        when(catalogue.sourceSongs("/x")).thenReturn(List.of(song(1, "Rock One"), song(2, "Rock Two"), song(3, "Jazz")));
    }

    @Test
    void asksAboutWhatItKnowsLeast() {
        assertThat(suggester.next(List.of("/x"), List.of())).contains(song(1, "Rock One"));
        assertThat(suggester.next(List.of("/x"), List.of(new Vote(1, 1, "Rock One", 1)))).contains(song(3, "Jazz"));
    }

    @Test
    void playlistsShareNoSongLeaveOutJudgedOnesAndSayWhy() {
        var today = java.time.LocalDate.now().toString();
        when(catalogue.radio(1)).thenReturn(List.of(song(1, "Rock One"), song(2, "Rock Two"), song(20, "Jazz")));
        when(catalogue.searchArtists("The Rock Two")).thenReturn(List.of(new Artist(7, "Other", ""), new Artist(2, "Rock Two", "")));
        when(catalogue.topSongs(2)).thenReturn(List.of(new Song(40, "Guest", "Rock One", 1, "", true), song(2, "Rock Two")));
        var fresh = new Catalogue.Release(5, today, "");
        var old = new Catalogue.Release(6, "1999-01-01", "");
        when(catalogue.releases(1)).thenReturn(List.of(old, fresh));
        when(catalogue.songs(fresh)).thenReturn(List.of(new Song(30, "New", "Rock One", 1, "", true)));
        when(catalogue.songs(old)).thenReturn(List.of(new Song(31, "Old", "Rock One", 1, "", true)));
        when(catalogue.releases(2)).thenThrow(new RestClientException("down"));

        var lists = suggester.playlists(List.of(new Vote(1, 1, "Rock One", 1), new Vote(3, 3, "Jazz", -1)), 0, Set.of());
        assertThat(lists.newForYou()).extracting(pick -> pick.song().id()).containsExactly(30L);
        assertThat(lists.throwbacks()).extracting(pick -> pick.song().id()).containsExactly(31L);
        var all = java.util.stream.Stream.of(lists.yourSound(), lists.newForYou(), lists.discover(), lists.hiddenGems(),
                lists.throwbacks()).flatMap(List::stream).toList();
        assertThat(all).extracting(pick -> pick.song().id()).doesNotHaveDuplicates().doesNotContain(1L, 40L).contains(2L);
        assertThat(all).filteredOn(pick -> pick.song().artist().equals("Rock Two")).isNotEmpty()
                .allSatisfy(pick -> assertThat(pick.because()).containsExactly("Rock One"))
                .allSatisfy(pick -> assertThat(pick.match()).isGreaterThan(50));
        assertThat(lists.yourSound()).filteredOn(pick -> pick.song().artist().equals("Jazz"))
                .allSatisfy(pick -> assertThat(pick.match()).isLessThan(50));
    }

    @Test
    void everyLovedArtistGetsAShare() {
        when(catalogue.radio(1)).thenReturn(List.of(song(2, "Rock Two"), song(11, "Rock One"), song(12, "Rock One")));
        when(catalogue.radio(3)).thenReturn(List.of(song(13, "Jazz"), song(14, "Jazz")));
        var votes = List.of(new Vote(1, 1, "Rock One", 1), new Vote(5, 2, "Rock Two", 1), new Vote(3, 3, "Jazz", 1));
        assertThat(suggester.playlists(votes, 0, Set.of()).yourSound().subList(0, 3)).extracting(pick -> pick.song().artist())
                .containsExactlyInAnyOrder("Rock One", "Rock Two", "Jazz");
    }

    @Test
    void recentSongsComeLast() {
        when(catalogue.radio(1)).thenReturn(List.of(song(11, "Rock One"), song(12, "Rock One")));
        var votes = List.of(new Vote(1, 1, "Rock One", 1));
        assertThat(suggester.playlists(votes, 0, Set.of(11L)).yourSound()).extracting(pick -> pick.song().id())
                .containsExactly(12L, 11L);
    }

    @Test
    void aDailyMixForEachSideWithoutRecentOrRefusedSongs() {
        when(catalogue.radio(1)).thenReturn(List.of(new Song(11, "New", "Rock One", 1, "", true),
                new Song(12, "Recent", "Rock One", 1, "", true)));
        when(catalogue.radio(3)).thenReturn(List.of(new Song(13, "Blue", "Jazz", 3, "", true)));
        var votes = List.of(new Vote(1, 1, "Rock One", 1), new Vote(3, 3, "Jazz", 1), new Vote(2, 2, "Rock Two", -0.3));
        when(catalogue.searchArtists("The Rock Two")).thenReturn(List.of(new Artist(2, "Rock Two", "")));
        when(catalogue.topSongs(2)).thenReturn(List.of(new Song(14, "Refused", "Rock Two", 2, "", true)));

        var mixes = suggester.daily(votes, Set.of(12L));
        assertThat(mixes).extracting(Suggester.Daily::artists)
                .containsExactlyInAnyOrder(List.of("Rock One"), List.of("Jazz"));
        assertThat(mixes).flatExtracting(Suggester.Daily::songs).extracting(pick -> pick.song().id())
                .containsExactlyInAnyOrder(11L, 13L);
    }

    @Test
    void theMapPutsYouAmongWhatYouLove() {
        assertThat(suggester.sky(List.of()).you()).isNull();
        var sky = suggester.sky(List.of(new Vote(1, 1, "Rock One", 1), new Vote(3, 3, "Jazz", -1)));
        assertThat(sky.stars()).extracting(Suggester.Star::artist).containsExactly("Rock One", "The Rock Two", "Jazz");
        assertThat(sky.you().artist()).isIn("Rock One", "The Rock Two");
    }

    @Test
    void aBlendLeavesOutWhatOneOfThemDislikes() {
        when(catalogue.radio(1)).thenReturn(List.of(song(3, "Jazz"), song(2, "Rock Two")));
        when(catalogue.radio(3)).thenReturn(List.of(song(3, "Jazz"), song(2, "Rock Two")));
        var mine = List.of(new Vote(1, 1, "Rock One", 1), new Vote(3, 3, "Jazz", -1));
        assertThat(suggester.blend(mine, List.of(new Vote(3, 3, "Jazz", 1)))).extracting(Suggester.Pick::song)
                .containsExactly(song(2, "Rock Two"));
    }

    @Test
    void endsWhenEveryArtistWasHeard() {
        var votes = List.of(new Vote(1, 1, "Rock One", 1), new Vote(2, 2, "Rock Two", 1), new Vote(3, 3, "Jazz", -1));
        assertThat(suggester.next(List.of("/x"), votes)).isEmpty();
    }

    @Test
    void placesAnUnknownArtistAmongSimilarOnes() {
        when(catalogue.similarArtists(9)).thenReturn(List.of(new Artist(3, "Jazz", ""), new Artist(8, "Nobody", "")));
        var profile = suggester.profile(List.of(new Vote(9, 9, "New Name", 1)));
        assertThat(profile.liking(new float[] {0, 1})).isGreaterThan(0.4);
        assertThat(profile.liking(new float[] {1, 0})).isZero();
        when(catalogue.similarArtists(9)).thenThrow(new RestClientException("down"));
        assertThat(suggester.profile(List.of(new Vote(9, 9, "New Name", 1))).liking(new float[] {0, 1})).isZero();
    }

    @Test
    void learnsFromBothAnswersAndGetsSurer() {
        var profile = suggester.profile(List.of(new Vote(1, 1, "Rock One", 1), new Vote(3, 3, "Jazz", -1)));
        assertThat(profile.liking(new float[] {1, 0})).isPositive();
        assertThat(profile.liking(new float[] {0, 1})).isNegative();
        assertThat(suggester.profile(List.of()).doubt(new float[] {1, 0})).isEqualTo(1);
        assertThat(profile.doubt(new float[] {1, 0})).isBetween(0.6, 0.8);
    }
}
