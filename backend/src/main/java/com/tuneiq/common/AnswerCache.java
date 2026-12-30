package com.tuneiq.common;

import java.time.Duration;
import java.time.Instant;
import java.util.Collections;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.function.Supplier;
import tools.jackson.databind.JsonNode;

/** Keeps the answers of a public API for a while, the most used ones when there are too many. */
public class AnswerCache {
    private static final int SIZE = 1000;

    private record Cached(JsonNode body, Instant at) {
    }

    private final Duration fresh;
    private final Map<String, Cached> answers = Collections.synchronizedMap(new LinkedHashMap<>(16, 0.75f, true) {
        @Override
        protected boolean removeEldestEntry(Map.Entry<String, Cached> eldest) {
            return size() > SIZE;
        }
    });

    public AnswerCache(Duration fresh) {
        this.fresh = fresh;
    }

    public JsonNode get(String key, Supplier<JsonNode> fetch) {
        var cached = answers.get(key);
        if (cached != null && cached.at.plus(fresh).isAfter(Instant.now())) {
            return cached.body;
        }
        var body = fetch.get();
        answers.put(key, new Cached(body, Instant.now()));
        return body;
    }
}
