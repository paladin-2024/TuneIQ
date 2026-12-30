package com.tuneiq.mix;

/** @param audio danceability, loudness, acousticness, instrumentalness, valence and energy */
record Track(String artist, String name, String genre, int year, String lyrics, double[] audio) {
}
