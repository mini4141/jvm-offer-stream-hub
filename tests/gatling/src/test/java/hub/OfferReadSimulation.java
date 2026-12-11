package hub;

import static io.gatling.javaapi.core.CoreDsl.*;
import static io.gatling.javaapi.http.HttpDsl.*;

import io.gatling.javaapi.core.ScenarioBuilder;
import io.gatling.javaapi.core.Simulation;
import io.gatling.javaapi.http.HttpProtocolBuilder;
import java.time.Duration;
import java.util.concurrent.ThreadLocalRandom;

/** F4: 50 offer reads per second for 60 seconds; fails if p95 exceeds the documented threshold. */
public class OfferReadSimulation extends Simulation {
    private static final String BASE_URL = System.getProperty("baseUrl", "http://localhost:8080");
    private static final int P95_MS = Integer.getInteger("p95Ms", 100);

    HttpProtocolBuilder protocol = http.baseUrl(BASE_URL);

    ScenarioBuilder read = scenario("read offers")
            .exec(session -> session.set("id", ThreadLocalRandom.current().nextInt(1, 2001)))
            .exec(http("GET /offers/{id}").get("/offers/#{id}").check(status().is(200)));

    {
        setUp(read.injectOpen(constantUsersPerSec(50).during(Duration.ofSeconds(60))))
                .protocols(protocol)
                .assertions(global().responseTime().percentile(95).lt(P95_MS), global().failedRequests().count().is(0L));
    }
}
