package hub.offer.api;

import java.util.HashMap;
import java.util.Map;
import org.apache.kafka.clients.admin.Admin;
import org.apache.kafka.clients.admin.OffsetSpec;
import org.apache.kafka.clients.consumer.OffsetAndMetadata;
import org.apache.kafka.common.TopicPartition;
import org.springframework.kafka.core.KafkaAdmin;
import org.springframework.stereotype.Component;

/** Consumer lag from committed offsets and log end offsets (works on Kafka and on Event Hubs). */
@Component
public class LagService {
    private final KafkaAdmin kafkaAdmin;

    public LagService(KafkaAdmin kafkaAdmin) {
        this.kafkaAdmin = kafkaAdmin;
    }

    public Map<String, Object> lag(String group, String topic) throws Exception {
        try (Admin admin = Admin.create(kafkaAdmin.getConfigurationProperties())) {
            Map<TopicPartition, OffsetAndMetadata> committed = admin.listConsumerGroupOffsets(group)
                    .partitionsToOffsetAndMetadata().get();
            Map<TopicPartition, OffsetSpec> req = new HashMap<>();
            admin.describeTopics(java.util.List.of(topic)).allTopicNames().get().get(topic).partitions()
                    .forEach(p -> req.put(new TopicPartition(topic, p.partition()), OffsetSpec.latest()));
            Map<String, Long> perPartition = new HashMap<>();
            long total = 0;
            var ends = admin.listOffsets(req).all().get();
            for (var tp : req.keySet()) {
                OffsetAndMetadata c = committed.get(tp);
                long l = ends.get(tp).offset() - (c == null ? 0 : c.offset());
                perPartition.put(tp.toString(), l);
                total += l;
            }
            return Map.of("group", group, "topic", topic, "lag", total, "partitions", perPartition);
        }
    }
}
