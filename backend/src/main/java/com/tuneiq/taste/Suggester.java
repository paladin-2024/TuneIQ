package com.tuneiq.taste;

import com.tuneiq.common.Names;
import com.tuneiq.music.Artist;
import com.tuneiq.music.Catalogue;
import com.tuneiq.music.Song;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Collections;
import java.util.Comparator;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.CompletionException;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.function.Function;
import java.util.function.ToDoubleFunction;
import java.util.stream.Collectors;
import java.util.stream.IntStream;
import java.util.stream.Stream;
import org.springframework.stereotype.Service;
import org.springframework.web.client.RestClientException;

/** Chooses songs for someone from their votes. The votes come with every request: nothing about anyone is kept here. */
@Service
public class Suggester {
    /** Artists the taste model does not have cost a catalogue request each. */
    private static final int LOOKUPS = 6;

    /** @param value 1 for love, -1 for not for me, and less for weaker signs such as a skip */
    public record Vote(long songId, long artistId, String artist, double value) {
    }

    /** @param match 0 to 100, @param because the loved artists that speak most for it */
    public record Pick(Song song, int match, List<String> because) {
    }

    public record Playlists(List<Pick> yourSound, List<Pick> newForYou, List<Pick> discover, List<Pick> hiddenGems,
            List<Pick> throwbacks) {
    }

    private static final int PLAYLIST_SIZE = 20;
    private static final int SONGS_PER_ARTIST = 2;
    private static final int NEAR_ARTISTS = 12;
    private static final int DAILY_MIXES = 3;

    private final ExecutorService threads = Executors.newVirtualThreadPerTaskExecutor();
    private final Catalogue catalogue;
    private final Taste taste;

    Suggester(Catalogue catalogue, Taste taste) {
        this.catalogue = catalogue;
        this.taste = taste;
    }

    /** The song whose answer teaches the most, leaning towards what the person may like; none when all were heard. */
    public Optional<Song> next(List<String> sources, List<Vote> votes) {
        var profile = profile(votes);
        var heard = votes.stream().map(Vote::artistId).collect(Collectors.toSet());
        Song best = null;
        double bestScore = Double.NEGATIVE_INFINITY;
        var pools = parallel(sources, source -> List.of(catalogue.sourceSongs(source)));
        var candidates = interleave(pools).stream()
                .filter(song -> song.playable() && heard.add(song.artistId())).toList();
        var placed = vectors(Stream.concat(
                candidates.stream().filter(song -> taste.find(song.artist()).isPresent()),
                candidates.stream().filter(song -> taste.find(song.artist()).isEmpty()).limit(LOOKUPS)).toList());
        for (var song : candidates) {
            var vector = placed.get(song.artistId());
            if (vector == null) {
                continue;
            }
            double score = profile.doubt(vector) + 0.3 * profile.liking(vector);
            if (score > bestScore + 1e-6) {
                best = song;
                bestScore = score;
            }
        }
        return Optional.ofNullable(best);
    }

    /** @param match 0 to 100 */
    public record Star(String artist, float x, float y, float known, int match) {
    }

    /** @param you the star in the middle of what the person would love most; null without votes */
    public record Sky(List<Star> stars, Star you) {
    }

    public Sky sky(List<Vote> votes) {
        var profile = profile(votes);
        Function<Taste.Known, Star> star = artist -> new Star(artist.name(), artist.x(), artist.y(), artist.known(),
                taste.match(profile.liking(artist.vector())));
        var stars = taste.best(artist -> artist.onMap() ? artist.known() : Double.NEGATIVE_INFINITY, Integer.MAX_VALUE)
                .stream().map(star).toList();
        if (votes.stream().noneMatch(vote -> vote.value() > 0)) {
            return new Sky(stars, null);
        }
        var favourites = taste.best(artist -> artist.onMap() ? profile.liking(artist.vector())
                : Double.NEGATIVE_INFINITY, 15);
        // Not their average: between two tastes there may be nothing.
        var middle = favourites.stream().min(Comparator.comparingDouble(a -> favourites.stream()
                .mapToDouble(b -> Math.hypot(a.x() - b.x(), a.y() - b.y())).sum()));
        return new Sky(stars, middle.map(star).orElse(null));
    }

    /** Songs for two people. A song counts as much as the one who likes it least. */
    public List<Pick> blend(List<Vote> mine, List<Vote> theirs) {
        var me = profile(mine);
        var them = profile(theirs);
        ToDoubleFunction<float[]> score = v -> Math.min(me.liking(v), them.liking(v));
        var judged = Stream.concat(mine.stream(), theirs.stream()).collect(Collectors.toMap(
                vote -> Names.plain(vote.artist()), Vote::value, Math::min));
        // What one of them loves is welcome, unless the other said no.
        var near = lookUp(taste.best(artist -> judged.getOrDefault(Names.plain(artist.name()), 0.0) < 0
                ? Double.NEGATIVE_INFINITY : score.applyAsDouble(artist.vector()), NEAR_ARTISTS * 2));
        var radio = songs(Stream.concat(loved(mine).limit(3), loved(theirs).limit(3)).distinct().toList(),
                artist -> catalogue.radio(artist.id()));
        var songs = Stream.concat(songs(near, this::ownSongs).stream(), radio.stream())
                .filter(song -> judged.getOrDefault(Names.plain(song.artist()), 0.0) >= 0).toList();
        var vectors = vectors(songs);
        return choose(songs, me, score, 0, vectors, new HashSet<>(), Set.of(), me::main).stream().map(pick -> {
            var vector = vectors.get(pick.song().artistId());
            var because = Stream.concat(me.reasons(vector).stream().limit(1).map(me::name),
                    them.reasons(vector).stream().limit(1).map(them::name)).distinct().toList();
            return new Pick(pick.song(), taste.match(score.applyAsDouble(vector)), because);
        }).toList();
    }

    private static Stream<Artist> loved(List<Vote> votes) {
        return votes.reversed().stream().filter(vote -> vote.value() > 0)
                .map(vote -> new Artist(vote.artistId(), vote.artist(), "")).distinct();
    }

    /**
     * Five playlists, closest match first, that share no song. A list is shorter, or empty, when little fits it.
     *
     * @param recent songs from the last days, which only come when nothing else is left
     */
    public Playlists playlists(List<Vote> votes, double adventure, Set<Long> recent) {
        var profile = profile(votes);
        ToDoubleFunction<float[]> score = v -> profile.liking(v) + Math.clamp(adventure, 0, 1) * 0.6 * profile.doubt(v);
        var judged = votes.stream().map(vote -> Names.plain(vote.artist())).collect(Collectors.toSet());
        var loved = loved(votes).limit(5).toList();

        ToDoubleFunction<Taste.Known> unjudged = artist -> judged.contains(Names.plain(artist.name()))
                ? Double.NEGATIVE_INFINITY : score.applyAsDouble(artist.vector());
        var near = lookUp(share(taste.best(unjudged, NEAR_ARTISTS * 12),
                artist -> profile.main(artist.vector())).limit(NEAR_ARTISTS).toList());
        double rare = taste.fame(0.5);
        var unknown = lookUp(share(taste.best(artist -> artist.known() > rare
                ? Double.NEGATIVE_INFINITY : unjudged.applyAsDouble(artist), NEAR_ARTISTS * 6),
                artist -> profile.main(artist.vector())).limit(NEAR_ARTISTS).toList());

        var radio = songs(loved, artist -> catalogue.radio(artist.id()));
        var discover = songs(near, this::ownSongs);
        var gems = songs(unknown, this::ownSongs);
        var both = Stream.concat(loved.stream(), near.stream()).limit(NEAR_ARTISTS).toList();
        var today = LocalDate.now();
        var fresh = songs(both, artist -> released(artist, today.minusYears(1).toString(), "9999"));
        var old = songs(both, artist -> released(artist, "1900", today.minusYears(10).toString()));

        // The lists with the fewest candidates choose first.
        var used = votes.stream().map(Vote::songId).collect(Collectors.toCollection(HashSet::new));
        var vectors = vectors(Stream.of(radio, fresh, old, gems, discover).flatMap(List::stream).toList());
        int least = (int) (60 - 40 * Math.clamp(adventure, 0, 1));
        Function<List<Song>, List<Pick>> choose = songs -> choose(songs, profile, score, least, vectors, used, recent,
                profile::main);
        var throwbacks = choose.apply(old);
        var newest = choose.apply(fresh);
        var hidden = choose.apply(gems);
        var found = choose.apply(discover);
        return new Playlists(choose.apply(radio), newest, found, hidden, throwbacks);
    }

    /**
     * Takes turns between the loved artists each item goes back to, best first. Otherwise the taste someone voted on
     * most fills every list: with three loved rappers and three Afrobeats singers, all of it was rap.
     */
    private static <T> Stream<T> share(List<T> best, Function<T, Integer> reason) {
        var groups = best.stream().collect(Collectors.groupingBy(reason, LinkedHashMap::new, Collectors.toList()));
        int longest = groups.values().stream().mapToInt(List::size).max().orElse(0);
        return IntStream.range(0, longest).boxed().flatMap(i -> groups.values().stream()
                .filter(group -> i < group.size()).map(group -> group.get(i)));
    }

    /** @param artists the loved ones it is made around */
    public record Daily(List<String> artists, List<Pick> songs) {
    }

    private record Placed(Artist artist, float[] vector) {
    }

    /**
     * A mix for each side of what someone loves, around other loved artists every time.
     *
     * @param recent songs from the last days, which are left out
     */
    public List<Daily> daily(List<Vote> votes, Set<Long> recent) {
        var profile = profile(votes);
        var loved = loved(votes).toList();
        var names = loved.stream().map(artist -> Names.plain(artist.name())).collect(Collectors.toSet());
        var refused = votes.stream().filter(vote -> vote.value() < 0).map(vote -> Names.plain(vote.artist()))
                .filter(name -> !names.contains(name)).collect(Collectors.toSet());
        var used = votes.stream().map(Vote::songId).collect(Collectors.toCollection(HashSet::new));
        used.addAll(recent);
        var placed = new ArrayList<>(parallel(loved, artist -> vector(artist.id(), artist.name())
                .map(vector -> new Placed(artist, vector)).stream().toList()));
        Collections.shuffle(placed);
        return sides(placed).stream().map(side -> {
            var leads = side.stream().limit(3).toList();
            var middle = Taste.middle(leads.stream().map(Placed::vector).toList()).orElseThrow();
            ToDoubleFunction<float[]> score = v -> Taste.dot(middle, v) + 0.5 * profile.liking(v);
            var near = new ArrayList<>(taste.best(artist -> refused.contains(Names.plain(artist.name()))
                    ? Double.NEGATIVE_INFINITY : score.applyAsDouble(artist.vector()), NEAR_ARTISTS));
            Collections.shuffle(near);
            var radio = songs(leads.stream().map(Placed::artist).toList(), artist -> catalogue.radio(artist.id()));
            var others = songs(lookUp(near.stream().limit(NEAR_ARTISTS / 2).toList()), this::ownSongs);
            var songs = Stream.concat(radio.stream(), others.stream())
                    .filter(song -> !refused.contains(Names.plain(song.artist()))).toList();
            return new Daily(leads.stream().map(lead -> lead.artist().name()).toList(),
                    choose(songs, profile, score, 50, vectors(songs), used, Set.of(), vector -> 0));
        }).filter(mix -> !mix.songs().isEmpty()).toList();
    }

    /** Splits loved artists into sides, such as rap and Afrobeats: k-means by angle, from artists far apart. */
    private static List<List<Placed>> sides(List<Placed> loved) {
        var middles = new ArrayList<float[]>();
        while (middles.size() < Math.min(DAILY_MIXES, loved.size())) {
            middles.add(Collections.min(loved, Comparator.comparingDouble(artist -> middles.stream()
                    .mapToDouble(middle -> Taste.dot(middle, artist.vector)).max().orElse(0))).vector);
        }
        var sides = Map.<Integer, List<Placed>>of();
        for (int round = 0; round < 5; round++) {
            sides = loved.stream().collect(Collectors.groupingBy(artist -> IntStream.range(0, middles.size()).boxed()
                    .max(Comparator.comparingDouble(i -> Taste.dot(middles.get(i), artist.vector))).orElseThrow()));
            sides.forEach((i, side) -> middles.set(i,
                    Taste.middle(side.stream().map(Placed::vector).toList()).orElseThrow()));
        }
        return List.copyOf(sides.values());
    }

    private Map<Long, float[]> vectors(List<Song> songs) {
        var artists = songs.stream().collect(Collectors.toMap(Song::artistId, Song::artist, (a, b) -> a));
        return parallel(List.copyOf(artists.entrySet()), artist -> vector(artist.getKey(), artist.getValue())
                .map(vector -> Map.entry(artist.getKey(), vector)).stream().toList())
                .stream().collect(Collectors.toMap(Map.Entry::getKey, Map.Entry::getValue));
    }

    private List<Pick> choose(List<Song> songs, Taste.Profile profile,
            ToDoubleFunction<float[]> score, int least, Map<Long, float[]> vectors, Set<Long> used, Set<Long> recent,
            Function<float[], Integer> reason) {
        record Scored(Song song, float[] vector) {
        }
        var perArtist = new HashMap<Long, Integer>();
        var titles = new HashSet<String>();
        var best = songs.stream().filter(song -> song.playable() && vectors.containsKey(song.artistId()))
                .map(song -> new Scored(song, vectors.get(song.artistId())))
                .filter(scored -> taste.match(profile.liking(scored.vector)) >= least)
                .sorted(Comparator.comparing((Scored scored) -> recent.contains(scored.song.id()))
                        .thenComparingDouble(scored -> -score.applyAsDouble(scored.vector))).toList();
        return share(best, scored -> reason.apply(scored.vector))
                .filter(scored -> perArtist.getOrDefault(scored.song.artistId(), 0) < SONGS_PER_ARTIST
                        && !used.contains(scored.song.id())
                        && titles.add(Names.plain(scored.song.title()) + "/" + scored.song.artistId()))
                .peek(scored -> perArtist.merge(scored.song.artistId(), 1, Integer::sum))
                .limit(PLAYLIST_SIZE)
                .peek(scored -> used.add(scored.song.id()))
                .map(scored -> new Pick(scored.song, taste.match(profile.liking(scored.vector)),
                        profile.reasons(scored.vector).stream().map(i -> profile.name(i)).distinct().limit(2).toList()))
                .toList();
    }

    /** Not the ones where the artist is a guest of somebody better known. */
    private List<Song> ownSongs(Artist artist) {
        return catalogue.topSongs(artist.id()).stream().filter(song -> song.artistId() == artist.id()).limit(4).toList();
    }

    /** The first songs of the artist's latest release between the dates, or of the first of old ones. */
    private List<Song> released(Artist artist, String from, String to) {
        return catalogue.releases(artist.id()).stream()
                .filter(release -> release.date().compareTo(from) >= 0 && release.date().compareTo(to) <= 0)
                .max(Comparator.comparing(Catalogue.Release::date))
                .map(release -> catalogue.songs(release).stream().filter(song -> song.artistId() == artist.id())
                        .limit(4).toList()).orElse(List.of());
    }

    private List<Artist> lookUp(List<Taste.Known> artists) {
        return parallel(artists, artist -> catalogue.searchArtists(artist.name()).stream()
                .filter(found -> Names.same(found.name(), artist.name())).limit(1).toList());
    }

    private List<Song> songs(List<Artist> artists, Function<Artist, List<Song>> source) {
        return parallel(artists, source);
    }

    /** One failed request is no reason to lose the playlists, but all of them are. */
    private <T, R> List<R> parallel(List<T> items, Function<T, List<R>> task) {
        var futures = items.stream().map(item -> CompletableFuture.supplyAsync(() -> task.apply(item), threads)).toList();
        var results = new ArrayList<R>();
        RestClientException failure = null;
        int failures = 0;
        for (var future : futures) {
            try {
                results.addAll(future.join());
            } catch (CompletionException e) {
                if (!(e.getCause() instanceof RestClientException cause)) {
                    throw e;
                }
                failure = cause;
                failures++;
            }
        }
        if (failure != null && failures == items.size()) {
            throw failure;
        }
        return results;
    }

    Taste.Profile profile(List<Vote> votes) {
        return taste.profile(votes.stream().flatMap(vote -> vector(vote.artistId(), vote.artist())
                .map(vector -> new Taste.Opinion(vote.artist(), vector, Math.clamp(vote.value(), -1, 1))).stream()).toList());
    }

    private Optional<float[]> vector(long artistId, String artist) {
        return taste.find(artist).map(Taste.Known::vector).or(() -> fromSimilar(artistId));
    }

    /** An artist few people log is placed among the similar ones Deezer names. */
    private Optional<float[]> fromSimilar(long artistId) {
        try {
            return Taste.middle(catalogue.similarArtists(artistId).stream()
                    .flatMap(artist -> taste.find(artist.name()).stream()).map(Taste.Known::vector).toList());
        } catch (RestClientException e) {
            return Optional.empty(); // one unplaced artist is no reason to fail
        }
    }

    /** One song from each list in turn, so no genre waits for another to end. */
    private static List<Song> interleave(List<List<Song>> lists) {
        var result = new ArrayList<Song>();
        int longest = lists.stream().mapToInt(List::size).max().orElse(0);
        for (int i = 0; i < longest; i++) {
            for (var list : lists) {
                if (i < list.size()) {
                    result.add(list.get(i));
                }
            }
        }
        return result;
    }
}
