package com.tuneiq.api;

import com.tuneiq.mix.Mixer;
import com.tuneiq.music.Artist;
import com.tuneiq.music.Catalogue;
import com.tuneiq.music.Song;
import com.tuneiq.podcasts.Podcasts;
import com.tuneiq.taste.Suggester;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.client.RestClientException;
import org.springframework.web.server.ResponseStatusException;

@RestController
class MusicController {
    private static final int MAX_MIX_SEEDS = 5;
    private static final int MAX_VOTES = 500;
    private static final int MAX_RECENT = 1000;

    /** Deezer's chart, and playlists its editors keep up to date. Its own artists-by-genre list ignores the genre. */
    private static final Map<String, String> GENRES = Map.ofEntries(
            Map.entry("popular", "/chart/0"),
            Map.entry("african", "/playlist/3153080842"),
            Map.entry("hip-hop", "/playlist/1996494362"),
            Map.entry("r-and-b", "/playlist/1314725125"),
            Map.entry("pop", "/playlist/1976454162"),
            Map.entry("rock", "/playlist/1306931615"),
            Map.entry("reggae", "/playlist/2448918882"),
            Map.entry("jazz", "/playlist/1615514485"),
            Map.entry("country", "/playlist/1294431447"),
            Map.entry("blues", "/playlist/1767932902"),
            Map.entry("latin", "/playlist/1273315391"));

    /** The app's topics, by Apple's numbers for them. */
    private static final Map<String, String> TOPICS = Map.ofEntries(
            Map.entry("all", ""),
            Map.entry("news", "1489"),
            Map.entry("comedy", "1303"),
            Map.entry("society", "1324"),
            Map.entry("business", "1321"),
            Map.entry("true-crime", "1488"),
            Map.entry("sports", "1545"),
            Map.entry("health", "1512"),
            Map.entry("religion", "1314"),
            Map.entry("history", "1487"),
            Map.entry("education", "1304"),
            Map.entry("technology", "1318"),
            Map.entry("music", "1310"));

    record Shows(List<Podcasts.Podcast> podcasts) {
    }

    record Listing(List<Artist> artists, List<Song> songs) {
    }

    record ArtistPage(Artist artist, List<Song> songs, List<Artist> similar) {
    }

    record Mix(List<Song> songs) {
    }

    record Preview(String url) {
    }

    /**
     * @param adventure 0 for familiar, also when left out, to 1 for surprising
     * @param recent the songs suggested in the last days; may be left out
     */
    record Answers(List<String> genres, List<Suggester.Vote> votes, Double adventure, List<Long> recent) {
    }

    record DailyMixes(List<Suggester.Daily> mixes) {
    }

    /** @param song null when there is nothing left to ask */
    record Question(Song song) {
    }

    private final Catalogue catalogue;
    private final Mixer mixer;
    private final Suggester suggester;
    private final Podcasts podcasts;

    MusicController(Catalogue catalogue, Mixer mixer, Suggester suggester, Podcasts podcasts) {
        this.catalogue = catalogue;
        this.mixer = mixer;
        this.suggester = suggester;
        this.podcasts = podcasts;
    }

    @GetMapping("/search")
    Listing search(@RequestParam String query) {
        if (query.isBlank()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "query is required");
        }
        return new Listing(catalogue.searchArtists(query.trim()), catalogue.searchSongs(query.trim()));
    }

    @GetMapping("/genres/{genre}")
    Listing genre(@PathVariable String genre) {
        var source = source(genre);
        return new Listing(catalogue.sourceArtists(source), catalogue.sourceSongs(source));
    }

    private static String source(String genre) {
        var source = GENRES.get(genre);
        if (source == null) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Unknown genre");
        }
        return source;
    }

    /** The next song of the taste test. */
    @PostMapping("/taste/next")
    Question next(@RequestBody Answers answers) {
        var genres = answers.genres() == null || answers.genres().isEmpty() ? List.of("popular") : answers.genres();
        var sources = genres.stream().distinct().map(MusicController::source).toList();
        return new Question(suggester.next(sources, votes(answers)).orElse(null));
    }

    @PostMapping("/playlists")
    Suggester.Playlists playlists(@RequestBody Answers answers) {
        return suggester.playlists(lovingVotes(answers), answers.adventure() == null ? 0 : answers.adventure(),
                recent(answers));
    }

    @PostMapping("/daily")
    DailyMixes daily(@RequestBody Answers answers) {
        return new DailyMixes(suggester.daily(lovingVotes(answers), recent(answers)));
    }

    private static List<Suggester.Vote> lovingVotes(Answers answers) {
        var votes = votes(answers);
        if (votes.stream().noneMatch(vote -> vote.value() > 0)) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Give at least one loved song");
        }
        return votes;
    }

    private static Set<Long> recent(Answers answers) {
        var recent = answers.recent() == null ? List.<Long>of() : answers.recent();
        if (recent.size() > MAX_RECENT) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Give up to " + MAX_RECENT + " recent songs");
        }
        return new HashSet<>(recent);
    }

    /** The artists as stars, for the taste map. */
    @PostMapping("/map")
    Suggester.Sky map(@RequestBody Answers answers) {
        return suggester.sky(votes(answers));
    }

    record Pair(Answers mine, Answers theirs) {
    }

    record Blend(List<Suggester.Pick> songs) {
    }

    @PostMapping("/blend")
    Blend blend(@RequestBody Pair pair) {
        if (pair.mine() == null || pair.theirs() == null) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Give the votes of both");
        }
        return new Blend(suggester.blend(votes(pair.mine()), votes(pair.theirs())));
    }

    private static List<Suggester.Vote> votes(Answers answers) {
        var votes = answers.votes() == null ? List.<Suggester.Vote>of() : answers.votes();
        if (votes.size() > MAX_VOTES || votes.stream().anyMatch(vote -> vote == null || vote.artist() == null)) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Give up to " + MAX_VOTES + " votes with an artist");
        }
        return votes;
    }

    @GetMapping("/artists/{id}")
    ArtistPage artist(@PathVariable long id) {
        return new ArtistPage(catalogue.artist(id), catalogue.topSongs(id), catalogue.similarArtists(id));
    }

    @GetMapping("/mix")
    Mix mix(@RequestParam(defaultValue = "") List<Long> artists, @RequestParam(defaultValue = "") List<Long> songs) {
        int seeds = artists.size() + songs.size();
        if (seeds == 0 || seeds > MAX_MIX_SEEDS) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Give 1 to " + MAX_MIX_SEEDS + " artists or songs");
        }
        return new Mix(mixer.mix(artists, songs));
    }

    @GetMapping("/songs/{id}/preview")
    Preview preview(@PathVariable long id) {
        return new Preview(catalogue.preview(id));
    }

    /** @param country the listener's, as two letters */
    @GetMapping("/podcasts/top/{topic}")
    Shows topPodcasts(@PathVariable String topic, @RequestParam(defaultValue = "us") String country) {
        var genre = TOPICS.get(topic);
        if (genre == null) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, "Unknown topic");
        }
        if (!country.matches("[A-Za-z]{2}")) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "country is two letters");
        }
        return new Shows(podcasts.top(genre, country.toLowerCase(Locale.ROOT)));
    }

    @GetMapping("/podcasts/search")
    Shows searchPodcasts(@RequestParam String query) {
        if (query.isBlank()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "query is required");
        }
        return new Shows(podcasts.search(query.trim()));
    }

    @GetMapping("/podcasts/{id}")
    Podcasts.Show podcast(@PathVariable long id) {
        return podcasts.show(id);
    }

    @ExceptionHandler(RestClientException.class)
    @ResponseStatus(HttpStatus.BAD_GATEWAY)
    void catalogueUnavailable() {
    }
}
