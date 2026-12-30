package com.tuneiq.mix;

import com.tuneiq.common.Names;
import com.tuneiq.music.Catalogue;
import com.tuneiq.music.Song;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Optional;
import java.util.concurrent.Callable;
import java.util.concurrent.ExecutionException;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.function.Function;
import org.springframework.stereotype.Service;
import org.springframework.web.client.RestClientException;

/** Makes a mix for a few artists and songs from the catalogue's radio and, for those it knows, the recommender. */
@Service
public class Mixer {
    private static final int MIX_SIZE = 30;
    private static final int SONGS_PER_ARTIST = 2;
    /** Shared by the artists and songs of one mix: each pick costs a catalogue search. */
    private static final int MODEL_PICKS = 10;

    private final Catalogue catalogue;
    private final Recommender recommender;
    private final ExecutorService threads = Executors.newVirtualThreadPerTaskExecutor();

    Mixer(Catalogue catalogue, Recommender recommender) {
        this.catalogue = catalogue;
        this.recommender = recommender;
    }

    /** The chosen songs come first, however many are by one artist. */
    public List<Song> mix(List<Long> artistIds, List<Long> songIds) {
        var chosen = parallel(songIds, id -> () -> catalogue.song(id));
        int picks = Math.max(2, MODEL_PICKS / (artistIds.size() + songIds.size()));
        var sources = new ArrayList<Callable<List<Song>>>();
        for (var song : chosen) {
            sources.add(() -> songPicks(song, picks));
            sources.add(() -> catalogue.radio(song.artistId()));
        }
        for (long id : artistIds) {
            sources.add(() -> catalogue.radio(id));
            sources.add(() -> artistPicks(catalogue.artist(id).name(), picks));
        }
        var mix = new ArrayList<>(chosen.stream().filter(Song::playable).toList());
        blend(parallel(sources, Function.identity())).stream()
                .filter(song -> chosen.stream().noneMatch(c -> c.artistId() == song.artistId()
                        && Names.same(c.title(), song.title())))
                .limit(MIX_SIZE - mix.size())
                .forEach(mix::add);
        return mix;
    }

    private List<Song> artistPicks(String artist, int limit) {
        return find(recommender.recommend(track -> track.artist().equalsIgnoreCase(artist), limit));
    }

    /** Falls back to the artist when the dataset does not have the song. */
    private List<Song> songPicks(Song song, int limit) {
        var tracks = recommender.recommend(track -> track.artist().equalsIgnoreCase(song.artist())
                && Names.same(track.name(), song.title()), limit);
        return tracks.isEmpty() ? artistPicks(song.artist(), limit) : find(tracks);
    }

    private List<Song> find(List<Track> tracks) {
        return parallel(tracks, track -> () -> find(track)).stream().flatMap(Optional::stream).toList();
    }

    private Optional<Song> find(Track track) {
        var title = track.name().replaceAll("\\(.*?\\)", "").trim();
        try {
            return catalogue.searchSongs(track.artist() + " " + title).stream()
                    .filter(song -> Names.same(song.artist(), track.artist()) && Names.same(song.title(), title))
                    .findFirst();
        } catch (RestClientException e) {
            return Optional.empty(); // one missing pick is no reason to lose the mix
        }
    }

    /** Takes one song from each source in turn, without repeats or too much of one artist. */
    static List<Song> blend(List<List<Song>> sources) {
        var mix = new ArrayList<Song>();
        var seen = new HashSet<String>();
        var perArtist = new HashMap<Long, Integer>();
        int longest = sources.stream().mapToInt(List::size).max().orElse(0);
        for (int i = 0; i < longest; i++) {
            for (var source : sources) {
                if (i >= source.size() || mix.size() == MIX_SIZE) {
                    continue;
                }
                var song = source.get(i);
                if (song.playable() && perArtist.getOrDefault(song.artistId(), 0) < SONGS_PER_ARTIST
                        && seen.add(Names.plain(song.title()) + "/" + song.artistId())) {
                    perArtist.merge(song.artistId(), 1, Integer::sum);
                    mix.add(song);
                }
            }
        }
        return mix;
    }

    private <T, R> List<R> parallel(List<T> items, Function<T, Callable<R>> task) {
        List<Future<R>> futures = items.stream().map(item -> threads.submit(task.apply(item))).toList();
        var results = new ArrayList<R>();
        for (var future : futures) {
            try {
                results.add(future.get());
            } catch (ExecutionException e) {
                throw e.getCause() instanceof RuntimeException cause ? cause : new IllegalStateException(e.getCause());
            } catch (InterruptedException e) {
                Thread.currentThread().interrupt();
                throw new IllegalStateException(e);
            }
        }
        return results;
    }
}
