package hub.order;

import static org.assertj.core.api.Assertions.assertThat;

import com.sun.net.httpserver.HttpServer;
import java.net.InetSocketAddress;
import java.time.Duration;
import java.util.Map;
import java.util.Properties;
import org.apache.kafka.clients.consumer.ConsumerConfig;
import org.apache.kafka.clients.consumer.KafkaConsumer;
import org.apache.kafka.common.serialization.StringDeserializer;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.client.TestRestTemplate;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.testcontainers.junit.jupiter.Container;
import org.testcontainers.junit.jupiter.Testcontainers;
import org.testcontainers.kafka.KafkaContainer;
import org.testcontainers.postgresql.PostgreSQLContainer;

/** F3: an order is created from a stubbed offer price, stored, and its event lands on Kafka. */
@Testcontainers
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
class OrderFlowTest {
    @Container static KafkaContainer kafka = new KafkaContainer("apache/kafka:4.0.0");
    @Container static PostgreSQLContainer postgres = new PostgreSQLContainer("postgres:16-alpine").withInitScript("db/schema.sql");
    static HttpServer offerStub;

    @DynamicPropertySource
    static void props(DynamicPropertyRegistry r) throws Exception {
        offerStub = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        offerStub.createContext("/offers/7", ex -> {
            byte[] body = "{\"id\":7,\"price\":12.50}".getBytes();
            ex.getResponseHeaders().add("Content-Type", "application/json");
            ex.sendResponseHeaders(200, body.length);
            ex.getResponseBody().write(body);
            ex.close();
        });
        offerStub.start();
        r.add("app.offer-service-url", () -> "http://127.0.0.1:" + offerStub.getAddress().getPort());
        r.add("spring.kafka.bootstrap-servers", kafka::getBootstrapServers);
        r.add("spring.datasource.url", postgres::getJdbcUrl);
        r.add("spring.datasource.username", postgres::getUsername);
        r.add("spring.datasource.password", postgres::getPassword);
    }

    @AfterAll
    static void stop() {
        offerStub.stop(0);
    }

    @Autowired TestRestTemplate rest;

    @Test
    void createsOrderAndPublishesEvent() {
        var created = rest.postForEntity("/orders", Map.of("offerId", 7, "qty", 3), Map.class);
        assertThat(created.getStatusCode().is2xxSuccessful()).isTrue();
        Object id = created.getBody().get("id");
        assertThat(rest.getForObject("/orders/" + id, Map.class).get("price")).isEqualTo(12.5);

        Properties p = new Properties();
        p.put(ConsumerConfig.BOOTSTRAP_SERVERS_CONFIG, kafka.getBootstrapServers());
        p.put(ConsumerConfig.GROUP_ID_CONFIG, "order-test");
        p.put(ConsumerConfig.AUTO_OFFSET_RESET_CONFIG, "earliest");
        p.put(ConsumerConfig.KEY_DESERIALIZER_CLASS_CONFIG, StringDeserializer.class.getName());
        p.put(ConsumerConfig.VALUE_DESERIALIZER_CLASS_CONFIG, StringDeserializer.class.getName());
        try (var consumer = new KafkaConsumer<String, String>(p)) {
            consumer.subscribe(java.util.List.of("orders.created"));
            var records = consumer.poll(Duration.ofSeconds(15));
            assertThat(records.count()).isGreaterThanOrEqualTo(1);
            assertThat(records.iterator().next().value()).contains("\"offerId\":7");
        }
    }
}
