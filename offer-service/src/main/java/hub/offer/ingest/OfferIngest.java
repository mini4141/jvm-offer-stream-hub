package hub.offer.ingest;

import com.fasterxml.jackson.core.JsonProcessingException;
import com.fasterxml.jackson.databind.ObjectMapper;
import hub.offer.actors.OfferActorSystem;
import hub.offer.model.Offer;
import hub.offer.model.OfferRepository;
import hub.offer.model.OfferUpdate;
import java.time.Instant;
import org.bson.Document;
import org.springframework.data.mongodb.core.MongoTemplate;
import org.springframework.kafka.annotation.KafkaListener;
import org.springframework.stereotype.Component;

/** Consumes offers.updated: Postgres row, MongoDB history document, then the actor (which feeds Redis). */
@Component
public class OfferIngest {
    private final OfferRepository offers;
    private final MongoTemplate mongo;
    private final OfferActorSystem actors;
    private final ObjectMapper mapper;

    public OfferIngest(OfferRepository offers, MongoTemplate mongo, OfferActorSystem actors, ObjectMapper mapper) {
        this.offers = offers;
        this.mongo = mongo;
        this.actors = actors;
        this.mapper = mapper;
    }

    @KafkaListener(topics = "offers.updated", groupId = "offer-ingest")
    public void onUpdate(String payload) throws JsonProcessingException {
        OfferUpdate u = mapper.readValue(payload, OfferUpdate.class);
        Instant now = Instant.now();
        Offer saved = offers.save(new Offer(u.id(), u.sku(), u.price(), u.stock(), now));
        mongo.insert(new Document("offerId", u.id()).append("price", u.price().toPlainString())
                .append("stock", u.stock()).append("at", now.toString()), "offer_history");
        actors.update(saved.toView());
    }
}
