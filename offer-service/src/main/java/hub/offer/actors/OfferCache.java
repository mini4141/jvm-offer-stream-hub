package hub.offer.actors;

import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.ObjectMapper;
import hub.offer.model.OfferView;
import java.time.Duration;
import java.util.Optional;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.stereotype.Component;

@Component
public class OfferCache {
    private static final Duration TTL = Duration.ofMinutes(10);

    private final StringRedisTemplate redis;
    private final ObjectMapper mapper;

    public OfferCache(StringRedisTemplate redis, ObjectMapper mapper) {
        this.redis = redis;
        this.mapper = mapper;
    }

    public void put(OfferView offer) {
        try {
            redis.opsForValue().set(key(offer.id()), mapper.writeValueAsString(offer), TTL);
        } catch (JsonProcessingException e) {
            throw new IllegalStateException(e);
        }
    }

    public Optional<OfferView> get(long id) {
        String json = redis.opsForValue().get(key(id));
        if (json == null) {
            return Optional.empty();
        }
        try {
            return Optional.of(mapper.readValue(json, OfferView.class));
        } catch (JsonProcessingException e) {
            return Optional.empty();
        }
    }

    public void evict(long id) {
        redis.delete(key(id));
    }

    private static String key(long id) {
        return "offer:" + id;
    }
}
