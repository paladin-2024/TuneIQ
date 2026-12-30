package com.tuneiq.music;

public record Song(long id, String title, String artist, long artistId, String cover, boolean playable) {
}
