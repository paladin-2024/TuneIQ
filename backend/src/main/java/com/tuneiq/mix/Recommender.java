package com.tuneiq.mix;

import java.io.BufferedReader;
import java.io.IOException;
import java.io.InputStreamReader;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Comparator;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.function.IntPredicate;
import java.util.function.Predicate;
import java.util.regex.Pattern;
import java.util.stream.IntStream;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.core.io.ClassPathResource;
import org.springframework.stereotype.Service;

/**
 * Ranks tracks by how close their lyrics, sound, genre and year are to an artist's songs. Each part scores 0 to 1 and
 * counts the same. Names are left out: they matched "Cash In" to Johnny Cash.
 */
@Service
class Recommender {
    private static final Pattern WORD = Pattern.compile("[\\p{L}\\p{N}_]{2,}");
    private static final Pattern COMMA_OUTSIDE_QUOTES = Pattern.compile(",(?=(?:[^\"]*\"[^\"]*\")*[^\"]*$)");

    /** Sparse L2-normalised TF-IDF vector. */
    private record Vector(int[] terms, float[] weights) {
    }

    private final List<Track> tracks;
    private final List<Vector> vectors;
    /** Audio features per track, each scaled to mean 0 and standard deviation 1. */
    private final double[][] audio;
    private final int vocabularySize;

    @Autowired
    Recommender() throws IOException {
        this(loadTracks());
    }

    Recommender(List<Track> tracks) {
        this.tracks = tracks;
        var vocabulary = new HashMap<String, Integer>();
        var counts = tracks.stream().map(track -> countTerms(track, vocabulary)).toList();
        vocabularySize = vocabulary.size();

        var documentFrequency = new int[vocabularySize];
        counts.forEach(count -> count.keySet().forEach(term -> documentFrequency[term]++));
        vectors = counts.stream().map(count -> toVector(count, documentFrequency)).toList();
        audio = standardize(tracks.stream().map(Track::audio).toArray(double[][]::new));
    }

    /** The songs closest to the seeds, without the seeds; none if the dataset has no seed. */
    List<Track> recommend(Predicate<Track> isWanted, int limit) {
        IntPredicate isSeed = i -> isWanted.test(tracks.get(i));
        var seeds = IntStream.range(0, tracks.size()).filter(isSeed).toArray();
        if (seeds.length == 0) {
            return List.of();
        }

        // One profile of all seeds, instead of an n x n similarity matrix.
        var words = new float[vocabularySize];
        var sound = new double[audio[0].length];
        var genreShare = new HashMap<String, Double>();
        var yearShare = new HashMap<Integer, Double>();
        for (int seed : seeds) {
            var vector = vectors.get(seed);
            for (int i = 0; i < vector.terms.length; i++) {
                words[vector.terms[i]] += vector.weights[i];
            }
            for (int i = 0; i < sound.length; i++) {
                sound[i] += audio[seed][i] / seeds.length;
            }
            genreShare.merge(tracks.get(seed).genre(), 1.0 / seeds.length, Double::sum);
            yearShare.merge(tracks.get(seed).year(), 1.0 / seeds.length, Double::sum);
        }
        normalize(words);

        record Scored(Track track, double score) {
        }
        return IntStream.range(0, tracks.size())
                .filter(isSeed.negate())
                .mapToObj(i -> new Scored(tracks.get(i), dot(vectors.get(i), words)
                        + Math.exp(-meanSquaredDistance(audio[i], sound) / 2)
                        + genreShare.getOrDefault(tracks.get(i).genre(), 0.0)
                        + closeness(tracks.get(i).year(), yearShare)))
                .sorted(Comparator.comparingDouble(Scored::score).reversed())
                .limit(limit)
                .map(Scored::track)
                .toList();
    }

    private static double dot(Vector vector, float[] profile) {
        double score = 0;
        for (int i = 0; i < vector.terms.length; i++) {
            score += vector.weights[i] * profile[vector.terms[i]];
        }
        return score;
    }

    /** Compares with every year the seeds came out in: the average year may fall between two eras. */
    private static double closeness(int year, Map<Integer, Double> yearShare) {
        double closeness = 0;
        for (var entry : yearShare.entrySet()) {
            closeness += entry.getValue() * Math.exp(-Math.abs(year - entry.getKey()) / 10.0);
        }
        return closeness;
    }

    private static double meanSquaredDistance(double[] a, double[] b) {
        return IntStream.range(0, a.length).mapToDouble(i -> (a[i] - b[i]) * (a[i] - b[i])).average().orElseThrow();
    }

    private static double[][] standardize(double[][] rows) {
        var result = new double[rows.length][rows[0].length];
        for (int column = 0; column < rows[0].length; column++) {
            int c = column;
            var mean = Arrays.stream(rows).mapToDouble(row -> row[c]).average().orElseThrow();
            var variance = Arrays.stream(rows).mapToDouble(row -> (row[c] - mean) * (row[c] - mean)).average().orElseThrow();
            var deviation = variance == 0 ? 1 : Math.sqrt(variance);
            for (int row = 0; row < rows.length; row++) {
                result[row][c] = (rows[row][c] - mean) / deviation;
            }
        }
        return result;
    }

    private static void normalize(float[] weights) {
        double squares = 0;
        for (float weight : weights) {
            squares += weight * weight;
        }
        if (squares == 0) {
            return;
        }
        var norm = (float) Math.sqrt(squares);
        for (int i = 0; i < weights.length; i++) {
            weights[i] /= norm;
        }
    }

    private static Map<Integer, Integer> countTerms(Track track, Map<String, Integer> vocabulary) {
        var counts = new HashMap<Integer, Integer>();
        WORD.matcher(track.lyrics().toLowerCase(Locale.ROOT)).results().forEach(match -> {
            var term = vocabulary.computeIfAbsent(match.group(), word -> vocabulary.size());
            counts.merge(term, 1, Integer::sum);
        });
        return counts;
    }

    private Vector toVector(Map<Integer, Integer> counts, int[] documentFrequency) {
        var terms = counts.keySet().stream().mapToInt(Integer::intValue).toArray();
        var weights = new float[terms.length];
        for (int i = 0; i < terms.length; i++) {
            var idf = Math.log((1.0 + tracks.size()) / (1 + documentFrequency[terms[i]])) + 1;
            weights[i] = (float) (counts.get(terms[i]) * idf);
        }
        normalize(weights);
        return new Vector(terms, weights);
    }

    private static List<Track> loadTracks() throws IOException {
        var tracks = new ArrayList<Track>();
        try (var reader = new BufferedReader(new InputStreamReader(
                new ClassPathResource("tcc_ceds_music.csv").getInputStream(), StandardCharsets.UTF_8))) {
            reader.readLine(); // header: index, artist_name, track_name, release_date, genre, lyrics, ...
            for (String line; (line = reader.readLine()) != null; ) {
                var columns = line.indexOf('"') < 0 ? line.split(",") : COMMA_OUTSIDE_QUOTES.split(line);
                tracks.add(new Track(unquote(columns[1]), unquote(columns[2]), columns[4],
                        Integer.parseInt(columns[3]), unquote(columns[5]),
                        Arrays.stream(columns, 23, 29).mapToDouble(Double::parseDouble).toArray()));
            }
        }
        return tracks;
    }

    private static String unquote(String field) {
        return field.startsWith("\"") ? field.substring(1, field.length() - 1).replace("\"\"", "\"") : field;
    }
}
