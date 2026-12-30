package com.tuneiq.taste;

import com.tuneiq.common.Names;
import java.io.BufferedInputStream;
import java.io.DataInputStream;
import java.io.IOException;
import java.util.Comparator;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.function.ToDoubleFunction;
import java.util.stream.IntStream;
import java.util.zip.GZIPInputStream;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.core.io.ClassPathResource;
import org.springframework.stereotype.Service;

/**
 * Predicts what someone will love from a few votes. Every artist is a vector, trained in model/train.py so that artists
 * loved by the same people are close. A person is a Bayesian linear regression on those vectors, which also tells how
 * sure it is.
 */
@Service
class Taste {
    /** How much the votes are trusted against "no opinion": lower follows them more closely. */
    private static final double CAUTION = 1.0;

    /**
     * @param known the share of listeners who play the artist
     * @param x where it is on the map, about -1 to 1 like y; not a number for artists that are not on it
     */
    record Known(String name, float known, float x, float y, float[] vector) {
        boolean onMap() {
            return !Float.isNaN(x);
        }
    }

    /** @param value 1 for love, -1 for not for me, and less for weaker signs such as a skip */
    record Opinion(String artist, float[] vector, double value) {
    }

    private final List<Known> artists;
    /** Turn a liking into a chance; fitted in model/train.py on listeners it had not seen. */
    private final double steepness;
    private final double start;
    private final Map<String, Known> byName = new HashMap<>();

    private record Trained(List<Known> artists, float steepness, float start) {
    }

    @Autowired
    Taste() throws IOException {
        this(load());
    }

    private Taste(Trained model) {
        this(model.artists, model.steepness, model.start);
    }

    Taste(List<Known> artists, double steepness, double start) {
        this.artists = artists;
        this.steepness = steepness;
        this.start = start;
        // The list goes from most to least known: of two artists with one name, the famous one.
        artists.forEach(artist -> byName.putIfAbsent(Names.plain(artist.name()), artist));
    }

    Optional<Known> find(String artist) {
        return Optional.ofNullable(byName.get(Names.plain(artist)));
    }

    /** The artists with the highest score, best first. */
    List<Known> best(ToDoubleFunction<Known> score, int limit) {
        record Scored(Known artist, double score) {
        }
        return artists.stream().map(artist -> new Scored(artist, score.applyAsDouble(artist)))
                .filter(scored -> scored.score > Double.NEGATIVE_INFINITY)
                .sorted(Comparator.comparingDouble(Scored::score).reversed())
                .limit(limit).map(Scored::artist).toList();
    }

    /** How known the artist is that this share of all artists is more known than. */
    double fame(double share) {
        return artists.get((int) (share * (artists.size() - 1))).known();
    }

    /** The chance of loving something, 0 to 100. */
    int match(double liking) {
        return (int) Math.round(100 / (1 + Math.exp(-(steepness * liking + start))));
    }

    static class Profile {
        private final List<Opinion> opinions;
        /** The inverse of (caution x identity + the sum of every vote's vector times itself). */
        private final double[][] covariance;
        private final double[] direction;

        Profile(List<Opinion> opinions, int size) {
            this.opinions = opinions;
            covariance = new double[size][size];
            for (int i = 0; i < size; i++) {
                covariance[i][i] = 1 / CAUTION;
            }
            var sum = new double[size];
            for (var opinion : opinions) {
                // Sherman-Morrison: adds one vote to the inverse without inverting again.
                var spread = times(covariance, opinion.vector);
                double scale = 1 + dot(spread, opinion.vector);
                for (int i = 0; i < size; i++) {
                    for (int j = 0; j < size; j++) {
                        covariance[i][j] -= spread[i] * spread[j] / scale;
                    }
                    sum[i] += opinion.value * opinion.vector[i];
                }
            }
            direction = new double[size];
            for (int i = 0; i < size; i++) {
                direction[i] = dot(sum, covariance[i]);
            }
        }

        String name(int opinion) {
            return opinions.get(opinion).artist;
        }

        /** About -1 to 1. */
        double liking(float[] vector) {
            return dot(direction, vector);
        }

        /** 1 when nothing is known about artists like this one, towards 0 with every vote near it. */
        double doubt(float[] vector) {
            return Math.sqrt(Math.max(0, dot(times(covariance, vector), vector)) * CAUTION);
        }

        /** The loved vote closest to this vector, -1 without any. */
        int main(float[] vector) {
            return IntStream.range(0, opinions.size()).filter(i -> opinions.get(i).value > 0).boxed()
                    .max(Comparator.comparingDouble(i -> dot(opinions.get(i).vector, vector))).orElse(-1);
        }

        /** The loved votes that speak most for this vector, strongest first. */
        List<Integer> reasons(float[] vector) {
            return IntStream.range(0, opinions.size()).boxed()
                    .filter(i -> opinions.get(i).value > 0 && dot(opinions.get(i).vector, vector) > 0.2)
                    .sorted(Comparator.comparingDouble(i -> -dot(opinions.get(i).vector, vector))).toList();
        }
    }

    Profile profile(List<Opinion> opinions) {
        return new Profile(opinions, artists.getFirst().vector().length);
    }

    /** The direction between several vectors, as long as each of them; none without any. */
    static Optional<float[]> middle(List<float[]> vectors) {
        if (vectors.isEmpty()) {
            return Optional.empty();
        }
        var middle = new float[vectors.getFirst().length];
        for (var vector : vectors) {
            for (int i = 0; i < middle.length; i++) {
                middle[i] += vector[i];
            }
        }
        var length = (float) Math.sqrt(dot(middle, middle));
        for (int i = 0; i < middle.length && length > 0; i++) {
            middle[i] /= length;
        }
        return Optional.of(middle);
    }

    private static double[] times(double[][] matrix, float[] vector) {
        var result = new double[vector.length];
        for (int i = 0; i < vector.length; i++) {
            result[i] = dot(matrix[i], vector);
        }
        return result;
    }

    private static double dot(double[] a, float[] b) {
        double sum = 0;
        for (int i = 0; i < b.length; i++) {
            sum += a[i] * b[i];
        }
        return sum;
    }

    private static double dot(double[] a, double[] b) {
        double sum = 0;
        for (int i = 0; i < b.length; i++) {
            sum += a[i] * b[i];
        }
        return sum;
    }

    static double dot(float[] a, float[] b) {
        double sum = 0;
        for (int i = 0; i < b.length; i++) {
            sum += a[i] * b[i];
        }
        return sum;
    }

    private static Trained load() throws IOException {
        try (var in = new DataInputStream(new BufferedInputStream(new GZIPInputStream(
                new ClassPathResource("taste.bin.gz").getInputStream())))) {
            int count = in.readInt(), size = in.readInt();
            float steepness = in.readFloat(), start = in.readFloat();
            var artists = new Known[count];
            for (int i = 0; i < count; i++) {
                var name = in.readUTF();
                float known = in.readFloat(), x = in.readFloat(), y = in.readFloat();
                var vector = new float[size];
                for (int j = 0; j < size; j++) {
                    vector[j] = in.readFloat();
                }
                artists[i] = new Known(name, known, x, y, vector);
            }
            return new Trained(List.of(artists), steepness, start);
        }
    }
}
