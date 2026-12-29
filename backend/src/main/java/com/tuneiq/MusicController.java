package com.tuneiq;

import java.util.List;
import java.util.Map;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.client.RestClientException;
import org.springframework.web.server.ResponseStatusException;

@RestController
class MusicController {
    private static final int MAX_MIX_SEEDS = 5;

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

    record Listing(List<Artist> artists, List<Song> songs) {
    }

    record ArtistPage(Artist artist, List<Song> songs, List<Artist> similar) {
    }

    record Mix(List<Song> songs) {
    }

    record Preview(String url) {
    }

    private final Catalogue catalogue;
    private final Mixer mixer;

    MusicController(Catalogue catalogue, Mixer mixer) {
        this.catalogue = catalogue;
        this.mixer = mixer;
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

    @ExceptionHandler(RestClientException.class)
    @ResponseStatus(HttpStatus.BAD_GATEWAY)
    void catalogueUnavailable() {
    }
}
