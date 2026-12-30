package com.tuneiq.common;

import java.text.Normalizer;
import java.util.Locale;

/** Compares names from sources that spell them differently. */
public class Names {
    public static boolean same(String a, String b) {
        return plain(a).equals(plain(b));
    }

    public static String plain(String text) {
        return Normalizer.normalize(text.toLowerCase(Locale.ROOT), Normalizer.Form.NFD)
                .replaceAll("\\bthe\\b|\\band\\b|[^\\p{L}\\p{N}]", "");
    }

    private Names() {
    }
}
