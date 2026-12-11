package hub.offer.model;

import java.math.BigDecimal;

/** Payload of the offers.updated Kafka topic. */
public record OfferUpdate(long id, String sku, BigDecimal price, int stock) {}
