package hub.offer;

import org.apache.kafka.clients.admin.NewTopic;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.kafka.config.TopicBuilder;

/** Local Kafka only. On Event Hubs the topics (hubs) are created by Terraform. */
@Configuration
@ConditionalOnProperty(name = "app.create-topics", havingValue = "true", matchIfMissing = true)
public class KafkaTopics {
    @Bean
    NewTopic offersUpdated() {
        return TopicBuilder.name("offers.updated").partitions(3).replicas(1).build();
    }

    @Bean
    NewTopic ordersCreated() {
        return TopicBuilder.name("orders.created").partitions(3).replicas(1).build();
    }
}
