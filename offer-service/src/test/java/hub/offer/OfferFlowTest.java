package hub.offer;

import static org.assertj.core.api.Assertions.assertThat;
import static org.awaitility.Awaitility.await;

import hub.offer.model.OfferRepository;
import java.time.Duration;
import java.util.Map;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.client.TestRestTemplate;
import org.springframework.data.mongodb.core.MongoTemplate;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.testcontainers.containers.GenericContainer;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import org.testcontainers.kafka.KafkaContainer;
import org.testcontainers.mongodb.MongoDBContainer;
import org.testcontainers.postgresql.PostgreSQLContainer;

/** F1 and F2 against real Kafka, Postgres, MongoDB and Redis containers. */
@Testcontainers
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
class OfferFlowTest {
    @Container static KafkaContainer kafka = new KafkaContainer("apache/kafka:4.0.0");
    @Container static PostgreSQLContainer postgres = new PostgreSQLContainer("postgres:16-alpine").withInitScript("db/schema.sql");
    @Container static MongoDBContainer mongo = new MongoDBContainer("mongo:7");
    @Container static GenericContainer<?> redis = new GenericContainer<>("redis:7-alpine").withExposedPorts(6379);

    @DynamicPropertySource
    static void props(DynamicPropertyRegistry r) {
        r.add("spring.kafka.bootstrap-servers", kafka::getBootstrapServers);
        r.add("spring.datasource.url", postgres::getJdbcUrl);
        r.add("spring.datasource.username", postgres::getUsername);
        r.add("spring.datasource.password", postgres::getPassword);
        r.add("spring.data.mongodb.uri", () -> mongo.getConnectionString() + "/offers");
        r.add("spring.data.redis.host", redis::getHost);
        r.add("spring.data.redis.port", () -> redis.getMappedPort(6379));
    }

    @Autowired TestRestTemplate rest;
    @Autowired OfferRepository offers;
    @Autowired MongoTemplate mongoTemplate;
    @Autowired StringRedisTemplate redisTemplate;

    @Test
    void burstIsIngestedCachedAndServed() {
        rest.postForEntity("/admin/burst?n=50&ids=50", null, Map.class);
        await().atMost(Duration.ofSeconds(60)).untilAsserted(() -> {
            assertThat(offers.count()).isEqualTo(50);
            assertThat(mongoTemplate.getCollection("offer_history").countDocuments()).isEqualTo(50);
        });
        await().atMost(Duration.ofSeconds(10)).untilAsserted(() ->
                assertThat(redisTemplate.hasKey("offer:1")).isTrue());

        // F2: served from Redis; after an actor eviction the next read comes from Postgres, the one after that from Redis again.
        assertThat(rest.getForEntity("/offers/1", Map.class).getHeaders().getFirst("X-Source")).isEqualTo("redis");
        rest.postForEntity("/admin/evict/1", null, Map.class);
        assertThat(rest.getForEntity("/offers/1", Map.class).getHeaders().getFirst("X-Source")).isEqualTo("postgres");
        assertThat(rest.getForEntity("/offers/1", Map.class).getHeaders().getFirst("X-Source")).isEqualTo("redis");
    }
}
