package com.tuneiq.api;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockFilterChain;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;

class LimitTest {
    private final Limit limit = new Limit();

    private int ask(String address, int size) throws Exception {
        var request = new MockHttpServletRequest("POST", "/playlists");
        request.setRemoteAddr(address);
        request.setContent(new byte[size]);
        var response = new MockHttpServletResponse();
        limit.doFilter(request, response, new MockFilterChain());
        return response.getStatus();
    }

    @Test
    void stopsOnlyTheVisitorWhoAsksTooMuch() throws Exception {
        int refused = 0;
        // Twice the limit, so that a new minute halfway changes nothing.
        for (int i = 0; i < 2 * Limit.PER_MINUTE / Limit.POST_COST + 2; i++) {
            refused += ask("1.1.1.1", 10) == 429 ? 1 : 0;
        }
        assertThat(refused).isPositive();
        assertThat(ask("2.2.2.2", 10)).isEqualTo(200);
    }

    @Test
    void refusesAHugeBody() throws Exception {
        assertThat(ask("3.3.3.3", 300_000)).isEqualTo(413);
    }
}
