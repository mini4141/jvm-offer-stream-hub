package hub.offer.model;

import java.math.BigDecimal;
import java.time.Instant;

public record OfferView(long id, String sku, BigDecimal price, int stock, Instant updatedAt) {}
