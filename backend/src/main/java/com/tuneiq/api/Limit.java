package com.tuneiq.api;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

/** Keeps one visitor from using up what Deezer allows the whole server. */
@Component
class Limit extends OncePerRequestFilter {
    /** High, because phones on a mobile network share an address. */
    static final int PER_MINUTE = 300;
    /** Playlists take many requests to Deezer. */
    static final int POST_COST = 5;
    private static final int MAX_BODY = 256 * 1024;

    private final Map<String, Integer> used = new ConcurrentHashMap<>();
    private volatile long minute;

    @Override
    protected void doFilterInternal(HttpServletRequest request, HttpServletResponse response, FilterChain chain)
            throws ServletException, IOException {
        boolean post = request.getMethod().equals("POST");
        if (request.getContentLengthLong() > MAX_BODY || post && request.getContentLengthLong() < 0) {
            response.setStatus(413);
            return;
        }
        long now = System.currentTimeMillis() / 60_000;
        if (now != minute) {
            minute = now;
            used.clear();
        }
        if (used.merge(request.getRemoteAddr(), post ? POST_COST : 1, Integer::sum) > PER_MINUTE) {
            response.setStatus(429);
            return;
        }
        chain.doFilter(request, response);
    }
}
